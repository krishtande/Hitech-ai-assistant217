import json
import logging
import mimetypes
from pathlib import Path
import re
import time
from typing import AsyncIterator, Optional
import urllib.parse
from fastapi import Depends, FastAPI, File, Form, HTTPException, Request, Response, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse, StreamingResponse

mimetypes.add_type("application/javascript", ".js")
mimetypes.add_type("application/wasm", ".wasm")
mimetypes.add_type("text/css", ".css")

from backend.config import get_settings, reload_settings
from backend.models import (
    AuthRegisterRequest,
    AuthRegisterResponse,
    ChatStreamRequest,
    HealthResponse,
    KeyStatusResponse,
    SetApiKeyRequest,
    TitleRequest,
    TitleResponse,
    ImageGenerateRequest,
    ImageGenerateResponse,
    ImageEditResponse,
    ImageDescribeResponse,
    MagicPromptRequest,
    MagicPromptResponse,
    IntentRouteRequest,
    IntentRouteResponse,
)
from backend.providers import get_llm_provider
from backend.providers.base import LlmProviderError, LlmRateLimitError
from backend.providers.image import (
    execute_generate_with_fallback,
    execute_edit_with_fallback,
    execute_describe_with_fallback,
    list_available_providers,
)
from backend.services.auth import create_device_token, verify_device_token
from backend.services.limiter import get_rate_limiter, get_request_queue
from backend.services.economic_calendar import fetch_economic_calendar
from backend.services.market import fetch_live_market_quotes
from backend.services.transcribe import transcribe_audio_bytes
from backend.services.image_generation import generate_image_bytes, enhance_prompt
from backend.services.magic_prompt import expand_magic_prompt
from backend.services.intent_router import classify_intent

# Configure privacy-compliant structured logging (NEVER logs conversation/message bodies)
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] [%(name)s] %(message)s",
)
logger = logging.getLogger("hitech.server")

settings = get_settings()


def _redact_secrets(raw: str) -> str:
    """Masks query keys, Bearer tokens, and provider API key patterns in logs/errors."""
    if not raw:
        return raw
    masked = re.sub(r"([?&](?:key|api_key|apikey|token)=)[^&\s]+", r"\1[REDACTED]", raw, flags=re.IGNORECASE)
    masked = re.sub(r"Bearer\s+[A-Za-z0-9\-._~+/]+=*", "Bearer [REDACTED]", masked, flags=re.IGNORECASE)
    masked = re.sub(r"\bAIza[0-9A-Za-z\-_]{12,}", "AIza[REDACTED]", masked)
    masked = re.sub(r"\bsk-[A-Za-z0-9\-_]{12,}", "sk-[REDACTED]", masked)
    return masked

app = FastAPI(
    title="HiTech Sovereign Proxy",
    description="Privacy-preserving backend proxy for HiTech Sovereign AI Assistant",
    version="1.0.0",
)

# ------------------------------------------------------------------------------
# Daily Quota Tracking (Memory-backed with daily auto-reset)
# ------------------------------------------------------------------------------
_QUOTA_USAGE: dict[str, dict[str, int]] = {}

def _check_and_increment_image_quota(client_id: str) -> int:
    import datetime
    today = datetime.date.today().isoformat()
    if client_id not in _QUOTA_USAGE or _QUOTA_USAGE[client_id].get("date") != today:
        _QUOTA_USAGE[client_id] = {"date": today, "count": 0}

    usage = _QUOTA_USAGE[client_id]["count"]
    daily_quota = settings.IMAGE_DAILY_QUOTA
    if usage >= daily_quota:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=f"Daily image generation quota reached ({daily_quota}/{daily_quota}). Resets at midnight.",
        )
    _QUOTA_USAGE[client_id]["count"] += 1
    return max(0, daily_quota - (usage + 1))

# ------------------------------------------------------------------------------
# Security Middlewares
# ------------------------------------------------------------------------------

# 1. CORS configured for local and LAN origins (configurable via ALLOWED_ORIGIN_REGEX)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_origin_regex=settings.ALLOWED_ORIGIN_REGEX,
    allow_credentials=True,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["*"],
)


# 2. Request Payload Size Limiter (1MB for chat JSON, 10MB for audio/image uploads)
@app.middleware("http")
async def request_size_limit_middleware(request: Request, call_next):
    path = request.url.path
    is_media = path.endswith("/transcribe") or "/image/" in path or path.startswith("/v1/image")
    max_size = 10 * 1024 * 1024 if is_media else 1 * 1024 * 1024
    content_length = request.headers.get("content-length")
    if content_length and int(content_length) > max_size:
        return JSONResponse(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            content={"detail": f"Payload exceeds maximum allowed size ({max_size // (1024*1024)}MB)"},
        )
    return await call_next(request)


