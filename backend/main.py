import asyncio
import base64
from contextlib import asynccontextmanager
import datetime
import hashlib
import io
import json
import logging
import mimetypes
import os
from pathlib import Path
import time
from typing import Any, AsyncIterator, Awaitable, Callable, Dict, Optional
import urllib.parse

from fastapi import Depends, FastAPI, File, Form, HTTPException, Query, Request, Response, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse, StreamingResponse
from PIL import Image as PILImage
from slowapi.errors import RateLimitExceeded

mimetypes.add_type("application/javascript", ".js")
mimetypes.add_type("application/wasm", ".wasm")
mimetypes.add_type("text/css", ".css")

from backend.config import get_settings, reload_settings
from backend.models import (
    AuthRegisterRequest,
    AuthRegisterResponse,
    ChatStreamRequest,
    EconomicCalendarResponse,
    FollowUpsRequest,
    FollowUpsResponse,
    HealthResponse,
    KeyStatusResponse,
    SetApiKeyRequest,
    SignalItemSchema,
    SignalsResponse,
    TitleRequest,
    TitleResponse,
    ImageGenerateRequest,
    ImageGenerateResponse,
    ImageEditResponse,
    ImageDescribeResponse,
    MagicPromptRequest,
    MagicPromptResponse,
    MarketBriefResponse,
    MarketSnapshotResponse,
    IntentRouteRequest,
    IntentRouteResponse,
)
from backend.prompts.system import classify_provider_error
from backend.providers import get_llm_provider
from backend.providers.base import LlmProviderError, LlmRateLimitError
from backend.providers.gemini import (
    reset_request_sources_collector,
    set_request_sources_collector,
)
from backend.providers.image import (
    execute_generate_with_fallback,
    execute_edit_with_fallback,
    execute_describe_with_fallback,
    list_available_providers,
)
from backend.providers.image.base import ImageGenerationError
from backend.services.auth import create_device_token, verify_device_token
from backend.services.limiter import (
    ai_rate_limit,
    auth_rate_limit,
    get_client_ip,
    get_rate_limiter,
    get_request_queue,
    image_rate_limit,
    limiter,
    rate_limit_exceeded_handler,
)
from backend.services.economic_calendar import get_economic_calendar
from backend.services.gemini_models import (
    get_gemini_discovery_state,
    verify_gemini_models,
)
from backend.services.live_data import (
    MAX_QUOTE_BATCH,
    fetch_price_history as live_fetch_price_history,
    fetch_quotes as live_fetch_quotes,
    search_symbols as live_search_symbols,
    start_live_data_background_services,
    startup_probe as live_data_startup_probe,
    stop_live_data_background_services,
    stream_price_deltas as live_stream_price_deltas,
)
from backend.services.market import (
    fetch_live_market_quotes,
    get_market_brief,
    get_market_snapshot,
)
from backend.services.request_meta import (
    reset_request_meta_collector,
    set_request_meta_collector,
)
from backend.services.security import install_log_redaction, redact_secrets
from backend.services.signals import SignalsFetchError, fetch_signals
from backend.services.transcribe import transcribe_audio_bytes
from backend.services.magic_prompt import (
    dimensions_for_aspect,
    expand_magic_prompt,
    normalize_style,
)
from backend.services.intent_router import classify_intent, translate_edit_instruction

# Configure privacy-compliant structured logging (redacts API keys and sensitive query strings)
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] [%(name)s] %(message)s",
)
install_log_redaction()
logger = logging.getLogger("hitech.server")

settings = get_settings()
_redact_secrets = redact_secrets
_PAYLOAD_TOO_LARGE_STATUS = (
    status.HTTP_413_CONTENT_TOO_LARGE
    if hasattr(status, "HTTP_413_CONTENT_TOO_LARGE")
    else 413
)
# Ensure repeated imports/reloads in tests never duplicate route limit decorators
limiter._route_limits.clear()
limiter._dynamic_route_limits.clear()


class _PayloadTooLargeError(Exception):
    """Internal signal raised when streamed body exceeds configured byte limit."""


@asynccontextmanager
async def app_lifespan(_app: FastAPI):
    """Runs startup model verification, live_data provider probe, and manages background streams."""
    in_pytest = bool(os.environ.get("PYTEST_CURRENT_TEST"))
    if in_pytest:
        await verify_gemini_models(get_settings())
        yield
        return

    await asyncio.gather(
        verify_gemini_models(get_settings()),
        live_data_startup_probe(),
        return_exceptions=True,
    )
    await start_live_data_background_services()
    try:
        yield
    finally:
        await stop_live_data_background_services()


app = FastAPI(
    title="HiTech Sovereign Proxy",
    description="Privacy-preserving backend proxy for HiTech Sovereign AI Assistant",
    version="1.0.0",
    lifespan=app_lifespan,
)
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, rate_limit_exceeded_handler)


@app.exception_handler(LlmProviderError)
async def llm_provider_exception_handler(request: Request, exc: LlmProviderError) -> JSONResponse:
    return JSONResponse(
        status_code=exc.status_code,
        content={"detail": redact_secrets(exc.message), "code": exc.code},
    )


@app.exception_handler(ImageGenerationError)
async def image_generation_exception_handler(request: Request, exc: ImageGenerationError) -> JSONResponse:
    safe_msg = redact_secrets(exc.message)
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "status": "error",
            "code": exc.code,
            "message": safe_msg,
            "detail": safe_msg,
        },
    )


