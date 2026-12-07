import asyncio
import logging
from typing import Any, Awaitable, Callable, Dict, List, Optional

from backend.config import get_settings
from backend.providers.image.aihorde_provider import AiHordeImageProvider
from backend.providers.image.base import (
    BaseImageProvider,
    ImageGenerationError,
    ImageProviderUnavailableError,
    ImageResult,
)
from backend.providers.image.cloudflare_provider import CloudflareImageProvider
from backend.providers.image.gemini_provider import GeminiImageProvider
from backend.providers.image.huggingface_provider import HuggingFaceImageProvider
from backend.providers.image.mock_provider import MockImageProvider
from backend.providers.image.pollinations_provider import PollinationsImageProvider
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.image.router")

DEFAULT_FALLBACK_ORDER = ("gemini", "cloudflare", "pollinations", "aihorde")
DEFAULT_PROVIDER_TIMEOUT_SECONDS = 40.0

_PROVIDERS: Dict[str, BaseImageProvider] = {}


def init_providers() -> Dict[str, BaseImageProvider]:
    """Instantiate and cache provider singletons."""
    global _PROVIDERS
    if not _PROVIDERS:
        _PROVIDERS = {
            "gemini": GeminiImageProvider(),
            "cloudflare": CloudflareImageProvider(),
            "pollinations": PollinationsImageProvider(),
            "aihorde": AiHordeImageProvider(),
            "huggingface": HuggingFaceImageProvider(),
            "mock": MockImageProvider(),
        }
    return _PROVIDERS


def reset_providers() -> None:
    """Clear singleton provider instances (used by tests)."""
    _PROVIDERS.clear()


def get_provider(name: Optional[str] = None) -> BaseImageProvider:
    """Get a specific registered provider by name (defaulting to settings.IMAGE_PROVIDER, never AI Horde)."""
    providers = init_providers()
    settings = get_settings()
    requested = (name or settings.IMAGE_PROVIDER or "gemini").lower().strip()
    if name is None and requested == "aihorde":
        requested = "gemini"
    if requested in providers:
        return providers[requested]
    logger.warning("Requested image provider '%s' not found; using 'gemini'.", requested)
    return providers["gemini"]


def get_fallback_chain(require_edit: bool = False, require_describe: bool = False) -> List[BaseImageProvider]:
    """
    Return ordered real providers following IMAGE_PROVIDER_FALLBACK_ORDER
    (default: gemini, cloudflare, pollinations, aihorde).
    AI Horde sits last and never default; MockImageProvider is NEVER placed in the chain.
    """
    providers = init_providers()
    settings = get_settings()

    raw_order = settings.IMAGE_PROVIDER_FALLBACK_ORDER or ",".join(DEFAULT_FALLBACK_ORDER)
    names = [n.strip().lower() for n in raw_order.split(",") if n.strip() and n.strip().lower() != "mock"]

    primary = (settings.IMAGE_PROVIDER or "gemini").lower().strip()
    if primary and primary != "mock" and primary != "aihorde":
        if primary in names:
            names.remove(primary)
        names.insert(0, primary)

    # Guarantee AI Horde sits last as the final live fallback and never leads.
    if "aihorde" in names:
        names.remove("aihorde")
    names.append("aihorde")

    chain: List[BaseImageProvider] = []
    seen = set()
    for name in names:
        if name in seen:
            continue
        p = providers.get(name)
        if not p:
            continue
        if require_edit and not p.supports_edit:
            continue
        if require_describe and not p.supports_describe:
            continue
        chain.append(p)
        seen.add(name)

    return chain


async def _notify_progress(
    callback: Optional[Callable[[str, str, Optional[str]], Awaitable[None]]],
    stage: str,
    provider: str,
    model: Optional[str] = None,
) -> None:
    if callback is None:
        return
    try:
        await callback(stage, provider, model)
    except Exception as exc:
        logger.debug("Progress callback ignored error: %s", redact_secrets(str(exc)))


def _provider_model_hint(provider: BaseImageProvider) -> str:
    settings = get_settings()
    if provider.name == "gemini":
        return (getattr(settings, "GEMINI_IMAGE_MODEL", None) or "gemini-3.1-flash-lite-image").strip()
    if provider.name == "cloudflare":
        return "@cf/black-forest-labs/flux-1-schnell"
    if provider.name == "pollinations":
        return "flux"
    if provider.name == "aihorde":
        return "stable_diffusion"
    return provider.name


