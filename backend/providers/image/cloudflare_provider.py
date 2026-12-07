import base64
import datetime
import logging
import random
from typing import Dict, Optional
import httpx

from backend.config import get_settings
from backend.providers.image.base import (
    BaseImageProvider,
    ImageProviderUnavailableError,
    ImageResult,
)

logger = logging.getLogger("hitech.image.cloudflare")

CLOUDFLARE_FLUX_MODEL = "@cf/black-forest-labs/flux-1-schnell"
DEFAULT_CLOUDFLARE_STEPS = 6
MAX_CLOUDFLARE_STEPS = 8
BASE_NEURONS_PER_1024_6_STEPS = 110

_NEURON_USAGE: Dict[str, object] = {
    "date": "",
    "neurons": 0,
}


def reset_cloudflare_neuron_usage() -> None:
    """Reset daily tracked Cloudflare neuron counter (for tests)."""
    _NEURON_USAGE["date"] = ""
    _NEURON_USAGE["neurons"] = 0


def get_cloudflare_neuron_usage() -> int:
    """Return estimated Cloudflare neurons consumed today."""
    today = datetime.date.today().isoformat()
    if _NEURON_USAGE.get("date") != today:
        _NEURON_USAGE["date"] = today
        _NEURON_USAGE["neurons"] = 0
    return int(_NEURON_USAGE["neurons"])  # type: ignore[arg-type]


def estimate_cloudflare_neurons(width: int = 1024, height: int = 1024, steps: int = DEFAULT_CLOUDFLARE_STEPS) -> int:
    """Estimate neuron expenditure for a FLUX-1-schnell inference call."""
    clamped_steps = max(1, min(int(steps), MAX_CLOUDFLARE_STEPS))
    area_ratio = (max(256, width) * max(256, height)) / float(1024 * 1024)
    return max(20, int(round(BASE_NEURONS_PER_1024_6_STEPS * (clamped_steps / 6.0) * area_ratio)))


def _clamp_flux_dim(dim: int) -> int:
    bounded = max(256, min(int(dim), 1024))
    return max(256, (bounded // 64) * 64)


class CloudflareImageProvider(BaseImageProvider):
    """
    Cloudflare Workers AI image generation provider using @cf/black-forest-labs/flux-1-schnell.
    Uses 1024x1024 (max 1024 per side), 6 steps (max 8), and tracks estimated daily neurons
    to stop cleanly before the 10,000 neurons/day free tier ceiling.
    """

    name: str = "cloudflare"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

    def __init__(self, account_id: Optional[str] = None, api_token: Optional[str] = None):
        self._explicit_account_id = account_id
        self._explicit_token = api_token

    def _credentials(self) -> tuple[Optional[str], Optional[str]]:
        settings = get_settings()
        acc = self._explicit_account_id or settings.get_sanitized_cloudflare_account_id()
        tok = self._explicit_token or settings.get_sanitized_cloudflare_token()
        return acc, tok

    def is_configured(self) -> bool:
        acc, tok = self._credentials()
        return bool(acc and tok)

    async def generate(
        self,
        prompt: str,
        style: str = "photoreal",
        aspect: str = "1:1",
        seed: Optional[int] = None,
        negative_prompt: Optional[str] = None,
        width: int = 1024,
        height: int = 1024,
        steps: int = DEFAULT_CLOUDFLARE_STEPS,
    ) -> ImageResult:
        acc, tok = self._credentials()
        if not acc or not tok:
            raise ImageProviderUnavailableError(
                "CLOUDFLARE_UNCONFIGURED",
                "Cloudflare Workers AI credentials are not configured.",
            )

        clamped_steps = max(1, min(int(steps), MAX_CLOUDFLARE_STEPS))
        req_w = _clamp_flux_dim(width)
        req_h = _clamp_flux_dim(height)

        settings = get_settings()
        daily_limit = int(getattr(settings, "CLOUDFLARE_NEURON_DAILY_LIMIT", 10000))
        est_cost = estimate_cloudflare_neurons(req_w, req_h, clamped_steps)
        used_today = get_cloudflare_neuron_usage()

        # Stop cleanly BEFORE reaching 10,000 daily neuron cap
        if used_today + est_cost >= daily_limit:
            raise ImageProviderUnavailableError(
                "CLOUDFLARE_NEURON_LIMIT",
                f"Cloudflare daily neuron budget approaching {daily_limit} limit ({used_today}+{est_cost}). Failing over.",
            )

        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        url = f"https://api.cloudflare.com/client/v4/accounts/{acc}/ai/run/{CLOUDFLARE_FLUX_MODEL}"

        headers = {
            "Authorization": f"Bearer {tok}",
            "Content-Type": "application/json",
        }
        body = {
            "prompt": prompt,
            "width": req_w,
            "height": req_h,
            "steps": clamped_steps,
            "seed": active_seed,
        }

        async with httpx.AsyncClient(timeout=40.0) as client:
            resp = await client.post(url, headers=headers, json=body)
            if resp.status_code == 200:
                _NEURON_USAGE["neurons"] = used_today + est_cost
                content_type = resp.headers.get("content-type", "")
                if "image" in content_type and len(resp.content) > 0:
                    return ImageResult(
                        image_bytes=resp.content,
                        mime_type=content_type.split(";")[0],
                        seed=active_seed,
                        provider="cloudflare",
                        model=CLOUDFLARE_FLUX_MODEL,
                        final_prompt=prompt,
                        negative_prompt=negative_prompt or "",
                        is_mock=False,
                    )
                data = resp.json()
                image_b64 = (data.get("result") or {}).get("image")
                if image_b64:
                    raw_bytes = base64.b64decode(image_b64)
                    return ImageResult(
                        image_bytes=raw_bytes,
                        mime_type="image/jpeg",
                        seed=active_seed,
                        provider="cloudflare",
                        model=CLOUDFLARE_FLUX_MODEL,
                        final_prompt=prompt,
                        negative_prompt=negative_prompt or "",
                        is_mock=False,
                    )
                raise RuntimeError("Unexpected Cloudflare Workers AI image payload structure.")

            if resp.status_code == 429:
                raise RuntimeError("Cloudflare Workers AI daily neuron/rate limit reached (HTTP 429).")
            raise RuntimeError(f"Cloudflare Workers AI failed HTTP {resp.status_code}: {resp.text[:250]}")