@app.exception_handler(ValueError)
async def value_error_exception_handler(request: Request, exc: ValueError) -> JSONResponse:
    return JSONResponse(
        status_code=status.HTTP_400_BAD_REQUEST,
        content={"detail": redact_secrets(str(exc))},
    )


@app.exception_handler(Exception)
async def unhandled_exception_handler(request: Request, exc: Exception) -> JSONResponse:
    logger.error(f"Unhandled error on {request.method} {request.url.path}: {redact_secrets(str(exc))}")
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={"detail": "An unexpected internal server error occurred."},
    )


# ------------------------------------------------------------------------------
# Daily Per-Device Image Quota & Hash Cache (Memory-backed)
# ------------------------------------------------------------------------------
_QUOTA_USAGE: dict[str, dict[str, int | str]] = {}
_IMAGE_RESPONSE_CACHE: dict[str, tuple[float, dict]] = {}
_IMAGE_CACHE_TTL_SECONDS: float = 3600.0  # 1 hour for deterministic prompt+style+aspect+seed
_IMAGE_CACHE_MAX_ENTRIES: int = 128


def clear_image_caches_and_quotas() -> None:
    """Reset per-device daily image quota and image generation cache (used in tests)."""
    _QUOTA_USAGE.clear()
    _IMAGE_RESPONSE_CACHE.clear()


def _resolve_quota_device_id(request: Request) -> str:
    auth_header = request.headers.get("Authorization")
    if auth_header and auth_header.startswith("Bearer "):
        try:
            dev_id = verify_device_token(auth_header)
            if dev_id:
                return f"dev:{dev_id}"
        except HTTPException:
            pass
    header_dev = (request.headers.get("X-Device-Id") or "").strip()
    if header_dev:
        return f"dev:{header_dev[:128]}"
    return f"ip:{get_client_ip(request)}"


def _get_remaining_image_quota(client_id: str) -> int:
    today = datetime.date.today().isoformat()
    entry = _QUOTA_USAGE.get(client_id)
    if not entry or entry.get("date") != today:
        return max(0, get_settings().IMAGE_DAILY_QUOTA)
    return max(0, get_settings().IMAGE_DAILY_QUOTA - int(entry.get("count", 0)))


def _check_and_increment_image_quota(client_id: str) -> int:
    today = datetime.date.today().isoformat()
    if client_id not in _QUOTA_USAGE or _QUOTA_USAGE[client_id].get("date") != today:
        _QUOTA_USAGE[client_id] = {"date": today, "count": 0}

    usage = int(_QUOTA_USAGE[client_id]["count"])
    daily_quota = get_settings().IMAGE_DAILY_QUOTA
    if usage >= daily_quota:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=f"Daily image generation quota reached ({daily_quota}/{daily_quota}). Resets at midnight.",
            headers={"Retry-After": "3600"},
        )
    _QUOTA_USAGE[client_id]["count"] = usage + 1
    return max(0, daily_quota - (usage + 1))


def _ensure_quota_available(client_id: str) -> None:
    today = datetime.date.today().isoformat()
    entry = _QUOTA_USAGE.get(client_id)
    usage = int(entry.get("count", 0)) if entry and entry.get("date") == today else 0
    daily_quota = get_settings().IMAGE_DAILY_QUOTA
    if usage >= daily_quota:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=f"Daily image generation quota reached ({daily_quota}/{daily_quota}). Resets at midnight.",
            headers={"Retry-After": "3600"},
        )


ALLOWED_IMAGE_MIMES = {"image/jpeg", "image/png", "image/webp"}
_ALLOWED_PILLOW_FORMATS = {"JPEG", "PNG", "WEBP", "MPO", "GIF", "BMP", "TIFF"}


async def _read_validated_upload(
    upload: UploadFile,
    *,
    max_bytes: int,
    label: str = "file",
    require_image: bool = False,
) -> bytes:
    """Reads an UploadFile with empty/size enforcement and optional Pillow image check."""
    data = await upload.read()
    if not data:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Uploaded {label} is empty.",
        )
    if len(data) > max_bytes:
        raise HTTPException(
            status_code=_PAYLOAD_TOO_LARGE_STATUS,
            detail=f"Uploaded {label} exceeds maximum allowed size ({max_bytes // (1024 * 1024)}MB).",
        )

    if require_image:
        content_type = (upload.content_type or "").lower()
        is_valid = content_type in ALLOWED_IMAGE_MIMES or content_type.startswith("image/")
        if not is_valid:
            try:
                with PILImage.open(io.BytesIO(data)) as pil_img:
                    if pil_img.format in _ALLOWED_PILLOW_FORMATS:
                        is_valid = True
            except Exception:
                is_valid = False
        if not is_valid:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Unsupported image type '{content_type}'. Must be JPEG, PNG, or WebP.",
            )
    return data


# ------------------------------------------------------------------------------
# Security Middlewares
# ------------------------------------------------------------------------------

# 1. CORS configured strictly from ALLOWED_ORIGINS (wildcard '*' rejected in config)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_origin_regex=settings.ALLOWED_ORIGIN_REGEX,
    allow_credentials=True,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "Accept", "Origin", "X-Requested-With"],
)


