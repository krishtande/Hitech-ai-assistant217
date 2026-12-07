import asyncio
import json
import logging
import re
from typing import Any, Dict, Optional, Tuple

from google import genai
from google.genai import types
import httpx

from backend.config import get_settings
from backend.services.gemini_models import get_gemini_discovery_state
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.image.magic_prompt")

# Canonical 6 visual style presets with subject, setting, lighting, camera/lens, composition & quality modifiers.
STYLE_PRESETS: Dict[str, str] = {
    "photoreal": (
        "photorealistic studio/natural photography, detailed environmental setting, "
        "soft directional key light and natural rim lighting, 50mm f/1.8 lens, "
        "rule-of-thirds composition, ultra detailed, crisp 8k textures, sharp focus"
    ),
    "cinematic": (
        "cinematic movie still, atmospheric scene setting, dramatic chiaroscuro volumetric lighting, "
        "35mm anamorphic lens, shallow depth of field, widescreen film composition, "
        "rich color grading, high-budget film quality, ultra detailed"
    ),
    "anime": (
        "anime illustration style, scenic anime background setting, luminous cel-shaded rim lighting, "
        "wide expressive framing lens perspective, clean balanced character composition, "
        "vibrant saturated palette, crisp line art, studio anime quality"
    ),
    "3d_render": (
        "photoreal 3D octane render, sculpted clean studio setting, soft global illumination lighting, "
        "85mm architectural camera lens, balanced isometric/hero composition, "
        "physically based PBR materials, ray-traced reflections, 8k quality"
    ),
    "illustration": (
        "editorial digital illustration style, atmospheric illustrated background setting, "
        "warm ambient rim lighting, wide illustrative perspective, balanced golden-ratio composition, "
        "expressive brushwork and crisp linework, gallery quality, ultra detailed"
    ),
    "product_shot": (
        "commercial studio product shot, minimalist dark marble backdrop setting, "
        "diffused softbox lighting with crisp rim highlights, 90mm macro lens, "
        "centered hero product composition, razor-sharp commercial quality, ultra clean detail"
    ),
}

# Aliases mapping UI & legacy style strings to canonical keys.
STYLE_ALIASES: Dict[str, str] = {
    "photoreal": "photoreal",
    "photorealistic": "photoreal",
    "photo": "photoreal",
    "cinematic": "cinematic",
    "anime": "anime",
    "3drender": "3d_render",
    "render3d": "3d_render",
    "3d": "3d_render",
    "illustration": "illustration",
    "digitalart": "illustration",
    "oilpainting": "illustration",
    "cyberpunk": "cinematic",
    "productshot": "product_shot",
    "product": "product_shot",
    "luxuryminimal": "product_shot",
}

ASPECT_DIMENSIONS: Dict[str, Tuple[int, int]] = {
    "1:1": (1024, 1024),
    "16:9": (1344, 768),
    "9:16": (768, 1344),
    "4:5": (896, 1152),
}

DEFAULT_NEGATIVE_PROMPT = "blurry, extra fingers, deformed, watermark, text artifacts"

PREFIX_PATTERNS = [
    r"^(?:mujhe\s+|kya\s+tum\s+|kripya\s+|can\s+you\s+(?:generate|create|make|show)?\s*)",
    r"^(?:generate\s+(?:an?\s+)?image\s+of\s+|create\s+(?:an?\s+)?image\s+of\s+|make\s+(?:an?\s+)?image\s+of\s+)",
    r"^(?:draw\s+|photo\s+of\s+|image\s+of\s+|picture\s+of\s+)",
    r"^(?:ek\s+|kisi\s+|koi\s+|give\s+me\s+(?:a\s+)?)",
    r"^(?:please\s+|plz\s+)",
]

SUFFIX_PATTERNS = [
    r"(?:\s*(?:ki\s+photo|ki\s+image|ki\s+tasveer|ki\s+picture|banao|bana\s+do|dikhao|generate\s+karo|chahiye|please|plz))+\s*$",
    r"(?:\s*(?:photo|image|picture|wallpaper))+\s*$",
]

_HINGLISH_MARKERS = frozenset({
    "banao", "bana", "dikhao", "karo", "tasveer", "mujhe", "chahiye",
    "ek", "sher", "gaadi", "gadi", "kutta", "billi", "ghoda", "hathi",
    "pahad", "ladka", "ladki", "pani", "chand", "suraj", "mandir",
    "ghar", "barish", "nadi", "samudra", "ped", "phool", "raat", "subah", "shaam",
})


