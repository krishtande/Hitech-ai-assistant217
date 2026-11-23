import logging
import random
from typing import Optional
import httpx

from backend.config import get_settings
from backend.providers.image.base import BaseImageProvider, ImageResult

logger = logging.getLogger("hitech.image.huggingface")


class HuggingFaceImageProvider(BaseImageProvider):
    """
    Hugging Face Inference API image generation provider.
    Uses FLUX.1-schnell.
    Supports text-to-image generation only (does NOT support image editing).
    """

    name: str = "huggingface"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

    def __init__(self, api_key: Optional[str] = None):
        settings = get_settings()
        self.api_key = api_key or settings.get_sanitized_huggingface_key()
        self.model = "black-forest-labs/FLUX.1-schnell"

    def is_configured(self) -> bool:
        return bool(self.api_key)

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
                "Hugging Face is not configured. Please set HUGGINGFACE_API_KEY in backend/.env."
            )

        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        url = f"https://api-inference.huggingface.co/models/{self.model}"

        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }

        body = {
            "inputs": prompt,
            "parameters": {
                "seed": active_seed,
                "width": width,
                "height": height,
            },
        }

        async with httpx.AsyncClient(timeout=40.0) as client:
            resp = await client.post(url, headers=headers, json=body)
            if resp.status_code == 200:
                content_type = resp.headers.get("content-type", "image/jpeg").split(";")[0]
                return ImageResult(
                    image_bytes=resp.content,
                    mime_type=content_type,
                    seed=active_seed,
                    provider="huggingface",
                    model=self.model,
                    final_prompt=prompt,
                    is_mock=False,
                )
            elif resp.status_code == 429:
                raise RuntimeError("Hugging Face API rate limit reached (HTTP 429).")
            elif resp.status_code == 503:
                raise RuntimeError(f"Hugging Face model is currently loading: {resp.text}")
            else:
                raise RuntimeError(f"Hugging Face generation failed HTTP {resp.status_code}: {resp.text}")