async def _run_with_timeout_and_retry(
    provider: BaseImageProvider,
    op_name: str,
    invoke_fn: Callable[[], Awaitable[Any]],
    timeout_seconds: float,
) -> Any:
    """Execute one provider operation with strict timeout and one retry; skip unavailable providers immediately."""
    if not provider.is_configured():
        raise ImageProviderUnavailableError(
            f"{provider.name.upper()}_UNAVAILABLE",
            f"Provider '{provider.name}' is not configured or unavailable for active key.",
        )

    last_exc: Optional[Exception] = None
    for attempt in range(2):
        try:
            return await asyncio.wait_for(invoke_fn(), timeout=timeout_seconds)
        except (ImageProviderUnavailableError, ImageGenerationError):
            raise
        except asyncio.TimeoutError as exc:
            last_exc = TimeoutError(f"Provider '{provider.name}' timed out after {timeout_seconds:.0f}s")
            logger.warning(
                "%s timed out on '%s' (attempt %d/2 after %.0fs)",
                op_name,
                provider.name,
                attempt + 1,
                timeout_seconds,
            )
            if attempt == 0:
                await asyncio.sleep(0.1)
                continue
            raise last_exc from exc
        except Exception as exc:
            last_exc = exc
            logger.warning(
                "%s failed on '%s' (attempt %d/2): %s",
                op_name,
                provider.name,
                attempt + 1,
                redact_secrets(str(exc)),
            )
            if attempt == 0:
                await asyncio.sleep(0.1)
                continue
            raise

    assert last_exc is not None
    raise last_exc


def _summarize_failure(failures: List[tuple[str, str, Optional[str]]]) -> ImageGenerationError:
    all_timed_out = bool(failures) and all("timed out" in msg.lower() for _, msg, _ in failures)
    any_content_blocked = any(
        (code == "CONTENT_BLOCKED")
        or any(tok in msg.lower() for tok in ("content_blocked", "safety", "nsfw", "prohibited", "policy"))
        for _, msg, code in failures
    )
    any_rate_limit = any("429" in msg or "quota" in msg.lower() for _, msg, _ in failures)

    if any_content_blocked:
        code = "CONTENT_BLOCKED"
        status_code = 400
    elif all_timed_out:
        code = "IMAGE_TIMEOUT"
        status_code = 504
    elif any_rate_limit:
        code = "IMAGE_UPSTREAM_RATE_LIMITED"
        status_code = 503
    else:
        code = "IMAGE_GENERATION_FAILED"
        status_code = 503

    summary = "; ".join(f"{name}: {msg}" for name, msg, _ in failures) or "No image providers succeeded."
    return ImageGenerationError(code=code, message=summary, status_code=status_code)


async def execute_generate_with_fallback(
    prompt: str,
    style: str = "photoreal",
    aspect: str = "1:1",
    seed: Optional[int] = None,
    negative_prompt: Optional[str] = None,
    preferred_provider: Optional[str] = None,
    width: int = 1024,
    height: int = 1024,
    on_progress: Optional[Callable[[str, str, Optional[str]], Awaitable[None]]] = None,
) -> ImageResult:
    """
    Executes text-to-image generation down the configured fallback chain:
    40s timeout + 1 retry per provider; never fabricates a placeholder on failure.
    """
    settings = get_settings()
    timeout_seconds = float(getattr(settings, "IMAGE_PROVIDER_TIMEOUT_SECONDS", DEFAULT_PROVIDER_TIMEOUT_SECONDS))

    if preferred_provider:
        pref = get_provider(preferred_provider)
        if preferred_provider.lower().strip() == "mock":
            return await pref.generate(
                prompt=prompt,
                style=style,
                aspect=aspect,
                seed=seed,
                negative_prompt=negative_prompt,
                width=width,
                height=height,
            )
        chain = [pref] + [p for p in get_fallback_chain(require_edit=False) if p.name != pref.name]
    else:
        chain = get_fallback_chain(require_edit=False)

    failures: List[tuple[str, str, Optional[str]]] = []

    for provider in chain:
        try:
            logger.info("Image generation attempting provider=%s", provider.name)
            if provider.is_configured():
                await _notify_progress(on_progress, "generating", provider.name, _provider_model_hint(provider))
            result: ImageResult = await _run_with_timeout_and_retry(
                provider,
                "Image generation",
                lambda p=provider: p.generate(
                    prompt=prompt,
                    style=style,
                    aspect=aspect,
                    seed=seed,
                    negative_prompt=negative_prompt,
                    width=width,
                    height=height,
                ),
                timeout_seconds=timeout_seconds,
            )
            if result.is_mock or not result.image_bytes:
                raise RuntimeError(f"Provider '{provider.name}' returned empty/placeholder output.")
            return result
        except ImageGenerationError as gen_err:
            if gen_err.code == "CONTENT_BLOCKED":
                raise
            failures.append((provider.name, redact_secrets(gen_err.message), gen_err.code))
        except ImageProviderUnavailableError as unavail:
            logger.info("Skipping provider '%s' without delay: %s", provider.name, unavail.message)
            failures.append((provider.name, redact_secrets(unavail.message), unavail.code))
        except Exception as exc:
            failures.append((provider.name, redact_secrets(str(exc)), None))

    raise _summarize_failure(failures)