# 3. Privacy & Telemetry Log Middleware (omits message payloads)
@app.middleware("http")
async def privacy_audit_log_middleware(request: Request, call_next):
    start_time = time.time()
    response = await call_next(request)
    elapsed_ms = int((time.time() - start_time) * 1000)
    # Log only method, path, status, and duration (ZERO conversation data)
    logger.info(f"{request.method} {request.url.path} -> {response.status_code} ({elapsed_ms}ms)")
    return response


# ------------------------------------------------------------------------------
# Endpoints
# ------------------------------------------------------------------------------

@app.get("/health", response_model=HealthResponse)
async def health_check():
    """Health check reporting provider status and active models without sensitive secrets."""
    current_settings = get_settings()
    return HealthResponse(
        status="ok",
        provider=current_settings.LLM_PROVIDER,
        chat_model=current_settings.CHAT_MODEL if current_settings.LLM_PROVIDER == "gemini" else current_settings.OLLAMA_MODEL,
        version="1.0.0",
    )


@app.get("/v1/settings/key-status", response_model=KeyStatusResponse)
async def get_key_status():
    """Reports whether a real, non-placeholder API key is active."""
    current_settings = get_settings()
    has_key = bool(current_settings.get_sanitized_gemini_key())
    return KeyStatusResponse(
        has_key=has_key,
        provider=current_settings.LLM_PROVIDER,
        chat_model=current_settings.CHAT_MODEL,
    )


@app.post("/v1/settings/gemini-key")
async def save_gemini_key(
    payload: SetApiKeyRequest,
    device_id: str = Depends(verify_device_token),
):
    """
    Saves and activates user's Gemini API key without restarting server.
    Persists to backend/.env and triggers settings reload.
    Requires authenticated device token and rejects newline injection.
    """
    raw_key = payload.api_key or ""
    if any(ch in raw_key for ch in ("\r", "\n", "\x00")):
        raise HTTPException(status_code=400, detail="Invalid API key format.")
    new_key = raw_key.strip()
    if not new_key or any(ch.isspace() for ch in new_key):
        raise HTTPException(status_code=400, detail="API key cannot be empty or contain spaces")

    from pathlib import Path
    backend_env = Path(__file__).resolve().parent / ".env"
    lines = []
    if backend_env.exists():
        lines = backend_env.read_text(encoding="utf-8").splitlines()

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

    # Also update root .env if it exists
    root_env = Path(__file__).resolve().parent.parent / ".env"
    if root_env.exists():
        root_env.write_text("\n".join(new_lines) + "\n", encoding="utf-8")

    # Reload active settings
    reloaded = reload_settings()
    return {
        "status": "ok",
        "message": "Gemini API Key saved and activated successfully!",
        "has_key": bool(reloaded.get_sanitized_gemini_key()),
    }


@app.get("/v1/market/quotes")
async def get_market_quotes(refresh: bool = False):
    """
    Returns real-time global financial market benchmarks and sentiment (S&P 500, NASDAQ, Gold, Bitcoin, 10Y Yield, Oil).
    Backed by in-memory 30s cache with live upstream fallbacks.
    """
    quotes = await fetch_live_market_quotes(force_refresh=refresh)
    return {"status": "ok", "timestamp": time.time(), "markets": quotes}


@app.get("/v1/market/economic-calendar")
async def get_economic_calendar(refresh: bool = False):
    """
    Returns high-impact economic calendar events (FOMC meetings, CPI releases, NFP, GDP, Central Bank rate decisions).
    Contains exact date, time, impact rating, forecasts, previous figures, and contextual executive briefing notes.
    """
    events = await fetch_economic_calendar(force_refresh=refresh)
    return {"status": "ok", "timestamp": time.time(), "events": events}


@app.post("/v1/auth/register", response_model=AuthRegisterResponse)
async def register_device(payload: AuthRegisterRequest):
    """
    Issues a short-lived cryptographically signed token for anonymous device authentication.
    """
    token, device_id, expires = create_device_token(payload.device_id)
    return AuthRegisterResponse(
        token=token,
        device_id=device_id,
        expires_in_minutes=expires,
    )


