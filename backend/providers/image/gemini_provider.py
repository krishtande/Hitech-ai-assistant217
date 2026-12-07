import asyncio
import base64
import json
import logging
import random
from typing import Any, Dict, List, Optional, Tuple

from google import genai
from google.genai import errors as genai_errors
from google.genai import types

from backend.config import get_settings
from backend.providers.image.base import (
    BaseImageProvider,
    ImageGenerationError,
    ImageProviderUnavailableError,
    ImageResult,
)
from backend.services.gemini_models import (
    get_gemini_discovery_state,
    is_gemini_image_available,
)
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.image.gemini")

_ALLOWED_ASPECTS = {"1:1", "16:9", "9:16", "4:5"}


def _detect_image_mime(image_bytes: bytes) -> str:
    if image_bytes.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if len(image_bytes) > 12 and image_bytes[:4] == b"RIFF" and image_bytes[8:12] == b"WEBP":
        return "image/webp"
    return "image/jpeg"


def _is_safety_block_text(text: str) -> bool:
    low = (text or "").lower()
    return any(
        token in low
        for token in ("safety", "prohibited", "blocklist", "blocked", "image_safety", "nsfw", "sexual", "harmful")
    )


def _extract_image_bytes_from_response(response: Any) -> Tuple[bytes, str]:
    prompt_feedback = getattr(response, "prompt_feedback", None)
    block_reason = str(getattr(prompt_feedback, "block_reason", "") or "").strip()
    if block_reason and block_reason.upper() not in ("BLOCK_REASON_UNSPECIFIED", "NONE"):
        raise ImageGenerationError(
            "CONTENT_BLOCKED",
            f"Prompt was blocked by Gemini safety filter ({block_reason}). Please adjust your prompt.",
            status_code=400,
        )

    candidates = getattr(response, "candidates", None) or []
    for cand in candidates:
        finish_reason = str(getattr(cand, "finish_reason", "") or "").upper()
        if any(tag in finish_reason for tag in ("SAFETY", "PROHIBITED", "BLOCKLIST", "SPII")):
            raise ImageGenerationError(
                "CONTENT_BLOCKED",
                f"Output blocked by Gemini safety filter ({finish_reason}). Please try another prompt.",
                status_code=400,
            )
        content = getattr(cand, "content", None)
        parts = getattr(content, "parts", None) or []
        for part in parts:
            inline_data = getattr(part, "inline_data", None)
            if inline_data is None:
                continue
            raw = getattr(inline_data, "data", None)
            mime = getattr(inline_data, "mime_type", None) or "image/png"
            if isinstance(raw, (bytes, bytearray)) and len(raw) > 0:
                return bytes(raw), mime
            if isinstance(raw, str) and raw.strip():
                decoded = base64.b64decode(raw)
                if decoded:
                    return decoded, mime
    raise RuntimeError("Gemini generateContent response contained no image output parts.")


def _map_aspect_ratio(aspect: str) -> str:
    cleaned = (aspect or "1:1").strip()
    if cleaned in _ALLOWED_ASPECTS:
        return cleaned
    return "1:1"


