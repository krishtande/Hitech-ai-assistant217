import asyncio
import base64
import io
import logging
import random
import time
from typing import Dict, List, Optional, Tuple
import httpx
from PIL import Image

from backend.providers.image.base import BaseImageProvider, ImageResult

logger = logging.getLogger("hitech.image.aihorde")

_CURATED_PHOTO_MODELS = [
    "AbsoluteReality",
    "ICBINP - I Can't Believe It's Not Photography",
    "Edge Of Realism",
    "majicMIX realistic",
    "Deliberate",
    "Analog Madness",
    "Lyriel",
    "epiCRealism",
    "Juggernaut XL",
    "AlbedoBase XL (SDXL)",
]
_CURATED_ART_MODELS = [
    "Deliberate",
    "Lyriel",
    "DreamShaper",
    "AbsoluteReality",
    "Juggernaut XL",
    "AlbedoBase XL (SDXL)",
    "ICBINP - I Can't Believe It's Not Photography",
    "Art Of Mtg",
]
_CURATED_ANIME_MODELS = [
    "Nova Anime XL",
    "Anything v5",
    "Healy's Anime Blend",
    "iCoMix",
    "Deliberate",
    "AbsoluteReality",
]


class AiHordeImageProvider(BaseImageProvider):
    """
    Zero-key open-source image generation provider backed by AI Horde (Stable Horde).
    Requires no API key ('0000000000' anonymous access) and serves as a resilient
    live AI fallback whenever Pollinations encounters rate limits or 503 outages.
    """

    name: str = "aihorde"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

    BASE_URL = "https://aihorde.net/api/v2"
    _model_eta_cache: Tuple[float, Dict[str, Tuple[int, int]]] = (0.0, {})

    async def _pick_fastest_models(self, client: httpx.AsyncClient, style: str) -> List[str]:
        """Orders our clean model whitelist by lowest live AI Horde ETA so requests finish fast."""
        norm_style = style.lower().replace(" ", "").replace("_", "").replace("-", "")
        if norm_style == "anime":
            whitelist = list(_CURATED_ANIME_MODELS)
        elif norm_style in ("digitalart", "cyberpunk", "oilpainting"):
            whitelist = list(_CURATED_ART_MODELS)
        else:
            whitelist = list(_CURATED_PHOTO_MODELS)

        now = time.monotonic()
        cached_ts, eta_map = self._model_eta_cache
        if now - cached_ts > 60.0 or not eta_map:
            try:
                resp = await client.get(f"{self.BASE_URL}/status/models?type=image", timeout=5.0)
                if resp.status_code == 200:
                    fresh: Dict[str, Tuple[int, int]] = {}
                    for m in resp.json():
                        name = m.get("name")
                        workers = int(m.get("count") or 0)
                        eta = int(m.get("eta") if m.get("eta") is not None else 999)
                        if name and workers > 0:
                            fresh[name] = (eta, workers)
                    eta_map = fresh
                    AiHordeImageProvider._model_eta_cache = (now, eta_map)
            except Exception as e:
                logger.debug(f"AI Horde model status lookup skipped: {e}")

        if not eta_map:
            return whitelist[:5]

        # Keep whitelist models that currently have active workers, sorted by lowest ETA then highest worker count
        available = [m for m in whitelist if m in eta_map]
        if available:
            available.sort(key=lambda m: (eta_map[m][0], -eta_map[m][1]))
            return available[:5]
        return whitelist[:5]

    def _safe_dimensions(self, aspect: str) -> tuple[int, int]:
        """Returns anonymous-friendly multiples of 64 that fulfill fast with zero kudos errors."""
        aspect_dims = {
            "1:1": (512, 512),
            "4:5": (512, 640),
            "9:16": (384, 640),
            "16:9": (640, 384),
            "4:3": (640, 512),
            "3:4": (512, 640),
        }
        return aspect_dims.get(aspect, (512, 512))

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
        horde_w, horde_h = self._safe_dimensions(aspect)

        neg_text = (negative_prompt or "").strip()
        if not neg_text:
            neg_text = (
                "blurry, distorted, deformed, bad anatomy, extra arms, extra legs, extra hands, "
                "extra fingers, fused fingers, mutated, watermark, text, logo, low quality"
            )
        full_prompt = f"{prompt.strip()} ### {neg_text}"

        headers = {
            "apikey": "0000000000",
            "Client-Agent": "HiTech:1.0:hitech-studio",
            "Content-Type": "application/json",
        }

        async with httpx.AsyncClient(timeout=20.0, follow_redirects=True) as client:
            curated_models = await self._pick_fastest_models(client, style)
            payload = {
                "prompt": full_prompt,
                "params": {
                    "width": horde_w,
                    "height": horde_h,
                    "steps": 22,
                    "n": 1,
                    "cfg_scale": 7.5,
                    "sampler_name": "k_dpmpp_2m",
                    "karras": True,
                    "seed": str(active_seed),
                },
                "models": curated_models,
                "nsfw": False,
                "censor_nsfw": True,
                "trusted_workers": False,
                "slow_workers": True,
                "r2": True,
            }

            submit_resp = await client.post(
                f"{self.BASE_URL}/generate/async",
                headers=headers,
                json=payload,
            )
            if submit_resp.status_code != 202:
                raise RuntimeError(
                    f"AI Horde submit failed HTTP {submit_resp.status_code}: {submit_resp.text[:200]}"
                )

            req_id = submit_resp.json().get("id")
            if not req_id:
                raise RuntimeError("AI Horde did not return a generation request ID")

            logger.info(f"AI Horde job submitted: {req_id} ({horde_w}x{horde_h}, models={curated_models})")

            # Strict 28s wall-clock poll + fail-fast if anonymous queue is jammed (>45s wait)
            start_poll = time.monotonic()
            is_done = False
            while time.monotonic() - start_poll < 28.0:
                await asyncio.sleep(1.5)
                chk_resp = await client.get(
                    f"{self.BASE_URL}/generate/check/{req_id}",
                    headers=headers,
                )
                if chk_resp.status_code != 200:
                    continue
                chk = chk_resp.json()
                if chk.get("faulted"):
                    raise RuntimeError("AI Horde job faulted on worker node")
                if chk.get("done"):
                    is_done = True
                    break
                if not chk.get("is_possible", True):
                    raise RuntimeError("AI Horde reported no eligible workers currently available")

                elapsed = time.monotonic() - start_poll
                wait_est = chk.get("wait_time") or 0
                processing = chk.get("processing") or 0
                if elapsed > 4.0 and processing == 0 and wait_est > 45:
                    raise RuntimeError(
                        f"AI Horde queue busy (est wait {wait_est}s); failing fast to fallback provider"
                    )

            if not is_done:
                raise RuntimeError("AI Horde generation timed out waiting for worker")

            status_resp = await client.get(
                f"{self.BASE_URL}/generate/status/{req_id}",
                headers=headers,
            )
            if status_resp.status_code != 200:
                raise RuntimeError(f"AI Horde status failed HTTP {status_resp.status_code}")

            generations = status_resp.json().get("generations") or []
            if not generations:
                raise RuntimeError("AI Horde completed with zero generated images")

            gen = generations[0]
            img_data = gen.get("img", "")
            model_name = gen.get("model") or "stable_diffusion"

            if img_data.startswith("http"):
                dl_resp = await client.get(img_data, timeout=20.0)
                if dl_resp.status_code != 200:
                    raise RuntimeError(f"AI Horde R2 download failed HTTP {dl_resp.status_code}")
                raw_bytes = dl_resp.content
            else:
                raw_bytes = base64.b64decode(img_data)

            # Convert WebP / PNG cleanly to high-quality JPEG bytes
            try:
                pil_img = Image.open(io.BytesIO(raw_bytes)).convert("RGB")
                out_buf = io.BytesIO()
                pil_img.save(out_buf, format="JPEG", quality=92)
                final_bytes = out_buf.getvalue()
                mime = "image/jpeg"
            except Exception:
                final_bytes = raw_bytes
                mime = "image/webp"

            return ImageResult(
                image_bytes=final_bytes,
                mime_type=mime,
                seed=active_seed,
                provider="aihorde",
                model=model_name,
                final_prompt=prompt,
                negative_prompt=negative_prompt or "",
                is_mock=False,
            )