async def execute_edit_with_fallback(
    image_bytes: bytes,
    instruction: str,
    mask_bytes: Optional[bytes] = None,
    seed: Optional[int] = None,
    preferred_provider: Optional[str] = None,
    on_progress: Optional[Callable[[str, str, Optional[str]], Awaitable[None]]] = None,
) -> ImageResult:
    """Executes image editing across editing-capable providers (40s timeout + 1 retry, no mock placeholder)."""
    settings = get_settings()
    timeout_seconds = float(getattr(settings, "IMAGE_PROVIDER_TIMEOUT_SECONDS", DEFAULT_PROVIDER_TIMEOUT_SECONDS))

    if preferred_provider and preferred_provider.lower().strip() == "mock":
        return await get_provider("mock").edit(
            image_bytes=image_bytes,
            instruction=instruction,
            mask_bytes=mask_bytes,
            seed=seed,
        )

    chain = get_fallback_chain(require_edit=True)
    if preferred_provider:
        pref = get_provider(preferred_provider)
        if pref.supports_edit:
            chain = [pref] + [p for p in chain if p.name != pref.name]

    failures: List[tuple[str, str, Optional[str]]] = []
    for provider in chain:
        try:
            logger.info("Image edit attempting provider=%s", provider.name)
            if provider.is_configured():
                await _notify_progress(on_progress, "generating", provider.name, _provider_model_hint(provider))
            result: ImageResult = await _run_with_timeout_and_retry(
                provider,
                "Image edit",
                lambda p=provider: p.edit(
                    image_bytes=image_bytes,
                    instruction=instruction,
                    mask_bytes=mask_bytes,
                    seed=seed,
                ),
                timeout_seconds=timeout_seconds,
            )
            if result.is_mock or not result.image_bytes:
                raise RuntimeError(f"Provider '{provider.name}' returned empty/placeholder edit output.")
            return result
        except ImageGenerationError as gen_err:
            if gen_err.code == "CONTENT_BLOCKED":
                raise
            failures.append((provider.name, redact_secrets(gen_err.message), gen_err.code))
        except ImageProviderUnavailableError as unavail:
            failures.append((provider.name, redact_secrets(unavail.message), unavail.code))
        except Exception as exc:
            failures.append((provider.name, redact_secrets(str(exc)), None))

    raise _summarize_failure(failures)


async def execute_describe_with_fallback(
    image_bytes: bytes,
    preferred_provider: Optional[str] = None,
) -> Dict[str, Any]:
    """Executes image description across vision-capable providers (never returns fake placeholder)."""
    settings = get_settings()
    timeout_seconds = float(getattr(settings, "IMAGE_PROVIDER_TIMEOUT_SECONDS", DEFAULT_PROVIDER_TIMEOUT_SECONDS))

    if preferred_provider and preferred_provider.lower().strip() == "mock":
        return await get_provider("mock").describe(image_bytes=image_bytes)

    chain = get_fallback_chain(require_describe=True)
    if preferred_provider:
        pref = get_provider(preferred_provider)
        if pref.supports_describe:
            chain = [pref] + [p for p in chain if p.name != pref.name]

    failures: List[tuple[str, str, Optional[str]]] = []
    for provider in chain:
        try:
            return await _run_with_timeout_and_retry(
                provider,
                "Image describe",
                lambda p=provider: p.describe(image_bytes=image_bytes),
                timeout_seconds=timeout_seconds,
            )
        except ImageProviderUnavailableError as unavail:
            failures.append((provider.name, redact_secrets(unavail.message), unavail.code))
        except Exception as exc:
            failures.append((provider.name, redact_secrets(str(exc)), None))

    raise _summarize_failure(failures)


def list_available_providers() -> List[Dict[str, Any]]:
    """Returns status and capabilities of real configured providers."""
    providers = init_providers()
    return [
        {
            "name": name,
            "configured": p.is_configured(),
            "supports_generate": p.supports_generate,
            "supports_edit": p.supports_edit,
            "supports_describe": p.supports_describe,
        }
        for name, p in providers.items()
        if name != "mock"
    ]
