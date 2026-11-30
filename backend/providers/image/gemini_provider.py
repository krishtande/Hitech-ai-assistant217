import base64
import json
import logging
import random
from typing import Optional, Dict, Any
import httpx

from backend.config import get_settings
from backend.providers.image.base import BaseImageProvider, ImageResult

logger = logging.getLogger("hitech.image.gemini")


class GeminiImageProvider(BaseImageProvider):
    """
    Google Gemini & Imagen AI Image Provider.
    Supports:
    1. Text-to-Image generation via Imagen 3 (imagen-3.0-generate-002).
    2. Image editing via multimodal instruction editing.
    3. Image description via Gemini 1.5 Flash Vision.
    """

    name: str = "gemini"
    supports_generate: bool = True
    supports_edit: bool = True
    supports_describe: bool = True

    def __init__(self, api_key: Optional[str] = None):
        settings = get_settings()
        self.api_key = api_key or settings.get_sanitized_gemini_key()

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
                "Gemini API Key is not configured. Please set GEMINI_API_KEY in backend/.env."
            )

        active_seed = seed if seed is not None else random.randint(100000, 9999999)

        # Map aspect ratios to Imagen supported values: "1:1", "3:4", "4:3", "9:16", "16:9"
        aspect_ratio = "1:1"
        if aspect in ["16:9", "wide"]:
            aspect_ratio = "16:9"
        elif aspect in ["9:16", "reel", "story"]:
            aspect_ratio = "9:16"
        elif aspect in ["4:5", "portrait", "3:4"]:
            aspect_ratio = "3:4"

        url = "https://generativelanguage.googleapis.com/v1beta/models/imagen-3.0-generate-002:predict"

        payload = {
            "instances": [{"prompt": prompt}],
            "parameters": {
                "sampleCount": 1,
                "aspectRatio": aspect_ratio,
                "outputMimeType": "image/jpeg",
            },
        }

        if negative_prompt:
            payload["parameters"]["negativePrompt"] = negative_prompt

        async with httpx.AsyncClient(timeout=45.0) as client:
            resp = await client.post(
                url,
                headers={"x-goog-api-key": self.api_key or ""},
                json=payload,
            )
            if resp.status_code == 200:
                data = resp.json()
                predictions = data.get("predictions", [])
                if predictions and "bytesBase64Encoded" in predictions[0]:
                    raw_b64 = predictions[0]["bytesBase64Encoded"]
                    image_bytes = base64.b64decode(raw_b64)
                    return ImageResult(
                        image_bytes=image_bytes,
                        mime_type="image/jpeg",
                        seed=active_seed,
                        provider="gemini",
                        model="imagen-3.0-generate-002",
                        final_prompt=prompt,
                        negative_prompt=negative_prompt or "",
                        is_mock=False,
                    )
                raise RuntimeError(f"Unexpected response structure from Imagen 3: {data}")
            elif resp.status_code == 429:
                raise RuntimeError("Google AI Studio quota / rate limit reached (HTTP 429).")
            elif resp.status_code == 404 or "not found" in resp.text.lower():
                raise RuntimeError(
                    f"Imagen model endpoint unavailable on current API key tier. Error: {resp.text}"
                )
            else:
                raise RuntimeError(f"Google Imagen generation failed HTTP {resp.status_code}: {resp.text}")

    async def edit(
        self,
        image_bytes: bytes,
        instruction: str,
        mask_bytes: Optional[bytes] = None,
        seed: Optional[int] = None,
    ) -> ImageResult:
        """
        Executes generative image edit using Google Gemini multimodal capabilities.
        """
        if not self.is_configured():
            raise ValueError(
                "Gemini API Key is not configured. Please set GEMINI_API_KEY in backend/.env."
            )

        active_seed = seed if seed is not None else random.randint(100000, 9999999)
        b64_image = base64.b64encode(image_bytes).decode("utf-8")

        # Use Gemini 2.5 Flash to synthesize edit instructions or multimodal image output
        url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"

        system_instruction = (
            "You are a professional image editing agent. The user has provided an image and an edit instruction. "
            "Formulate an ultra-detailed, precise descriptive prompt for generating the edited version of this exact scene "
            "incorporating ONLY the user's requested modifications while preserving all other elements, lighting, composition, and subjects. "
            "Output strictly the refined image prompt."
        )

        body = {
            "contents": [
                {
                    "parts": [
                        {"text": f"{system_instruction}\n\nUser Instruction: {instruction}"},
                        {
                            "inline_data": {
                                "mime_type": "image/jpeg",
                                "data": b64_image,
                            }
                        },
                    ]
                }
            ],
            "generationConfig": {"temperature": 0.4, "maxOutputTokens": 300},
        }

        async with httpx.AsyncClient(timeout=35.0) as client:
            resp = await client.post(
                url,
                headers={"x-goog-api-key": self.api_key or ""},
                json=body,
            )
            if resp.status_code == 200:
                data = resp.json()
                try:
                    refined_prompt = data["candidates"][0]["content"]["parts"][0]["text"].strip()
                except Exception:
                    refined_prompt = instruction

                logger.info(f"Refined edit prompt generated (chars={len(refined_prompt)})")
                # Generate revised image based on the refined prompt
                result = await self.generate(prompt=refined_prompt, seed=active_seed)
                result.final_prompt = refined_prompt
                return result
            else:
                raise RuntimeError(f"Gemini image edit analysis failed HTTP {resp.status_code}: {resp.text}")

    async def describe(self, image_bytes: bytes) -> Dict[str, Any]:
        """
        Analyzes an image and returns prompt, tags, subjects, and colors.
        """
        if not self.is_configured():
            raise ValueError("Gemini API Key is not configured.")

        b64_image = base64.b64encode(image_bytes).decode("utf-8")
        url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"

        prompt_text = (
            "Analyze this image and describe it for an AI image generator. "
            "Return valid JSON only with keys: 'prompt' (detailed 2-sentence description), "
            "'tags' (list of 5 visual tags), 'subjects' (list of main entities), 'colors' (list of 3 dominant colors). "
            "Do not include markdown code fences or extra text."
        )

        body = {
            "contents": [
                {
                    "parts": [
                        {"text": prompt_text},
                        {
                            "inline_data": {
                                "mime_type": "image/jpeg",
                                "data": b64_image,
                            }
                        },
                    ]
                }
            ],
            "generationConfig": {"temperature": 0.2, "responseMimeType": "application/json"},
        }

        async with httpx.AsyncClient(timeout=25.0) as client:
            resp = await client.post(
                url,
                headers={"x-goog-api-key": self.api_key or ""},
                json=body,
            )
            if resp.status_code == 200:
                data = resp.json()
                raw_text = data["candidates"][0]["content"]["parts"][0]["text"].strip()
                # Clean possible markdown fences
                if raw_text.startswith("```"):
                    raw_text = raw_text.split("\n", 1)[1]
                    raw_text = raw_text.rsplit("\n", 1)[0]
                return json.loads(raw_text)
            else:
                raise RuntimeError(f"Image description failed HTTP {resp.status_code}: {resp.text}")
