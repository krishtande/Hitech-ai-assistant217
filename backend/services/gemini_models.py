import asyncio
from dataclasses import dataclass, field
import hashlib
import logging
from typing import Any, Iterable, List, Optional

from google import genai

from backend.config import Settings, get_settings
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.gemini.models")


@dataclass
class GeminiModelDiscoveryState:
    """Tracks the result of startup Gemini `models.list()` verification."""

    checked: bool = False
    key_present: bool = False
    key_fingerprint: str = ""
    raw_models: List[str] = field(default_factory=list)
    available_models: List[str] = field(default_factory=list)
    verified_chat_models: List[str] = field(default_factory=list)
    verified_image_models: List[str] = field(default_factory=list)
    missing_models: List[str] = field(default_factory=list)
    discovery_succeeded: bool = False
    discovery_error: Optional[str] = None

    @property
    def active_chat_model(self) -> Optional[str]:
        if self.verified_chat_models:
            return self.verified_chat_models[0]
        return None

    @property
    def active_image_model(self) -> Optional[str]:
        if self.verified_image_models:
            return self.verified_image_models[0]
        return None


_DISCOVERY_STATE = GeminiModelDiscoveryState()


def reset_gemini_model_discovery() -> None:
    """Resets cached startup model discovery state (used by tests & key updates)."""
    global _DISCOVERY_STATE
    _DISCOVERY_STATE = GeminiModelDiscoveryState()


def get_gemini_discovery_state() -> GeminiModelDiscoveryState:
    return _DISCOVERY_STATE


def _normalize_model_id(raw_name: str) -> str:
    cleaned = (raw_name or "").strip()
    if cleaned.startswith("models/"):
        cleaned = cleaned[len("models/") :]
    return cleaned


def _configured_model_chain(settings: Settings) -> List[str]:
    ordered: List[str] = []
    for m in [settings.CHAT_MODEL, *(settings.CHAT_MODEL_FALLBACKS or [])]:
        cleaned = (m or "").strip()
        if cleaned and cleaned not in ordered:
            ordered.append(cleaned)
    return ordered


def _all_configured_gemini_models(settings: Settings) -> List[str]:
    ordered = _configured_model_chain(settings)
    for extra in (settings.TITLE_MODEL, settings.SEARCH_MODEL):
        cleaned = (extra or "").strip()
        if cleaned and cleaned not in ordered:
            ordered.append(cleaned)
    return ordered


def _fingerprint_key(api_key: Optional[str]) -> str:
    if not api_key:
        return ""
    return hashlib.sha256(api_key.encode("utf-8")).hexdigest()[:12]


def _extract_model_ids(raw_items: Iterable[Any]) -> List[str]:
    discovered: List[str] = []
    for item in raw_items:
        name = getattr(item, "name", None)
        if not name and isinstance(item, dict):
            name = item.get("name")
        if not name:
            continue

        actions = getattr(item, "supported_actions", None)
        if actions is None and isinstance(item, dict):
            actions = item.get("supported_actions")
        if actions:
            action_set = {str(a) for a in actions}
            if "generateContent" not in action_set and "streamGenerateContent" not in action_set:
                continue

        normalized = _normalize_model_id(str(name))
        if normalized and normalized not in discovered:
            discovered.append(normalized)
    return discovered