class GeminiImageProvider(BaseImageProvider):
    """
    Google Gemini native image generation and editing provider using `generateContent`.
    Configured via `GEMINI_IMAGE_MODEL` (default: `gemini-3.1-flash-lite-image`,
    higher quality option: `gemini-3.1-flash-image`).
    Verifies availability via startup `models.list()` so keys without image access
    fail over immediately with zero network delay.
    """

    name: str = "gemini"
    supports_generate: bool = True
    supports_edit: bool = True
    supports_describe: bool = True

    def __init__(
        self,
        api_key: Optional[str] = None,
        model: Optional[str] = None,
        client: Optional[Any] = None,
    ):
        self._explicit_api_key = api_key
        self._explicit_model = model
        self._explicit_client = client

    def _effective_api_key(self) -> Optional[str]:
        return self._explicit_api_key or get_settings().get_sanitized_gemini_key()

    def _effective_model(self) -> str:
        return (self._explicit_model or get_settings().GEMINI_IMAGE_MODEL or "gemini-3.1-flash-lite-image").strip()

    def _build_client(self, api_key: str) -> Any:
        if self._explicit_client is not None:
            return self._explicit_client
        return genai.Client(api_key=api_key)

    def is_configured(self) -> bool:
        api_key = self._effective_api_key()
        if not api_key:
            return False
        if self._explicit_client is not None:
            return True
        return is_gemini_image_available(self._effective_model())

    def _ensure_available_or_raise(self) -> Tuple[str, str]:
        api_key = self._effective_api_key()
        model = self._effective_model()
        if not api_key:
            raise ImageProviderUnavailableError(
                "GEMINI_KEY_MISSING",
                "Gemini API Key is not configured.",
            )
        if self._explicit_client is None and not is_gemini_image_available(model):
            raise ImageProviderUnavailableError(
                "GEMINI_IMAGE_MODEL_UNAVAILABLE",
                f"Gemini image model '{model}' is not available on this API key according to startup models.list().",
            )
        return api_key, model

    async def _call_image_generate_content(
        self,
        client: Any,
        model: str,
        contents: List[Any],
        aspect_ratio: Optional[str] = None,
    ) -> Tuple[bytes, str]:
        image_cfg = (
            types.ImageConfig(aspect_ratio=aspect_ratio)
            if aspect_ratio and hasattr(types, "ImageConfig")
            else None
        )
        config = types.GenerateContentConfig(
            response_modalities=["IMAGE", "TEXT"],
            image_config=image_cfg,
        )

        def _invoke() -> Any:
            return client.models.generate_content(
                model=model,
                contents=contents,
                config=config,
            )

        try:
            response = await asyncio.to_thread(_invoke)
            return _extract_image_bytes_from_response(response)
        except ImageGenerationError:
            raise
        except genai_errors.APIError as exc:
            status_code = getattr(exc, "code", None)
            safe_msg = redact_secrets(str(exc))
            if status_code in (401, 403, 404) or "not found" in safe_msg.lower() or "permission" in safe_msg.lower():
                raise ImageProviderUnavailableError(
                    "GEMINI_IMAGE_ACCESS_DENIED",
                    f"Gemini image model '{model}' rejected access ({status_code}): {safe_msg}",
                ) from exc
            if _is_safety_block_text(safe_msg):
                raise ImageGenerationError(
                    "CONTENT_BLOCKED",
                    f"Prompt blocked by Gemini safety policy: {safe_msg}",
                    status_code=400,
                ) from exc
            if status_code == 429:
                raise RuntimeError("Gemini image rate limit reached (HTTP 429).") from exc
            raise RuntimeError(f"Gemini image request failed ({status_code}): {safe_msg}") from exc
        except ImageProviderUnavailableError:
            raise
        except Exception as exc:
            safe_msg = redact_secrets(str(exc))
            if _is_safety_block_text(safe_msg):
                raise ImageGenerationError(
                    "CONTENT_BLOCKED",
                    f"Prompt blocked by Gemini safety policy: {safe_msg}",
                    status_code=400,
                ) from exc
            if "404" in safe_msg or "not found" in safe_msg.lower() or "permission" in safe_msg.lower():
                raise ImageProviderUnavailableError(
                    "GEMINI_IMAGE_ACCESS_DENIED",
                    f"Gemini image model '{model}' unavailable: {safe_msg}",
                ) from exc
            raise RuntimeError(f"Gemini image generation failed: {safe_msg}") from exc

    async def generate(
        self,
        prompt: str,
        style: str = "photoreal",
        aspect: str = "1:1",
        seed: Optional[int] = None,
        negative_prompt: Optional[str] = None,
        width: int = 1024,
        height: int = 1024,
    ) -> ImageResult:
        api_key, model = self._ensure_available_or_raise()
        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        aspect_ratio = _map_aspect_ratio(aspect)

        final_prompt = prompt.strip()
        if negative_prompt:
            final_prompt = f"{final_prompt}\nAvoid: {negative_prompt.strip()}"

        client = self._build_client(api_key)
        image_bytes, mime_type = await self._call_image_generate_content(
            client=client,
            model=model,
            contents=[final_prompt],
            aspect_ratio=aspect_ratio,
        )

        return ImageResult(
            image_bytes=image_bytes,
            mime_type=mime_type,
            seed=active_seed,
            provider="gemini",
            model=model,
            final_prompt=prompt.strip(),
            negative_prompt=negative_prompt or "",
            is_mock=False,
        )

    async def edit(
        self,
        image_bytes: bytes,
        instruction: str,
        mask_bytes: Optional[bytes] = None,
        seed: Optional[int] = None,
    ) -> ImageResult:
        """
        Executes image editing using the SAME GEMINI_IMAGE_MODEL via `generateContent`
        by passing the source image(s) alongside the natural-language edit instruction.
        """
        api_key, model = self._ensure_available_or_raise()
        active_seed = seed if seed is not None else random.randint(100000, 9999999)

        src_mime = _detect_image_mime(image_bytes)
        parts: List[Any] = [
            f"Edit the provided image strictly following this instruction while keeping unmodified areas intact: {instruction.strip()}",
            types.Part.from_bytes(data=image_bytes, mime_type=src_mime),
        ]
        if mask_bytes:
            parts.append("Mask highlighting regions to edit:")
            parts.append(types.Part.from_bytes(data=mask_bytes, mime_type=_detect_image_mime(mask_bytes)))

        client = self._build_client(api_key)
        edited_bytes, mime_type = await self._call_image_generate_content(
            client=client,
            model=model,
            contents=parts,
            aspect_ratio=None,
        )

        return ImageResult(
            image_bytes=edited_bytes,
            mime_type=mime_type,
            seed=active_seed,
            provider="gemini",
            model=model,
            final_prompt=instruction.strip(),
            is_mock=False,
        )

    async def describe(self, image_bytes: bytes) -> Dict[str, Any]:
        """Analyzes an image and returns structured prompt, tags, subjects, and colors."""
        api_key = self._effective_api_key()
        if not api_key:
            raise ImageProviderUnavailableError("GEMINI_KEY_MISSING", "Gemini API Key is not configured.")

        settings = get_settings()
        discovery = get_gemini_discovery_state()
        vision_model = (
            discovery.active_chat_model
            or settings.TITLE_MODEL
            or settings.CHAT_MODEL
        )

        prompt_text = (
            "Analyze this image and describe it for an AI image generator. "
            "Return valid JSON only with keys: 'prompt' (detailed 2-sentence description), "
            "'tags' (list of 5 visual tags), 'subjects' (list of main entities), 'colors' (list of 3 dominant colors)."
        )
        client = self._build_client(api_key)
        img_part = types.Part.from_bytes(data=image_bytes, mime_type=_detect_image_mime(image_bytes))

        def _invoke() -> str:
            resp = client.models.generate_content(
                model=vision_model,
                contents=[prompt_text, img_part],
                config=types.GenerateContentConfig(
                    temperature=0.2,
                    response_mime_type="application/json",
                ),
            )
            return (getattr(resp, "text", None) or "").strip()

        raw_text = await asyncio.to_thread(_invoke)
        if raw_text.startswith("```"):
            raw_text = raw_text.split("\n", 1)[1].rsplit("\n", 1)[0]
        return json.loads(raw_text)