@app.post("/v1/chat/stream")
async def chat_stream(
    payload: ChatStreamRequest,
    device_id: str = Depends(verify_device_token),
):
    """
    Streams the assistant's reply via Server-Sent Events (SSE).
    Protected by per-device rate limiting and server-side concurrency queuing.
    """
    # 1. Enforce device rate limits
    limiter = get_rate_limiter()
    await limiter.check(device_id)

    # 2. Acquire slot in free-tier concurrency queue
    queue = get_request_queue()
    await queue.acquire(timeout=15.0)

    provider = get_llm_provider()

    async def sse_event_generator() -> AsyncIterator[str]:
        try:
            async for token_chunk in provider.stream_chat(
                history=payload.history,
                persona=payload.persona,
                memories=payload.memories,
            ):
                # Standard SSE data frame
                yield f"data: {json.dumps({'token': token_chunk})}\n\n"

            # Completion marker
            yield "event: done\ndata: [DONE]\n\n"

        except LlmRateLimitError as e:
            logger.warning(f"Rate limit event triggered: {e.message}")
            error_payload = json.dumps({"code": e.code, "message": e.message, "retry_after": e.retry_after})
            yield f"event: error\ndata: {error_payload}\n\n"

        except LlmProviderError as e:
            logger.error(f"Provider error event: {e.message}")
            error_payload = json.dumps({"code": e.code, "message": e.message})
            yield f"event: error\ndata: {error_payload}\n\n"

        except Exception as e:
            logger.error(f"Unhandled stream exception: {_redact_secrets(str(e))}")
            error_payload = json.dumps({"code": "INTERNAL_ERROR", "message": "An unexpected error occurred."})
            yield f"event: error\ndata: {error_payload}\n\n"

        finally:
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
async def generate_title(
    payload: TitleRequest,
    device_id: str = Depends(verify_device_token),
):
    """Generates a concise 3-5 word conversation title."""
    limiter = get_rate_limiter()
    await limiter.check(device_id)

    provider = get_llm_provider()
    title = await provider.generate_title(payload.history)
    return TitleResponse(title=title)


@app.post("/v1/transcribe")
async def transcribe_audio(
    file: UploadFile = File(...),
    device_id: str = Depends(verify_device_token),
):
    """
    Self-hosted audio transcription fallback using faster-whisper.
    Accepts multipart/form-data audio file.
    """
    limiter = get_rate_limiter()
    await limiter.check(device_id)

    try:
        content = await file.read()
        transcription = await transcribe_audio_bytes(content, filename=file.filename or "audio.wav")
        return {"text": transcription}
    except Exception as e:
        safe_err = _redact_secrets(str(e))
        logger.error(f"Transcription error: {safe_err}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Transcription failed: {safe_err}",
        )


# ==============================================================================
# Image Studio Endpoints (v1)
# ==============================================================================

ALLOWED_IMAGE_MIMES = {"image/jpeg", "image/png", "image/webp"}


@app.get("/v1/image/providers")
async def get_image_providers():
    """Returns registration, configuration status, and capabilities of all image providers."""
    return {"providers": list_available_providers(), "daily_quota": settings.IMAGE_DAILY_QUOTA}


@app.post("/v1/image/magic-prompt", response_model=MagicPromptResponse)
async def magic_prompt_endpoint(req: MagicPromptRequest):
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
async def intent_route_endpoint(req: IntentRouteRequest):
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


@app.post("/v1/image/generate", response_model=ImageGenerateResponse)
async def v1_generate_image(req: ImageGenerateRequest, request: Request):
    """
    Primary Image Studio generation endpoint.
    Supports 1-4 variants, Magic Prompt expansion, Hinglish translation,
    and automatic failover down the provider fallback order.
    """
    client_ip = request.client.host if request.client else "unknown"
    quota_left = _check_and_increment_image_quota(client_ip)

    start_time = time.time()
    logger.info(f"Generating image (style={req.style}, variants={req.variants}, prompt_chars={len(req.prompt)})")

    # 1. Expand prompt if magic_prompt requested
    expanded_meta = await expand_magic_prompt(
        prompt=req.prompt,
        style=req.style,
        aspect=req.aspect,
        enable_magic=req.magic_prompt,
    )
    final_prompt = expanded_meta["final_prompt"]
    neg_prompt = req.negative_prompt or expanded_meta["negative_prompt"]

    # Aspect resolution mapping
    aspect_map = {
        "1:1": (1024, 1024),
        "4:5": (896, 1152),
        "9:16": (768, 1344),
        "16:9": (1344, 768),
    }
    width, height = aspect_map.get(req.aspect, (1024, 1024))

    # 2. Generate variant(s)
    import base64
    images_b64 = []
    active_seed = req.seed if req.seed is not None else int(time.time() * 1000) % 10000000
    used_provider = "unknown"
    used_model = "unknown"
    is_mock = False

    for i in range(req.variants):
        variant_seed = active_seed + i
        res = await execute_generate_with_fallback(
            prompt=final_prompt,
            style=req.style,
            aspect=req.aspect,
            seed=variant_seed,
            negative_prompt=neg_prompt,
            width=width,
            height=height,
        )
        images_b64.append(base64.b64encode(res.image_bytes).decode("utf-8"))
        used_provider = res.provider
        used_model = res.model
        is_mock = res.is_mock

    latency_ms = int((time.time() - start_time) * 1000)

    return ImageGenerateResponse(
        status="ok",
        images=images_b64,
        mime_type="image/jpeg",
        seed=active_seed,
        provider=used_provider,
        model=used_model,
        original_prompt=req.prompt,
        final_prompt=final_prompt,
        negative_prompt=neg_prompt,
        is_mock=is_mock,
        latency_ms=latency_ms,
        quota_remaining=quota_left,
    )