# 2. Request Payload Size Limiter (enforced on Content-Length and chunked streams)
@app.middleware("http")
async def request_size_limit_middleware(request: Request, call_next):
    current_settings = get_settings()
    path = request.url.path
    is_media = path in {"/v1/transcribe", "/v1/image/edit", "/v1/image/describe"}
    max_size = current_settings.MAX_MEDIA_BODY_BYTES if is_media else current_settings.MAX_JSON_BODY_BYTES

    content_length = request.headers.get("content-length")
    if content_length is not None:
        try:
            parsed_length = int(content_length)
            if parsed_length < 0:
                raise ValueError
        except ValueError:
            return JSONResponse(
                status_code=status.HTTP_400_BAD_REQUEST,
                content={"detail": "Invalid Content-Length header."},
            )
        if parsed_length > max_size:
            return JSONResponse(
                status_code=_PAYLOAD_TOO_LARGE_STATUS,
                content={"detail": f"Payload exceeds maximum allowed size ({max_size // (1024 * 1024)}MB)"},
            )

    original_receive = request._receive
    received_bytes = 0

    async def limited_receive():
        nonlocal received_bytes
        message = await original_receive()
        if message.get("type") == "http.request":
            received_bytes += len(message.get("body", b""))
            if received_bytes > max_size:
                raise _PayloadTooLargeError()
        return message

    request._receive = limited_receive
    try:
        return await call_next(request)
    except _PayloadTooLargeError:
        return JSONResponse(
            status_code=_PAYLOAD_TOO_LARGE_STATUS,
            content={"detail": f"Payload exceeds maximum allowed size ({max_size // (1024 * 1024)}MB)"},
        )


# 3. Privacy & Telemetry Log Middleware (omits query strings, headers, and message payloads)
@app.middleware("http")
async def privacy_audit_log_middleware(request: Request, call_next):
    start_time = time.time()
    response = await call_next(request)
    elapsed_ms = int((time.time() - start_time) * 1000)
    logger.info(f"{request.method} {request.url.path} -> {response.status_code} ({elapsed_ms}ms)")
    return response


# ------------------------------------------------------------------------------
# Endpoints
# ------------------------------------------------------------------------------

@app.get("/health", response_model=HealthResponse)
async def health_check():
    """Health check endpoint returning operational model verification and live/degraded mode."""
    current_settings = get_settings()
    provider = (current_settings.LLM_PROVIDER or "gemini").lower().strip()

    if provider == "gemini":
        key_present = bool(current_settings.get_sanitized_gemini_key())
        discovery = get_gemini_discovery_state()
        if key_present and not discovery.checked:
            discovery = await verify_gemini_models(current_settings)
        elif not key_present and discovery.key_present:
            discovery = await verify_gemini_models(current_settings, force=True)

        if not key_present:
            available_models: list[str] = []
            chat_model = current_settings.CHAT_MODEL
            chat_mode = "degraded"
        elif discovery.discovery_succeeded:
            available_models = list(discovery.available_models)
            chat_model = discovery.active_chat_model or current_settings.CHAT_MODEL
            chat_mode = "live" if discovery.verified_chat_models else "degraded"
        else:
            available_models = []
            chat_model = current_settings.CHAT_MODEL
            chat_mode = "degraded" if discovery.discovery_error else "live"
    elif provider == "claude":
        key_present = bool(current_settings.get_sanitized_anthropic_key())
        chat_model = current_settings.CLAUDE_MODEL
        available_models = [chat_model] if key_present else []
        chat_mode = "live" if key_present else "degraded"
    else:
        key_present = True
        chat_model = current_settings.OLLAMA_MODEL
        available_models = [chat_model]
        chat_mode = "live"

    return HealthResponse(
        status="ok",
        provider=current_settings.LLM_PROVIDER,
        chat_model=chat_model,
        available_models=available_models,
        key_present=key_present,
        chat_mode=chat_mode,
        version="1.0.0",
    )


@app.get("/v1/settings/key-status", response_model=KeyStatusResponse)
@limiter.limit(auth_rate_limit)
async def get_key_status(request: Request):
    """Reports whether a real, non-placeholder API key is active."""
    current_settings = get_settings()
    has_key = bool(current_settings.get_sanitized_gemini_key())
    return KeyStatusResponse(
        has_key=has_key,
        provider=current_settings.LLM_PROVIDER,
        chat_model=current_settings.CHAT_MODEL,
    )


@app.post("/v1/settings/gemini-key")
@limiter.limit(auth_rate_limit)
async def save_gemini_key(
    request: Request,
    payload: SetApiKeyRequest,
    device_id: str = Depends(verify_device_token),
):
    """
    Saves and activates user's Gemini API key without restarting server.
    Persists to backend/.env (when writable) and triggers settings reload.
    Requires authenticated device token and rejects newline injection.
    """
    raw_key = payload.api_key or ""
    if any(ch in raw_key for ch in ("\r", "\n", "\x00")):
        raise HTTPException(status_code=400, detail="Invalid API key format.")
    new_key = raw_key.strip()
    if not new_key or any(ch.isspace() for ch in new_key):
        raise HTTPException(status_code=400, detail="API key cannot be empty or contain spaces")

    backend_env = Path(__file__).resolve().parent / ".env"
    try:
        lines = backend_env.read_text(encoding="utf-8").splitlines() if backend_env.exists() else []
        updated = False
        new_lines = []
        for line in lines:
            if line.startswith("GEMINI_API_KEY="):
                new_lines.append(f"GEMINI_API_KEY={new_key}")
                updated = True
            else:
                new_lines.append(line)
        if not updated:
            new_lines.append(f"GEMINI_API_KEY={new_key}")

        backend_env.write_text("\n".join(new_lines) + "\n", encoding="utf-8")

        root_env = Path(__file__).resolve().parent.parent / ".env"
        if root_env.exists():
            root_env.write_text("\n".join(new_lines) + "\n", encoding="utf-8")
    except OSError:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Filesystem is read-only; configure GEMINI_API_KEY in hosting environment variables.",
        )

    reloaded = reload_settings()
    await verify_gemini_models(reloaded, force=True)
    return {
        "status": "ok",
        "message": "Gemini API Key saved and activated successfully!",
        "has_key": bool(reloaded.get_sanitized_gemini_key()),
    }