def normalize_style(style: str) -> str:
    """Normalize user style string to one of the 6 supported presets."""
    cleaned = re.sub(r"[\s_\-]+", "", (style or "").strip().lower())
    return STYLE_ALIASES.get(cleaned, "photoreal")


def dimensions_for_aspect(aspect: str) -> Tuple[int, int]:
    """Return canonical (width, height) pixel dimensions for supported aspects."""
    return ASPECT_DIMENSIONS.get(aspect, (1024, 1024))


def detect_language(text: str) -> str:
    """Detects whether prompt is in English, Devanagari Hindi, or Hinglish."""
    if any("\u0900" <= ch <= "\u097F" for ch in text):
        return "hindi"
    lower = text.lower()
    words = re.findall(r"\b[a-z]+\b", lower)
    if any(w in _HINGLISH_MARKERS for w in words) or any(
        phrase in lower for phrase in ("bana do", "ki photo", "banao na", "kar do", "ki image", "photo generate")
    ):
        return "hinglish"
    return "english"


def clean_conversational_prompt(text: str) -> str:
    """Strips conversational filler while preserving concrete subjects."""
    cleaned = text.strip()
    cleaned = re.sub(
        r"\b(?:give\s+me\s+(?:an?\s+)?|show\s+me\s+(?:an?\s+)?|can\s+you\s+(?:make|create|generate|draw)\s+(?:an?\s+)?)",
        "",
        cleaned,
        flags=re.IGNORECASE,
    ).strip()
    prev = None
    passes = 0
    while prev != cleaned and passes < 5:
        prev = cleaned
        for pattern in PREFIX_PATTERNS:
            cleaned = re.sub(pattern, "", cleaned, flags=re.IGNORECASE).strip()
        for pattern in SUFFIX_PATTERNS:
            cleaned = re.sub(pattern, "", cleaned, flags=re.IGNORECASE).strip()
        passes += 1
    return cleaned or text.strip()


def _build_magic_system_prompt(style_key: str, aspect: str) -> str:
    """System prompt instructing TITLE_MODEL to translate Hindi/Hinglish and expand visual elements."""
    return (
        "You are an expert prompt engineer for AI image generation.\n"
        "Convert the user's input (English, Hindi, or Hinglish) into a rich, concrete English image prompt in ONE step:\n"
        "1. Translate Hindi/Hinglish accurately to natural English while preserving proper nouns/places/brands verbatim.\n"
        "2. Expand concisely covering ALL 7 visual dimensions:\n"
        "   - subject (clear main subject details/pose/wardrobe)\n"
        "   - setting (environment/background context)\n"
        "   - lighting (light direction, mood, reflections)\n"
        "   - camera or lens (focal length / shot framing)\n"
        f"   - style (preset '{style_key}' aesthetic)\n"
        f"   - composition (aspect '{aspect}' framing & balance)\n"
        "   - quality words (ultra detailed, sharp focus, crisp texture)\n"
        "Output ONLY valid JSON with keys:\n"
        '{"detected_language":"english|hindi|hinglish","translated_subject":"...","final_prompt":"...","negative_prompt":"..."}\n'
        "No markdown fences, no commentary."
    )


def _parse_magic_json(text: str) -> Optional[Dict[str, str]]:
    cleaned = (text or "").strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    data = json.loads(cleaned)
    if isinstance(data, dict) and data.get("final_prompt"):
        return {k: str(v) for k, v in data.items()}
    return None


async def call_title_model_magic_prompt(
    raw_prompt: str,
    style_key: str,
    aspect: str,
) -> Optional[Dict[str, str]]:
    """Makes ONE LLM call via TITLE_MODEL to translate Hindi/Hinglish and expand visual details."""
    settings = get_settings()
    api_key = settings.get_sanitized_gemini_key()
    if not api_key:
        return None

    discovery = get_gemini_discovery_state()
    model_id = settings.TITLE_MODEL
    if discovery.discovery_succeeded and model_id not in discovery.raw_models:
        if discovery.active_chat_model:
            model_id = discovery.active_chat_model

    system_prompt = _build_magic_system_prompt(style_key, aspect)
    user_payload = f"{system_prompt}\n\nUser Input: {raw_prompt}"

    try:
        client = genai.Client(api_key=api_key)

        def _invoke() -> str:
            resp = client.models.generate_content(
                model=model_id,
                contents=user_payload,
                config=types.GenerateContentConfig(
                    temperature=0.35,
                    max_output_tokens=320,
                    response_mime_type="application/json",
                ),
            )
            return (getattr(resp, "text", None) or "").strip()

        raw_text = await asyncio.to_thread(_invoke)
        return _parse_magic_json(raw_text)
    except Exception as exc:
        logger.warning("TITLE_MODEL magic prompt call failed: %s", redact_secrets(str(exc)))
        return None


