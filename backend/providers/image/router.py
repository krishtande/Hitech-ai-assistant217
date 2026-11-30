import logging
from typing import Optional, List, Dict, Any, Callable, Awaitable
from backend.config import get_settings
from backend.providers.image.base import BaseImageProvider, ImageResult
from backend.providers.image.mock_provider import MockImageProvider
from backend.providers.image.pollinations_provider import PollinationsImageProvider
from backend.providers.image.aihorde_provider import AiHordeImageProvider
from backend.providers.image.cloudflare_provider import CloudflareImageProvider
from backend.providers.image.huggingface_provider import HuggingFaceImageProvider
from backend.providers.image.gemini_provider import GeminiImageProvider
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.image.router")

_PROVIDERS: Dict[str, BaseImageProvider] = {}


def init_providers() -> Dict[str, BaseImageProvider]:
    """Instantiate and cache provider singletons."""
    global _PROVIDERS
    if not _PROVIDERS:
        _PROVIDERS = {
            "mock": MockImageProvider(),
            "pollinations": PollinationsImageProvider(),
            "aihorde": AiHordeImageProvider(),
            "cloudflare": CloudflareImageProvider(),
            "huggingface": HuggingFaceImageProvider(),
            "gemini": GeminiImageProvider(),
        }
    return _PROVIDERS


def get_provider(name: Optional[str] = None) -> BaseImageProvider:
    """
    Get a specific provider by name or default configured provider.
    Falls back to mock provider if unknown.
    """
    providers = init_providers()
    settings = get_settings()
    provider_name = (name or settings.IMAGE_PROVIDER or "aihorde").lower().strip()

    if provider_name in providers:
        return providers[provider_name]

    logger.warning(f"Requested image provider '{provider_name}' not found. Falling back to mock.")
    return providers["mock"]


def get_fallback_chain(require_edit: bool = False, require_describe: bool = False) -> List[BaseImageProvider]:
    """
    Returns ordered list of providers according to IMAGE_PROVIDER_FALLBACK_ORDER.
    Filters providers based on required capabilities (supports_edit, supports_describe).
    """
    providers = init_providers()
    settings = get_settings()

    raw_order = settings.IMAGE_PROVIDER_FALLBACK_ORDER or "gemini,cloudflare,aihorde,pollinations,mock"
    names = [n.strip().lower() for n in raw_order.split(",") if n.strip()]

    # Make sure configured primary provider is at the front
    primary = (settings.IMAGE_PROVIDER or "aihorde").lower().strip()
    if primary in names:
        names.remove(primary)
    names.insert(0, primary)

    # Ensure zero-key AI Horde provider sits before final mock safety net
    if "aihorde" not in names:
        names.append("aihorde")

    # Always ensure mock is at the very end as a safety net
    if "mock" in names:
        names.remove("mock")
    names.append("mock")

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


async def execute_generate_with_fallback(
    prompt: str,
    style: str = "photorealistic",
    aspect: str = "1:1",
    seed: Optional[int] = None,
    negative_prompt: Optional[str] = None,
    preferred_provider: Optional[str] = None,
    width: int = 1024,
    height: int = 1024,
) -> ImageResult:
    """
    Executes image generation with automatic failover down the fallback chain.
    """
    chain = get_fallback_chain(require_edit=False)
    if preferred_provider:
        pref = get_provider(preferred_provider)
        chain = [pref] + [p for p in chain if p.name != pref.name]

    last_error: Optional[Exception] = None

    for provider in chain:
        try:
            logger.info(f"Image generation attempting with provider: {provider.name}")
            result = await provider.generate(
                prompt=prompt,
                style=style,
                aspect=aspect,
                seed=seed,
                negative_prompt=negative_prompt,
                width=width,
                height=height,
            )
            return result
        except Exception as e:
            logger.warning(
                f"Image generation failed on provider '{provider.name}': {redact_secrets(str(e))}. "
                f"Falling back to next provider in chain."
            )
            last_error = e

    # If all in chain failed, fallback directly to MockProvider
    mock = init_providers()["mock"]
    logger.error(f"All image providers failed. Final fallback to mock provider. Last error: {redact_secrets(str(last_error))}")
    return await mock.generate(
        prompt=prompt,
        style=style,
        aspect=aspect,
        seed=seed,
        negative_prompt=negative_prompt,
        width=width,
        height=height,
    )


async def execute_edit_with_fallback(
    image_bytes: bytes,
    instruction: str,
    mask_bytes: Optional[bytes] = None,
    seed: Optional[int] = None,
    preferred_provider: Optional[str] = None,
) -> ImageResult:
    """
    Executes image editing with automatic failover down editing-capable providers.
    """
    chain = get_fallback_chain(require_edit=True)
    if preferred_provider:
        pref = get_provider(preferred_provider)
        if pref.supports_edit:
            chain = [pref] + [p for p in chain if p.name != pref.name]

    last_error: Optional[Exception] = None

    for provider in chain:
        try:
            logger.info(f"Image edit attempting with provider: {provider.name}")
            result = await provider.edit(
                image_bytes=image_bytes,
                instruction=instruction,
                mask_bytes=mask_bytes,
                seed=seed,
            )
            return result
        except Exception as e:
            logger.warning(
                f"Image edit failed on provider '{provider.name}': {redact_secrets(str(e))}. "
                f"Falling back to next provider."
            )
            last_error = e

    # Fallback to mock
    mock = init_providers()["mock"]
    logger.error(f"All image edit providers failed. Final fallback to mock provider. Last error: {redact_secrets(str(last_error))}")
    return await mock.edit(
        image_bytes=image_bytes,
        instruction=instruction,
        mask_bytes=mask_bytes,
        seed=seed,
    )


async def execute_describe_with_fallback(
    image_bytes: bytes,
    preferred_provider: Optional[str] = None,
) -> Dict[str, Any]:
    """
    Executes image description with fallback.
    """
    chain = get_fallback_chain(require_describe=True)
    if preferred_provider:
        pref = get_provider(preferred_provider)
        if pref.supports_describe:
            chain = [pref] + [p for p in chain if p.name != pref.name]

    last_error: Optional[Exception] = None

    for provider in chain:
        try:
            return await provider.describe(image_bytes=image_bytes)
        except Exception as e:
            logger.warning(f"Image describe failed on provider '{provider.name}': {str(e)}")
            last_error = e

    mock = init_providers()["mock"]
    return await mock.describe(image_bytes=image_bytes)


def list_available_providers() -> List[Dict[str, Any]]:
    """Returns status and capabilities of all registered image providers."""
    providers = init_providers()
    status_list = []
    for name, p in providers.items():
        is_conf = True
        if hasattr(p, "is_configured"):
            is_conf = p.is_configured()
        status_list.append({
            "name": name,
            "configured": is_conf,
            "supports_generate": p.supports_generate,
            "supports_edit": p.supports_edit,
            "supports_describe": p.supports_describe,
        })
    return status_list
