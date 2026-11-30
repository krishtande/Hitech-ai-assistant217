import base64
import logging
import random
from typing import Optional
import httpx

from backend.config import get_settings
from backend.providers.image.base import BaseImageProvider, ImageResult

logger = logging.getLogger("hitech.image.cloudflare")


class CloudflareImageProvider(BaseImageProvider):
    """
    Cloudflare Workers AI image generation provider using FLUX-1-schnell.
    Free tier allocation: 10,000 neurons/day.
    Supports text-to-image generation only (does NOT support image editing).
    """

    name: str = "cloudflare"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

    def __init__(self, account_id: Optional[str] = None, api_token: Optional[str] = None):
        settings = get_settings()
        self.account_id = account_id or settings.get_sanitized_cloudflare_account_id()
        self.api_token = api_token or settings.get_sanitized_cloudflare_token()

    def is_configured(self) -> bool:
        return bool(self.account_id and self.api_token)

    async def generate(
        self,
        prompt: str,
        style: str = "photorealistic",
        aspect: str = "1:1",
        seed: Optional[int] = None,
        negative_prompt: Optional[str] = None,
        width: int = 1024,
        height: int = 1024,
    ) -> ImageResult:
        if not self.is_configured():
            raise ValueError(
                "Cloudflare Workers AI is not configured. "
                "Please set CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN in backend/.env."
            )

        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        url = f"https://api.cloudflare.com/client/v4/accounts/{self.account_id}/ai/run/@cf/black-forest-labs/flux-1-schnell"

        headers = {
            "Authorization": f"Bearer {self.api_token}",
            "Content-Type": "application/json",
        }

        body = {
            "prompt": prompt,
            "steps": 6,
            "seed": active_seed,
        }

        async with httpx.AsyncClient(timeout=35.0) as client:
            resp = await client.post(url, headers=headers, json=body)
            if resp.status_code == 200:
                # Cloudflare can return binary image directly or JSON with image base64
                content_type = resp.headers.get("content-type", "")
                if "image" in content_type:
                    return ImageResult(
                        image_bytes=resp.content,
                        mime_type=content_type.split(";")[0],
                        seed=active_seed,
                        provider="cloudflare",
                        model="flux-1-schnell",
                        final_prompt=prompt,
                        is_mock=False,
                    )
                else:
                    data = resp.json()
                    image_b64 = data.get("result", {}).get("image")
                    if image_b64:
                        raw_bytes = base64.b64decode(image_b64)
                        return ImageResult(
                            image_bytes=raw_bytes,
                            mime_type="image/jpeg",
                            seed=active_seed,
                            provider="cloudflare",
                            model="flux-1-schnell",
                            final_prompt=prompt,
                            is_mock=False,
                        )
                    raise RuntimeError(f"Unexpected Cloudflare response format: {data}")

            elif resp.status_code == 429:
                raise RuntimeError("Cloudflare daily neuron quota (10,000 neurons) reached or rate limited (HTTP 429).")
            else:
                raise RuntimeError(f"Cloudflare Workers AI failed with HTTP {resp.status_code}: {resp.text}")