@app.get("/v1/market/quotes")
@limiter.limit(ai_rate_limit)
async def get_market_quotes(request: Request, refresh: bool = False):
    """Returns real-time global financial market benchmarks and sentiment."""
    quotes = await fetch_live_market_quotes(force_refresh=refresh)
    return {"status": "ok", "timestamp": time.time(), "markets": quotes}


@app.get("/v1/market/quote")
@limiter.limit(ai_rate_limit)
async def get_market_quote_route(
    request: Request,
    symbols: str = Query(
        ...,
        min_length=1,
        max_length=512,
        description="Comma-separated canonical IDs, Hindi/Hinglish/English aliases, or company names (up to 20).",
    ),
    refresh: bool = False,
):
    """Unified live quote endpoint for up to 20 symbols with automatic multi-provider fallbacks."""
    requested = [s.strip() for s in symbols.split(",") if s.strip()]
    if not requested:
        raise HTTPException(status_code=400, detail="At least one symbol is required.")
    if len(requested) > MAX_QUOTE_BATCH:
        raise HTTPException(status_code=400, detail=f"Maximum {MAX_QUOTE_BATCH} symbols allowed per request.")
    return await live_fetch_quotes(requested, force_refresh=refresh)


@app.get("/v1/market/search")
@limiter.limit(ai_rate_limit)
async def search_market_symbols_route(
    request: Request,
    q: str = Query(..., min_length=1, max_length=128, description="Symbol, company name, or Hindi/Hinglish alias"),
    limit: int = Query(default=12, ge=1, le=25),
):
    """Search known symbols/aliases and Yahoo tickers."""
    results = await live_search_symbols(q, limit=limit)
    return {"status": "ok", "query": q.strip(), "results": results}


@app.get("/v1/market/history")
@limiter.limit(ai_rate_limit)
async def get_market_history_route(
    request: Request,
    symbol: str = Query(..., min_length=1, max_length=64),
    range: str = Query(default="1d", description="1d | 5d | 1mo | 3mo | 6mo | 1y"),
):
    """Returns intraday or multi-day OHLCV points for sparklines and charts."""
    payload = await live_fetch_price_history(symbol, range)
    if payload.get("error") == "SYMBOL_NOT_FOUND":
        return JSONResponse(status_code=404, content=payload)
    if payload.get("status") == "error":
        return JSONResponse(status_code=503, content=payload)
    return payload


