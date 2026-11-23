import logging
import random
import urllib.parse
from typing import Optional, Dict, Any
import httpx

from backend.providers.image.base import BaseImageProvider, ImageResult

logger = logging.getLogger("hitech.image.pollinations")


class PollinationsImageProvider(BaseImageProvider):
    """
    Zero-key public image provider using Pollinations.ai.
    Generates images using FLUX and Turbo models.
    Supports text-to-image generation only (does NOT support image editing).
    """

    name: str = "pollinations"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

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
        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        encoded_prompt = urllib.parse.quote(prompt)

        headers = {
            "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36",
            "Accept": "image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8",
            "Referer": "https://pollinations.ai/",
        }

        # Try FLUX first, then Turbo
        models = ["flux", "turbo"]
        last_error = None

        async with httpx.AsyncClient(timeout=30.0, follow_redirects=True) as client:
            for model in models:
                url = (
                    f"https://image.pollinations.ai/prompt/{encoded_prompt}"
                    f"?model={model}&width={width}&height={height}&seed={active_seed}&nologo=true"
                )
                if negative_prompt:
                    url += f"&negative={urllib.parse.quote(negative_prompt)}"

                try:
                    logger.info(f"Attempting Pollinations generation with model={model}...")
                    resp = await client.get(url, headers=headers)
                    if resp.status_code == 200 and len(resp.content) > 1500:
                        content_type = resp.headers.get("content-type", "image/jpeg").split(";")[0]
                        return ImageResult(
                            image_bytes=resp.content,
                            mime_type=content_type,
                            seed=active_seed,
                            provider="pollinations",
                            model=f"pollinations-{model}",
                            final_prompt=prompt,
                            negative_prompt=negative_prompt or "",
                            is_mock=False,
                        )
                    else:
                        last_error = f"Pollinations HTTP {resp.status_code} ({len(resp.content)} bytes)"
                        logger.warning(f"Pollinations {model} failed: {last_error}")
                except Exception as e:
                    last_error = str(e)
                    logger.warning(f"Pollinations {model} request error: {e}")

        raise RuntimeError(f"Pollinations image generation failed: {last_error}")