@app.post("/v1/image/edit", response_model=ImageEditResponse)
async def v1_edit_image(
    image: UploadFile = File(...),
    instruction: str = Form(...),
    mask: Optional[UploadFile] = File(None),
    seed: Optional[int] = Form(None),
    preferred_provider: Optional[str] = Form(None),
):
    """
    Generative instruction-based image editing.
    Accepts uploaded image + instruction in plain English or Hinglish.
    Translates and refines instructions, then executes edit with capable providers.
    """
    start_time = time.time()

    image_bytes = await image.read()
    if len(image_bytes) == 0:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Uploaded image is empty.")
    if len(image_bytes) > 10 * 1024 * 1024:
        raise HTTPException(status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail="Image exceeds 10MB limit.")

    # Validate image format via MIME or magic bytes / Pillow
    content_type = (image.content_type or "").lower()
    is_valid_image = False

    if content_type in ALLOWED_IMAGE_MIMES or content_type.startswith("image/"):
        is_valid_image = True
    else:
        # Check magic bytes / Pillow for application/octet-stream or generic uploads
        try:
            import io
            from PIL import Image as PILImage
            with PILImage.open(io.BytesIO(image_bytes)) as pil_img:
                if pil_img.format in ("JPEG", "PNG", "WEBP", "MPO", "GIF", "BMP", "TIFF"):
                    is_valid_image = True
        except Exception:
            is_valid_image = False

    if not is_valid_image:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported image type '{content_type}'. Must be JPEG, PNG, or WebP.",
        )

    mask_bytes = None
    if mask:
        mask_bytes = await mask.read()

    # Route and refine instruction
    intent_data = classify_intent(prompt=instruction, has_image=True)
    refined_instruction = intent_data["instruction"]

    logger.info(f"Editing image (instruction_chars={len(instruction)}, refined_chars={len(refined_instruction)})")

    res = await execute_edit_with_fallback(
        image_bytes=image_bytes,
        instruction=refined_instruction,
        mask_bytes=mask_bytes,
        seed=seed,
        preferred_provider=preferred_provider,
    )

    import base64
    b64_output = base64.b64encode(res.image_bytes).decode("utf-8")
    latency_ms = int((time.time() - start_time) * 1000)

    return ImageEditResponse(
        status="ok",
        image=b64_output,
        mime_type=res.mime_type,
        provider=res.provider,
        model=res.model,
        instruction=instruction,
        final_instruction=res.final_prompt or refined_instruction,
        is_mock=res.is_mock,
        latency_ms=latency_ms,
    )


@app.post("/v1/image/describe", response_model=ImageDescribeResponse)
async def v1_describe_image(
    image: UploadFile = File(...),
    preferred_provider: Optional[str] = Form(None),
):
    """Analyzes an image and returns a prompt, visual tags, and colors for re-generation."""
    image_bytes = await image.read()
    if len(image_bytes) == 0:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Uploaded image is empty.")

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
async def generate_image(
    prompt: str,
    style: str = "photorealistic",
    model: Optional[str] = None,
    width: int = 1024,
    height: int = 1024,
    seed: Optional[int] = None,
):
    """Backward-compatible raw image binary stream endpoint."""
    if not prompt or not prompt.strip():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Prompt query is required",
        )

    try:
        res = await execute_generate_with_fallback(
            prompt=prompt,
            style=style,
            seed=seed,
            width=width,
            height=height,
        )
        return Response(
            content=res.image_bytes,
            media_type=res.mime_type,
            headers={
                "Access-Control-Allow-Origin": "*",
                "Cache-Control": "public, max-age=86400",
                "X-Enhanced-Prompt": urllib.parse.quote(res.final_prompt[:200]),
                "X-Provider": res.provider,
                "X-Model": res.model,
            },
        )
    except Exception as e:
        safe_err = _redact_secrets(str(e))
        logger.error(f"Image generation failed: {safe_err}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Could not generate image: {safe_err}",
        )


@app.get("/api/image/enhance-prompt")
async def enhance_image_prompt(prompt: str, style: str = "photorealistic"):
    """Backward-compatible prompt enhancement endpoint."""
    meta = await expand_magic_prompt(prompt=prompt, style=style, enable_magic=True)
    return {
        "original": prompt,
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