@app.get("/v1/market/stream")
async def stream_market_quotes_route(
    request: Request,
    symbols: str = Query(..., min_length=1, max_length=512, description="Up to 20 comma-separated symbols"),
):
    """SSE endpoint streaming initial quotes followed ONLY by changed prices."""
    requested = [s.strip() for s in symbols.split(",") if s.strip()]
    if not requested:
        raise HTTPException(status_code=400, detail="At least one symbol is required.")
    if len(requested) > MAX_QUOTE_BATCH:
        raise HTTPException(status_code=400, detail=f"Maximum {MAX_QUOTE_BATCH} symbols allowed per stream.")

    async def event_gen() -> AsyncIterator[str]:
        async for ev in live_stream_price_deltas(requested):
            if await request.is_disconnected():
                break
            yield ev

    return StreamingResponse(
        event_gen(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


@app.get("/v1/market/snapshot", response_model=MarketSnapshotResponse)
@limiter.limit(ai_rate_limit)
async def get_market_snapshot_route(request: Request, refresh: bool = False):
    """Returns live Yahoo + Binance quotes with deterministic risk mood and reasons."""
    return await get_market_snapshot(force_refresh=refresh)


@app.get("/v1/market/brief", response_model=MarketBriefResponse)
@limiter.limit(ai_rate_limit)
async def get_market_brief_route(request: Request, refresh: bool = False):
    """Returns a 10-min cached 5-line Hinglish AI brief grounded in live snapshot & top 3 high-impact events."""
    payload = await get_market_brief(force_refresh=refresh)
    if payload.get("status") == "error":
        return JSONResponse(status_code=503, content=payload)
    return payload


@app.get("/v1/market/economic-calendar", response_model=EconomicCalendarResponse)
@limiter.limit(ai_rate_limit)
async def get_economic_calendar_route(
    request: Request,
    refresh: bool = False,
    impact: Optional[str] = Query(
        default=None,
        description="Comma-separated impact filter (e.g. high,medium,low,holiday)",
    ),
    currency: Optional[str] = Query(
        default=None,
        description="Comma-separated currency filter (e.g. USD,INR,EUR)",
    ),
    days: Optional[int] = Query(
        default=None,
        ge=0,
        le=30,
        description="Filter events within the next N days starting today UTC",
    ),
):
    """Returns live economic calendar events with optional impact/currency/days filters."""
    payload = await get_economic_calendar(
        force_refresh=refresh,
        impact=impact,
        currency=currency,
        days=days,
    )
    return {
        "status": payload["status"],
        "timestamp": time.time(),
        "events": payload["events"],
        "stale": payload["stale"],
        "fetchedAt": payload["fetchedAt"],
        "error": payload["error"],
    }


@app.get("/signals", response_model=SignalsResponse)
@limiter.limit(ai_rate_limit)
async def get_executive_signals(
    request: Request,
    refresh: bool = False,
    category: Optional[str] = Query(default=None, max_length=64),
    impact: Optional[str] = Query(default=None, max_length=16),
):
    """Returns deduplicated, categorized, impact-scored executive signals from RSS feeds."""
    try:
        payload = await fetch_signals(
            force_refresh=refresh,
            category=category,
            impact=impact,
        )
        return SignalsResponse(
            status=payload["status"],
            timestamp=payload["timestamp"],
            cached=payload["cached"],
            cache_ttl_seconds=payload["cache_ttl_seconds"],
            feeds_total=payload["feeds_total"],
            feeds_succeeded=payload["feeds_succeeded"],
            failed_feeds=payload["failed_feeds"],
            signals=[SignalItemSchema(**item) for item in payload["signals"]],
        )
    except SignalsFetchError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=redact_secrets(str(exc)),
        )


@app.post("/v1/auth/register", response_model=AuthRegisterResponse)
@limiter.limit(auth_rate_limit)
async def register_device(request: Request, payload: AuthRegisterRequest):
    """Issues a short-lived cryptographically signed token for anonymous device authentication."""
    token, device_id, expires = create_device_token(payload.device_id)
    return AuthRegisterResponse(
        token=token,
        device_id=device_id,
        expires_in_minutes=expires,
    )


@app.post("/v1/chat/stream")
@limiter.limit(ai_rate_limit)
async def chat_stream(
    request: Request,
    payload: ChatStreamRequest,
    device_id: str = Depends(verify_device_token),
):
    """
    Streams the assistant's reply via Server-Sent Events (SSE).
    Protected by per-IP SlowAPI limiting, per-device sliding window, and concurrency queue.
    """
    rate_limiter = get_rate_limiter()
    await rate_limiter.check(device_id)

    provider = get_llm_provider()

    queue = get_request_queue()
    await queue.acquire(timeout=15.0)

    async def sse_event_generator() -> AsyncIterator[str]:
        sources_collector: list[dict[str, str]] = []
        meta_collector: dict[str, object] = {}
        sources_token = set_request_sources_collector(sources_collector)
        meta_token = set_request_meta_collector(meta_collector)
        try:
            async for token_chunk in provider.stream_chat(
                history=payload.history,
                persona=payload.persona,
                memories=payload.memories,
                mode=payload.mode,
            ):
                yield f"data: {json.dumps({'token': token_chunk})}\n\n"

            if sources_collector:
                if meta_collector:
                    meta_collector["live_search"] = True
                yield f"event: sources\ndata: {json.dumps(sources_collector)}\n\n"

            if meta_collector:
                yield f"event: meta\ndata: {json.dumps(meta_collector)}\n\n"

            yield "event: done\ndata: [DONE]\n\n"

        except LlmRateLimitError as e:
            logger.warning(f"Rate limit event triggered: {redact_secrets(e.message)}")
            error_payload = json.dumps({"code": e.code, "message": redact_secrets(e.message), "retry_after": e.retry_after})
            yield f"event: error\ndata: {error_payload}\n\n"

        except LlmProviderError as e:
            logger.error(f"Provider error event: {redact_secrets(e.message)}")
            error_payload = json.dumps({"code": e.code, "message": redact_secrets(e.message)})
            yield f"event: error\ndata: {error_payload}\n\n"

        except Exception as e:
            code, reason, _ = classify_provider_error(
                e,
                provider_name=get_settings().LLM_PROVIDER.title(),
            )
            logger.error(f"Unhandled stream exception: {redact_secrets(str(e))}")
            error_payload = json.dumps({"code": code, "message": reason})
            yield f"event: error\ndata: {error_payload}\n\n"

        finally:
            reset_request_sources_collector(sources_token)
            reset_request_meta_collector(meta_token)
            queue.release()

    return StreamingResponse(
        sse_event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


@app.post("/v1/title", response_model=TitleResponse)
@limiter.limit(ai_rate_limit)
async def generate_title(
    request: Request,
    payload: TitleRequest,
    device_id: str = Depends(verify_device_token),
):
    """Generates a concise 3-5 word conversation title."""
    rate_limiter = get_rate_limiter()
    await rate_limiter.check(device_id)

    provider = get_llm_provider()
    title = await provider.generate_title(payload.history)
    return TitleResponse(title=title)


@app.post("/v1/followups", response_model=FollowUpsResponse)
@limiter.limit(ai_rate_limit)
async def generate_followups(
    request: Request,
    payload: FollowUpsRequest,
    device_id: str = Depends(verify_device_token),
):
    """Generates 3 short follow-up suggestions in the user's language via TITLE_MODEL."""
    rate_limiter = get_rate_limiter()
    await rate_limiter.check(device_id)

    provider = get_llm_provider()
    suggestions = await provider.generate_followups(
        payload.history,
        language=payload.language,
    )
    return FollowUpsResponse(suggestions=suggestions[:3])


@app.post("/v1/transcribe")
@limiter.limit(ai_rate_limit)
async def transcribe_audio(
    request: Request,
    file: UploadFile = File(...),
    device_id: str = Depends(verify_device_token),
):
    """Self-hosted audio transcription fallback using faster-whisper."""
    rate_limiter = get_rate_limiter()
    await rate_limiter.check(device_id)

    content = await _read_validated_upload(
        file,
        max_bytes=get_settings().MAX_MEDIA_BODY_BYTES,
        label="audio file",
        require_image=False,
    )
    try:
        transcription = await transcribe_audio_bytes(content, filename=file.filename or "audio.wav")
        return {"text": transcription}
    except Exception as e:
        safe_err = redact_secrets(str(e))
        logger.error(f"Transcription error: {safe_err}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Transcription failed: {safe_err}",
        )


# ==============================================================================
# Image Studio Endpoints (v1)
# ==============================================================================

@app.get("/v1/image/providers")
@limiter.limit(ai_rate_limit)
async def get_image_providers(request: Request):
    """Returns registration, configuration status, and capabilities of all image providers."""
    return {"providers": list_available_providers(), "daily_quota": get_settings().IMAGE_DAILY_QUOTA}


@app.post("/v1/image/magic-prompt", response_model=MagicPromptResponse)
@limiter.limit(ai_rate_limit)
async def magic_prompt_endpoint(request: Request, req: MagicPromptRequest):
    """Translates Hinglish/Hindi and enhances image prompt for visual generation."""
    expanded = await expand_magic_prompt(
        prompt=req.prompt,
        style=req.style,
        aspect=req.aspect,
        enable_magic=True,
    )
    return MagicPromptResponse(
        original_prompt=expanded["original_prompt"],
        detected_language=expanded["detected_language"],
        translated_subject=expanded["translated_subject"],
        enhanced_prompt=expanded["final_prompt"],
        negative_prompt=expanded["negative_prompt"],
    )


@app.post("/v1/image/intent", response_model=IntentRouteResponse)
@limiter.limit(ai_rate_limit)
async def intent_route_endpoint(request: Request, req: IntentRouteRequest):
    """Classifies user intent (GENERATE_NEW vs EDIT_UPLOADED vs CONTINUE_EDIT)."""
    result = classify_intent(
        prompt=req.prompt,
        has_image=req.has_image,
        is_subsequent_edit=req.has_previous_image,
    )
    intent = result["intent"]
    op = result["operation"]
    instruction = result["instruction"]
    explanation = (
        f"Detected action: {op.replace('_', ' ').title()}. "
        f"{'Requires source image.' if result['requires_image'] else 'Generates new image from prompt.'}"
    )
    return IntentRouteResponse(
        intent=intent,
        explanation=explanation,
        refined_instruction=instruction,
        edit_supported=True,
    )


async def _generate_image_payload(
    device_key: str,
    req: ImageGenerateRequest,
    on_event: Optional[Callable[[str, Dict[str, Any]], Awaitable[None]]] = None,
) -> Dict[str, Any]:
    """Shared generation workflow used by both JSON `/v1/image/generate` and SSE `/v1/image/generate/stream`."""
    _ensure_quota_available(device_key)

    norm_style = normalize_style(req.style)
    start_time = time.time()

    cache_key: Optional[str] = None
    if req.seed is not None and req.variants == 1 and not req.negative_prompt:
        raw_hash_input = f"{req.prompt.strip()}|{norm_style}|{req.aspect}|{req.seed}"
        cache_key = hashlib.sha256(raw_hash_input.encode("utf-8")).hexdigest()
        cached_entry = _IMAGE_RESPONSE_CACHE.get(cache_key)
        if cached_entry and (start_time - cached_entry[0]) < _IMAGE_CACHE_TTL_SECONDS:
            payload = dict(cached_entry[1])
            payload["cached"] = True
            payload["latency_ms"] = int((time.time() - start_time) * 1000)
            payload["quota_remaining"] = _get_remaining_image_quota(device_key)
            if on_event is not None:
                await on_event(
                    "progress",
                    {
                        "stage": "finalising",
                        "provider": payload.get("provider", "cache"),
                        "model": payload.get("model", ""),
                        "message": "Finalising",
                    },
                )
            return payload

    logger.info(f"Generating image (style={norm_style}, aspect={req.aspect}, variants={req.variants}, prompt_chars={len(req.prompt)})")

    if on_event is not None and req.magic_prompt:
        await on_event(
            "progress",
            {
                "stage": "enhancing",
                "provider": "gemini",
                "model": get_settings().TITLE_MODEL,
                "message": "Enhancing prompt",
            },
        )

    expanded_meta = await expand_magic_prompt(
        prompt=req.prompt,
        style=norm_style,
        aspect=req.aspect,
        enable_magic=req.magic_prompt,
    )
    final_prompt = expanded_meta["final_prompt"]
    neg_prompt = req.negative_prompt or expanded_meta["negative_prompt"]
    if on_event is not None and req.magic_prompt:
        await on_event(
            "enhanced",
            {
                "original_prompt": req.prompt,
                "final_prompt": final_prompt,
                "negative_prompt": neg_prompt,
            },
        )

    width, height = dimensions_for_aspect(req.aspect)
    images_b64 = []
    active_seed = req.seed if req.seed is not None else int(time.time() * 1000) % 10000000
    used_provider = "unknown"
    used_model = "unknown"
    used_mime = "image/jpeg"
    is_mock = False

    async def _forward_progress(stage: str, provider_name: str, model_name: Optional[str]) -> None:
        if on_event is not None:
            await on_event(
                "progress",
                {
                    "stage": stage,
                    "provider": provider_name,
                    "model": model_name or provider_name,
                    "message": "Generating",
                },
            )

    for i in range(req.variants):
        variant_seed = active_seed + i
        res = await execute_generate_with_fallback(
            prompt=final_prompt,
            style=norm_style,
            aspect=req.aspect,
            seed=variant_seed,
            negative_prompt=neg_prompt,
            width=width,
            height=height,
            on_progress=_forward_progress if on_event is not None else None,
        )
        images_b64.append(base64.b64encode(res.image_bytes).decode("utf-8"))
        used_provider = res.provider if isinstance(res.provider, str) and res.provider else "unknown"
        used_model = res.model if isinstance(res.model, str) and res.model else "unknown"
        used_mime = res.mime_type if isinstance(res.mime_type, str) and res.mime_type else "image/jpeg"
        is_mock = bool(res.is_mock) if isinstance(res.is_mock, bool) else False

    if on_event is not None:
        await on_event(
            "progress",
            {
                "stage": "finalising",
                "provider": used_provider,
                "model": used_model,
                "message": "Finalising",
            },
        )

    quota_left = _check_and_increment_image_quota(device_key)
    latency_ms = int((time.time() - start_time) * 1000)

    response_dict = {
        "status": "ok",
        "images": images_b64,
        "mime_type": used_mime,
        "seed": active_seed,
        "provider": used_provider,
        "model": used_model,
        "original_prompt": req.prompt,
        "final_prompt": final_prompt,
        "negative_prompt": neg_prompt,
        "is_mock": is_mock,
        "cached": False,
        "latency_ms": latency_ms,
        "quota_remaining": quota_left,
    }
    if cache_key is not None and not is_mock:
        if len(_IMAGE_RESPONSE_CACHE) >= _IMAGE_CACHE_MAX_ENTRIES:
            oldest_key = next(iter(_IMAGE_RESPONSE_CACHE))
            _IMAGE_RESPONSE_CACHE.pop(oldest_key, None)
        _IMAGE_RESPONSE_CACHE[cache_key] = (time.time(), dict(response_dict))

    return response_dict


@app.post("/v1/image/generate", response_model=ImageGenerateResponse)
@limiter.limit(image_rate_limit)
async def v1_generate_image(request: Request, req: ImageGenerateRequest):
    """
    Primary Image Studio & Chat inline generation endpoint.
    Enforces per-device IMAGE_DAILY_QUOTA, caches deterministic seeds by hash(prompt+style+aspect+seed),
    and fails cleanly with explicit error codes instead of returning fake placeholders.
    """
    device_key = _resolve_quota_device_id(request)
    response_dict = await _generate_image_payload(device_key=device_key, req=req)
    return ImageGenerateResponse(**response_dict)


@app.post("/v1/image/generate/stream")
@limiter.limit(image_rate_limit)
async def v1_generate_image_stream(request: Request, req: ImageGenerateRequest):
    """
    SSE endpoint streaming real generation lifecycle stages (`enhancing`, `generating`,
    `finalising`) along with the active fallback provider & model name.
    """
    device_key = _resolve_quota_device_id(request)
    _ensure_quota_available(device_key)

    async def event_stream() -> AsyncIterator[str]:
        queue: asyncio.Queue[Optional[tuple[str, Dict[str, Any]]]] = asyncio.Queue()

        async def _emit(event_name: str, data: Dict[str, Any]) -> None:
            await queue.put((event_name, data))

        async def _runner() -> None:
            try:
                payload = await _generate_image_payload(
                    device_key=device_key,
                    req=req,
                    on_event=_emit,
                )
                await queue.put(("result", payload))
            except ImageGenerationError as exc:
                await queue.put(
                    (
                        "error",
                        {
                            "status": "error",
                            "code": exc.code,
                            "message": redact_secrets(exc.message),
                            "status_code": exc.status_code,
                        },
                    )
                )
            except HTTPException as exc:
                code = "IMAGE_QUOTA_EXCEEDED" if exc.status_code == 429 else "IMAGE_GENERATION_FAILED"
                await queue.put(
                    (
                        "error",
                        {
                            "status": "error",
                            "code": code,
                            "message": redact_secrets(str(exc.detail)),
                            "status_code": exc.status_code,
                        },
                    )
                )
            except Exception as exc:
                await queue.put(
                    (
                        "error",
                        {
                            "status": "error",
                            "code": "IMAGE_GENERATION_FAILED",
                            "message": redact_secrets(str(exc)),
                            "status_code": 503,
                        },
                    )
                )
            finally:
                await queue.put(None)

        task = asyncio.create_task(_runner())
        try:
            while True:
                item = await queue.get()
                if item is None:
                    break
                event_name, data = item
                yield f"event: {event_name}\ndata: {json.dumps(data)}\n\n"
        finally:
            if not task.done():
                task.cancel()

    return StreamingResponse(
        event_stream(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


@app.post("/v1/image/edit", response_model=ImageEditResponse)
@limiter.limit(image_rate_limit)
async def v1_edit_image(
    request: Request,
    image: UploadFile = File(...),
    instruction: str = Form(..., min_length=1, max_length=2048),
    mask: Optional[UploadFile] = File(None),
    seed: Optional[int] = Form(None, ge=0, le=2147483647),
    preferred_provider: Optional[str] = Form(None, max_length=32),
):
    """Generative instruction-based image editing."""
    cleaned_instruction = instruction.strip()
    if not cleaned_instruction:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Edit instruction cannot be blank.",
        )

    start_time = time.time()
    max_media = get_settings().MAX_MEDIA_BODY_BYTES
    image_bytes = await _read_validated_upload(image, max_bytes=max_media, label="image", require_image=True)

    mask_bytes = None
    if mask:
        mask_bytes = await _read_validated_upload(mask, max_bytes=max_media, label="mask", require_image=True)

    device_key = _resolve_quota_device_id(request)
    _check_and_increment_image_quota(device_key)

    refined_instruction = await translate_edit_instruction(cleaned_instruction)

    logger.info(f"Editing image (instruction_chars={len(cleaned_instruction)}, refined_chars={len(refined_instruction)})")

    res = await execute_edit_with_fallback(
        image_bytes=image_bytes,
        instruction=refined_instruction,
        mask_bytes=mask_bytes,
        seed=seed,
        preferred_provider=preferred_provider,
    )

    b64_output = base64.b64encode(res.image_bytes).decode("utf-8")
    latency_ms = int((time.time() - start_time) * 1000)

    return ImageEditResponse(
        status="ok",
        image=b64_output,
        mime_type=res.mime_type,
        provider=res.provider,
        model=res.model,
        instruction=cleaned_instruction,
        final_instruction=res.final_prompt or refined_instruction,
        is_mock=res.is_mock,
        latency_ms=latency_ms,
    )


@app.post("/v1/image/describe", response_model=ImageDescribeResponse)
@limiter.limit(image_rate_limit)
async def v1_describe_image(
    request: Request,
    image: UploadFile = File(...),
    preferred_provider: Optional[str] = Form(None, max_length=32),
):
    """Analyzes an image and returns a prompt, visual tags, and colors for re-generation."""
    image_bytes = await _read_validated_upload(
        image,
        max_bytes=get_settings().MAX_MEDIA_BODY_BYTES,
        label="image",
        require_image=True,
    )

    data = await execute_describe_with_fallback(
        image_bytes=image_bytes,
        preferred_provider=preferred_provider,
    )

    return ImageDescribeResponse(
        prompt=data.get("prompt", "A high-quality visual scene"),
        tags=data.get("tags", ["digital", "photo", "artwork"]),
        subjects=data.get("subjects", ["scene"]),
        colors=data.get("colors", ["warm", "vibrant", "balanced"]),
    )


# ------------------------------------------------------------------------------
# Backward Compatibility Endpoints
# ------------------------------------------------------------------------------

@app.get("/api/generate-image")
@app.get("/api/image/generate")
@app.post("/api/image/generate")
@limiter.limit(image_rate_limit)
async def generate_image(
    request: Request,
    prompt: str = Query(..., min_length=1, max_length=2048),
    style: str = Query("photorealistic", min_length=1, max_length=64),
    model: Optional[str] = Query(None, max_length=64),
    width: int = Query(1024, ge=256, le=2048),
    height: int = Query(1024, ge=256, le=2048),
    seed: Optional[int] = Query(None, ge=0, le=2147483647),
):
    """Backward-compatible raw image binary stream endpoint."""
    cleaned_prompt = prompt.strip()
    if not cleaned_prompt:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Prompt query is required",
        )

    try:
        res = await execute_generate_with_fallback(
            prompt=cleaned_prompt,
            style=style,
            seed=seed,
            width=width,
            height=height,
        )
        return Response(
            content=res.image_bytes,
            media_type=res.mime_type,
            headers={
                "Cache-Control": "public, max-age=86400",
                "X-Enhanced-Prompt": urllib.parse.quote(res.final_prompt[:200]),
                "X-Provider": res.provider,
                "X-Model": res.model,
            },
        )
    except Exception as e:
        safe_err = redact_secrets(str(e))
        logger.error(f"Image generation failed: {safe_err}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Could not generate image: {safe_err}",
        )


@app.get("/api/image/enhance-prompt")
@limiter.limit(ai_rate_limit)
async def enhance_image_prompt(
    request: Request,
    prompt: str = Query(..., min_length=1, max_length=2048),
    style: str = Query("photorealistic", min_length=1, max_length=64),
):
    """Backward-compatible prompt enhancement endpoint."""
    cleaned_prompt = prompt.strip()
    if not cleaned_prompt:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Prompt query is required",
        )
    meta = await expand_magic_prompt(prompt=cleaned_prompt, style=style, enable_magic=True)
    return {
        "original": cleaned_prompt,
        "subject": meta["translated_subject"],
        "enhanced_prompt": meta["final_prompt"],
    }


# ------------------------------------------------------------------------------
# Unified Full-Stack Flutter Web SPA Serving (Single-Port / Cloud Deployment)
# ------------------------------------------------------------------------------

_WEB_BUILD_DIR = Path(__file__).resolve().parent.parent / "build" / "web"


@app.get("/{full_path:path}", include_in_schema=False)
async def serve_flutter_web_spa(full_path: str):
    """
    Serves the compiled Flutter Web app on `/` and client-side SPA routes when
    `build/web` is present, allowing single-port local & cloud deployment.
    """
    if not _WEB_BUILD_DIR.exists():
        raise HTTPException(status_code=404, detail="Web bundle not built.")

    clean_path = full_path.lstrip("/")
    if clean_path:
        target = (_WEB_BUILD_DIR / clean_path).resolve()
        web_root = _WEB_BUILD_DIR.resolve()
        if target.is_relative_to(web_root) and target.is_file():
            guessed_mime, _ = mimetypes.guess_type(str(target))
            cache_header = (
                "no-cache, no-store, must-revalidate"
                if target.name in {"index.html", "flutter_bootstrap.js", "main.dart.js"}
                else "public, max-age=86400"
            )
            return FileResponse(
                target,
                media_type=guessed_mime,
                headers={"Cache-Control": cache_header},
            )

    index_file = _WEB_BUILD_DIR / "index.html"
    if index_file.is_file():
        return FileResponse(
            index_file,
            media_type="text/html",
            headers={"Cache-Control": "no-cache, no-store, must-revalidate"},
        )
    raise HTTPException(status_code=404, detail="Not Found")
