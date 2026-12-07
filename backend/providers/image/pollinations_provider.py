import logging
import random
import urllib.parse
from typing import Optional
import httpx

from backend.providers.image.base import (
    BaseImageProvider,
    ImageProviderUnavailableError,
    ImageResult,
)

logger = logging.getLogger("hitech.image.pollinations")


class PollinationsImageProvider(BaseImageProvider):
    """
    Zero-key public image provider using Pollinations.ai FLUX gateway.
    Supports text-to-image generation only (single clean request; router enforces 40s timeout & 1 retry).
    """

    name: str = "pollinations"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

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
        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        encoded_prompt = urllib.parse.quote(prompt)

        headers = {
            "User-Agent": (
                "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
                "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36"
            ),
            "Accept": "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
            "Referer": "https://pollinations.ai/",
        }

        url = (
            f"https://image.pollinations.ai/prompt/{encoded_prompt}"
            f"?model=flux&width={width}&height={height}&seed={active_seed}&nologo=true"
        )
        if negative_prompt:
            url += f"&negative={urllib.parse.quote(negative_prompt)}"

        async with httpx.AsyncClient(timeout=38.0, follow_redirects=True) as client:
            resp = await client.get(url, headers=headers)
            content_type = resp.headers.get("content-type", "").split(";")[0].lower()
            if resp.status_code == 200 and content_type.startswith("image/") and len(resp.content) > 1500:
                return ImageResult(
                    image_bytes=resp.content,
                    mime_type=content_type or "image/jpeg",
                    seed=active_seed,
                    provider="pollinations",
                    model="pollinations-flux",
                    final_prompt=prompt,
                    negative_prompt=negative_prompt or "",
                    is_mock=False,
                )

            if resp.status_code == 402:
                raise ImageProviderUnavailableError(
                    "POLLINATIONS_COOLDOWN",
                    "Pollinations tier cooldown (HTTP 402); falling back cleanly.",
                )

            raise RuntimeError(
                f"Pollinations failed HTTP {resp.status_code} (ct={content_type}, bytes={len(resp.content)})"
            )