async def call_free_llm_magic_prompt(
    raw_prompt: str,
    style_key: str,
    aspect: str,
) -> Optional[Dict[str, str]]:
    """Zero-key OpenAI-compatible prompt engineer fallback when Gemini key is absent."""
    url = "https://text.pollinations.ai/openai"
    body = {
        "model": "openai-fast",
        "temperature": 0.35,
        "max_tokens": 320,
        "messages": [
            {"role": "system", "content": _build_magic_system_prompt(style_key, aspect)},
            {"role": "user", "content": f"User Input: {raw_prompt}"},
        ],
    }
    try:
        async with httpx.AsyncClient(timeout=8.0, follow_redirects=True) as client:
            resp = await client.post(url, json=body)
            if resp.status_code == 200:
                payload = resp.json()
                text = (
                    payload.get("choices", [{}])[0]
                    .get("message", {})
                    .get("content", "")
                )
                if text:
                    return _parse_magic_json(text)
    except Exception as exc:
        logger.warning("Zero-key LLM magic prompt fallback failed: %s", redact_secrets(str(exc)))
    return None


def _merge_negative_prompt(llm_neg: Optional[str] = None) -> str:
    merged = [p.strip() for p in f"{DEFAULT_NEGATIVE_PROMPT}, {llm_neg or ''}".split(",") if p.strip()]
    seen = set()
    unique = []
    for part in merged:
        low = part.lower()
        if low not in seen:
            seen.add(low)
            unique.append(part)
    return ", ".join(unique)


def _finalize_llm_expansion(
    llm_result: Dict[str, str],
    raw_prompt: str,
    detected_lang: str,
    style: str,
    style_key: str,
    aspect: str,
    expanded_by: str,
) -> Dict[str, Any]:
    cleaned_subject = clean_conversational_prompt(raw_prompt)
    llm_subject = (llm_result.get("translated_subject") or cleaned_subject or raw_prompt).strip()
    if (
        len(cleaned_subject.split()) >= 2
        and detected_lang == "english"
        and cleaned_subject.lower() not in llm_subject.lower()
    ):
        llm_subject = f"{cleaned_subject} - {llm_subject}"

    final_prompt = (llm_result.get("final_prompt") or llm_subject).strip()
    preset_suffix = STYLE_PRESETS[style_key]
    if style_key not in final_prompt.lower() and "detailed" not in final_prompt.lower():
        final_prompt = f"{final_prompt}, {preset_suffix}"

    return {
        "original_prompt": raw_prompt,
        "detected_language": llm_result.get("detected_language", detected_lang),
        "translated_subject": llm_subject,
        "final_prompt": final_prompt,
        "negative_prompt": _merge_negative_prompt(llm_result.get("negative_prompt")),
        "visual_style": style_key,
        "requested_style": style,
        "aspect": aspect,
        "expanded_by": expanded_by,
    }


async def expand_magic_prompt(
    prompt: str,
    style: str = "photoreal",
    aspect: str = "1:1",
    enable_magic: bool = True,
) -> Dict[str, Any]:
    """
    Translates Hindi/Hinglish via ONE LLM call (TITLE_MODEL) and expands prompt with
    subject, setting, lighting, camera/lens, style, composition, and quality descriptors.
    """
    raw_prompt = prompt.strip()
    detected_lang = detect_language(raw_prompt)
    style_key = normalize_style(style)
    cleaned_subject = clean_conversational_prompt(raw_prompt)

    if enable_magic:
        llm_result = await call_title_model_magic_prompt(raw_prompt, style_key, aspect)
        if llm_result:
            return _finalize_llm_expansion(
                llm_result, raw_prompt, detected_lang, style, style_key, aspect, "title_model"
            )

        free_result = await call_free_llm_magic_prompt(raw_prompt, style_key, aspect)
        if free_result:
            return _finalize_llm_expansion(
                free_result, raw_prompt, detected_lang, style, style_key, aspect, "fallback_llm"
            )

    preset_modifier = STYLE_PRESETS[style_key]
    final_prompt = f"{cleaned_subject}, {preset_modifier}" if enable_magic else cleaned_subject
    return {
        "original_prompt": raw_prompt,
        "detected_language": detected_lang,
        "translated_subject": cleaned_subject,
        "final_prompt": final_prompt,
        "negative_prompt": DEFAULT_NEGATIVE_PROMPT,
        "visual_style": style_key,
        "requested_style": style,
        "aspect": aspect,
        "expanded_by": "template_fallback" if enable_magic else "raw",
    }