async def verify_gemini_models(
    settings: Optional[Settings] = None,
    client: Optional[Any] = None,
    *,
    force: bool = False,
) -> GeminiModelDiscoveryState:
    """
    Calls Gemini `models.list()` once to verify which configured model IDs actually exist,
    logs the verification outcome cleanly, and drops missing models from the fallback chain.
    """
    global _DISCOVERY_STATE

    active_settings = settings or get_settings()
    sanitized_key = active_settings.get_sanitized_gemini_key()
    key_fp = _fingerprint_key(sanitized_key)

    if (
        not force
        and _DISCOVERY_STATE.checked
        and _DISCOVERY_STATE.key_fingerprint == key_fp
    ):
        return _DISCOVERY_STATE

    chat_chain = _configured_model_chain(active_settings)
    all_configured = _all_configured_gemini_models(active_settings)

    if not sanitized_key and client is None:
        logger.warning(
            "GEMINI_API_KEY is missing; skipping Gemini models.list() check (chat_mode=degraded)."
        )
        _DISCOVERY_STATE = GeminiModelDiscoveryState(
            checked=True,
            key_present=False,
            key_fingerprint="",
            raw_models=[],
            available_models=[],
            verified_chat_models=[],
            missing_models=[],
            discovery_succeeded=False,
            discovery_error="GEMINI_API_KEY is missing",
        )
        return _DISCOVERY_STATE

    try:
        active_client = client or genai.Client(api_key=sanitized_key)
        raw_pager = await asyncio.to_thread(lambda: list(active_client.models.list()))
        live_ids = _extract_model_ids(raw_pager)
        live_set = set(live_ids)

        existing_all = [m for m in all_configured if m in live_set]
        missing_all = [m for m in all_configured if m not in live_set]
        verified_chat = [m for m in chat_chain if m in live_set]

        image_candidates = [
            m
            for m in (
                (active_settings.GEMINI_IMAGE_MODEL or "").strip(),
                "gemini-3.1-flash-lite-image",
                "gemini-3.1-flash-image",
            )
            if m
        ]
        seen_img = set()
        verified_image: List[str] = []
        for m in image_candidates:
            if m not in seen_img and m in live_set:
                seen_img.add(m)
                verified_image.append(m)

        logger.info(
            "Gemini models.list() verified configured models: available=%s missing=%s image=%s",
            existing_all,
            missing_all,
            verified_image,
        )

        _DISCOVERY_STATE = GeminiModelDiscoveryState(
            checked=True,
            key_present=bool(sanitized_key or client is not None),
            key_fingerprint=key_fp,
            raw_models=live_ids,
            available_models=existing_all,
            verified_chat_models=verified_chat,
            verified_image_models=verified_image,
            missing_models=missing_all,
            discovery_succeeded=True,
            discovery_error=None,
        )
        return _DISCOVERY_STATE
    except Exception as exc:
        safe_err = redact_secrets(str(exc))
        logger.warning(f"Gemini models.list() lookup failed ({type(exc).__name__}): {safe_err}")
        _DISCOVERY_STATE = GeminiModelDiscoveryState(
            checked=True,
            key_present=bool(sanitized_key),
            key_fingerprint=key_fp,
            raw_models=[],
            available_models=[],
            verified_chat_models=[],
            missing_models=[],
            discovery_succeeded=False,
            discovery_error=safe_err,
        )
        return _DISCOVERY_STATE


def resolve_runtime_chat_models(settings: Optional[Settings] = None) -> List[str]:
    """
    Returns the active Gemini chat + fallback candidate chain.
    If startup `models.list()` succeeded, missing models are dropped from the chain.
    """
    active_settings = settings or get_settings()
    configured = _configured_model_chain(active_settings)
    state = _DISCOVERY_STATE

    if state.discovery_succeeded:
        # Respect live verification strictly by returning only verified models (empty if none exist)
        return list(state.verified_chat_models)

    return configured


def is_gemini_image_available(
    model_name: Optional[str] = None,
    settings: Optional[Settings] = None,
) -> bool:
    """
    Returns False without network delay when startup `models.list()` succeeded
    and confirmed the configured Gemini image model (or key) has no image access.
    """
    active_settings = settings or get_settings()
    if not active_settings.get_sanitized_gemini_key():
        return False

    state = _DISCOVERY_STATE
    if not state.checked or not state.discovery_succeeded:
        return True

    target = (model_name or active_settings.GEMINI_IMAGE_MODEL or "").strip()
    if not target:
        return False
    return target in state.raw_models
