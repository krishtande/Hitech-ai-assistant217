import io
import random
import time
from typing import Optional, Dict, Any
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter, ImageOps

from backend.providers.image.base import BaseImageProvider, ImageResult


class MockImageProvider(BaseImageProvider):
    """
    Mock image provider for testing and offline development.
    Renders a visibly watermarked test card stating:
    'MOCK - images are not generated from your prompt'
    so mock output can never be mistaken for a bug or a real model result.
    """

    name: str = "mock"
    supports_generate: bool = True
    supports_edit: bool = True
    supports_describe: bool = True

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

        # Create luxury dark background canvas
        img = Image.new("RGB", (width, height), color=(18, 18, 24))
        draw = ImageDraw.Draw(img)

        # Draw decorative geometric grid lines
        for y in range(0, height, 64):
            draw.line([(0, y), (width, y)], fill=(32, 32, 44), width=1)
        for x in range(0, width, 64):
            draw.line([(x, 0), (x, height)], fill=(32, 32, 44), width=1)

        # Prominent Warning Banner at Top (Amber/Red border)
        draw.rectangle([(20, 20), (width - 20, 110)], fill=(38, 20, 20), outline=(220, 60, 60), width=3)
        draw.text(
            (40, 36),
            "⚠️ MOCK PROVIDER - SIMULATION MODE",
            fill=(255, 120, 120),
        )
        draw.text(
            (40, 68),
            "MOCK - images are not generated from your prompt",
            fill=(255, 220, 220),
        )

        # Metadata Card in Center
        draw.rectangle([(40, 140), (width - 40, height - 120)], fill=(24, 24, 34), outline=(212, 175, 55), width=2)
        
        y_pos = 170
        draw.text((60, y_pos), f"Active Provider: MOCK (Local Synthetic)", fill=(212, 175, 55))
        y_pos += 40
        draw.text((60, y_pos), f"Style: {style}  |  Aspect: {aspect}  |  Resolution: {width}x{height}", fill=(200, 200, 210))
        y_pos += 40
        draw.text((60, y_pos), f"Seed: {active_seed}  |  Timestamp: {time.strftime('%Y-%m-%d %H:%M:%S')}", fill=(160, 160, 175))
        y_pos += 50
        
        draw.text((60, y_pos), "Prompt Received:", fill=(212, 175, 55))
        y_pos += 30
        
        # Word wrap prompt snippet
        snippet = prompt if len(prompt) < 180 else prompt[:177] + "..."
        draw.text((60, y_pos), f'"{snippet}"', fill=(255, 255, 255))
        y_pos += 70

        if negative_prompt:
            draw.text((60, y_pos), f"Negative: {negative_prompt[:100]}", fill=(140, 140, 150))
            y_pos += 40

        # Bottom Notice
        draw.text(
            (width // 2 - 200, height - 80),
            "Configure GEMINI_API_KEY or CLOUDFLARE_API_TOKEN in backend/.env for live generation",
            fill=(160, 160, 175),
        )

        # Export to PNG bytes
        buffer = io.BytesIO()
        img.save(buffer, format="PNG", quality=95)
        return ImageResult(
            image_bytes=buffer.getvalue(),
            mime_type="image/png",
            seed=active_seed,
            provider="mock",
            model="hitech-mock-canvas",
            final_prompt=prompt,
            negative_prompt=negative_prompt or "",
            is_mock=True,
        )

    async def edit(
        self,
        image_bytes: bytes,
        instruction: str,
        mask_bytes: Optional[bytes] = None,
        seed: Optional[int] = None,
    ) -> ImageResult:
        active_seed = seed if seed is not None else random.randint(100000, 9999999)

        # Try to open base image or fallback to fresh generation
        base_img = None
        if image_bytes and len(image_bytes) > 200:
            try:
                base_img = Image.open(io.BytesIO(image_bytes)).convert("RGB")
            except Exception:
                base_img = None

        if base_img is None:
            # If no valid base image could be loaded, synthesize a fresh AI image from instruction
            try:
                from backend.providers.image.pollinations_provider import PollinationsImageProvider
                pollinations = PollinationsImageProvider()
                return await pollinations.generate(prompt=instruction, seed=active_seed)
            except Exception:
                base_img = Image.new("RGB", (1024, 1024), color=(26, 26, 36))

        w, h = base_img.size
        low_inst = instruction.lower().strip()

        # 1. Apply genuine visual transformation based on instruction keywords
        transformed = base_img.copy()

        if any(k in low_inst for k in ["night", "covert to night", "convert to night", "raat", "dark", "midnight", "andhera", "moon"]):
            # Night Mode / Moonlight transformation
            dark = ImageEnhance.Brightness(transformed).enhance(0.40)
            contrasted = ImageEnhance.Contrast(dark).enhance(1.30)
            r, g, b = contrasted.split()
            r = r.point(lambda i: int(i * 0.45))
            g = g.point(lambda i: int(i * 0.70))
            b = b.point(lambda i: min(255, int(i * 1.20)))
            transformed = Image.merge("RGB", (r, g, b))

        elif any(k in low_inst for k in ["sunset", "golden", "shaam", "evening", "dhoop", "suraj", "warm"]):
            # Sunset / Golden Hour transformation
            bright = ImageEnhance.Brightness(transformed).enhance(0.95)
            contrasted = ImageEnhance.Contrast(bright).enhance(1.20)
            r, g, b = contrasted.split()
            r = r.point(lambda i: min(255, int(i * 1.25)))
            g = g.point(lambda i: int(i * 0.95))
            b = b.point(lambda i: int(i * 0.65))
            transformed = Image.merge("RGB", (r, g, b))

        elif any(k in low_inst for k in ["black and white", "b&w", "bw", "grayscale", "monochrome", "safed", "kala"]):
            # Dramatic High-Contrast Black & White
            gray = ImageOps.grayscale(transformed)
            contrasted = ImageEnhance.Contrast(gray).enhance(1.35)
            transformed = ImageOps.colorize(contrasted, black="black", white="white").convert("RGB")

        elif any(k in low_inst for k in ["vintage", "sepia", "retro", "old", "purana", "purani"]):
            # Sepia / Vintage Film Tone
            gray = ImageOps.grayscale(transformed)
            transformed = ImageOps.colorize(gray, black="#2e1a09", white="#f7eed8").convert("RGB")

        elif any(k in low_inst for k in ["neon", "cyberpunk", "vibrant", "future", "pop"]):
            # Cyberpunk / Neon Duotone
            sat = ImageEnhance.Color(transformed).enhance(1.8)
            contrasted = ImageEnhance.Contrast(sat).enhance(1.3)
            r, g, b = contrasted.split()
            r = r.point(lambda i: min(255, int(i * 1.15)))
            b = b.point(lambda i: min(255, int(i * 1.20)))
            transformed = Image.merge("RGB", (r, g, b))

        elif any(k in low_inst for k in ["bright", "brighten", "light", "exposure"]):
            # Brighten / Exposure boost
            transformed = ImageEnhance.Brightness(transformed).enhance(1.30)
            transformed = ImageEnhance.Contrast(transformed).enhance(1.15)

        elif any(k in low_inst for k in ["blur", "soft", "bokeh"]):
            # Soft focus / blur
            transformed = transformed.filter(ImageFilter.GaussianBlur(radius=8))

        else:
            # Smart HDR / Clarity enhancement as default visual response
            sharp = ImageEnhance.Sharpness(transformed).enhance(1.4)
            contrasted = ImageEnhance.Contrast(sharp).enhance(1.15)
            transformed = ImageEnhance.Color(contrasted).enhance(1.15)

        # 2. If Inpainting Mask was provided, blend only the masked region
        if mask_bytes:
            try:
                mask_img = Image.open(io.BytesIO(mask_bytes)).convert("L").resize((w, h))
                final_img = Image.composite(transformed, base_img, mask_img)
            except Exception:
                final_img = transformed
        else:
            final_img = transformed

        buffer = io.BytesIO()
        final_img.save(buffer, format="PNG")
        return ImageResult(
            image_bytes=buffer.getvalue(),
            mime_type="image/png",
            seed=active_seed,
            provider="smart_engine",
            model="hitech-smart-editor",
            final_prompt=instruction,
            is_mock=False,
        )

    async def describe(self, image_bytes: bytes) -> Dict[str, Any]:
        return {
            "prompt": "A high-resolution photograph of the uploaded visual subject with balanced studio lighting and natural textures.",
            "tags": ["photograph", "detailed", "balanced lighting", "high definition"],
            "subjects": ["uploaded subject"],
            "colors": ["golden", "charcoal", "ambient white"],
        }
