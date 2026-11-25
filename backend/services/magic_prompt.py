import json
import logging
import re
from typing import Optional, Dict, Any, Tuple
import httpx

from backend.config import get_settings

logger = logging.getLogger("hitech.image.magic_prompt")

# Style presets mapping to professional rendering modifiers
STYLE_PRESETS: Dict[str, str] = {
    "photorealistic": "hyperrealistic, 8k resolution, cinematic lighting, ultra detailed, sharp focus, professional 35mm photography, masterwork",
    "cinematic": "cinematic still, 35mm film grain, dramatic atmospheric lighting, shallow depth of field, anamorphic lens, epic frame",
    "cyberpunk": "cyberpunk aesthetic, vibrant neon reflections, volumetric rain, futuristic high-tech city, octane render",
    "digitalart": "trending on artstation, intricate digital illustration, dynamic lighting, fantasy concept art, masterpiece",
    "anime": "anime art style, makoto shinkai aesthetic, vibrant saturated colors, detailed anime background, expressive line art",
    "oilpainting": "classical oil painting on textured canvas, dramatic chiaroscuro, expressive impasto brushstrokes, fine art gallery piece",
    "render3d": "3d blender render, octane render, ray tracing reflections, subsurface scattering, stylized perfection, 8k",
    "luxuryminimal": "luxury executive aesthetic, champagne gold and obsidian black marble, elegant minimalist studio lighting, sleek composition",
}

DEFAULT_NEGATIVE_PROMPT = (
    "blurry, low quality, distorted, bad anatomy, deformed limbs, extra fingers, "
    "watermark, text, signature, low resolution, artifacts, mutated, poorly drawn"
)

# Common Hinglish phrases & word transliterations
HINGLISH_VOCAB = {
    "gaadi": "car",
    "gadi": "car",
    "sher": "tiger",
    "bagh": "tiger",
    "kutta": "dog",
    "billi": "cat",
    "ghoda": "horse",
    "hathi": "elephant",
    "shehar": "city",
    "pahad": "mountain",
    "ladka": "boy",
    "ladki": "girl",
    "pani": "water",
    "chand": "moon",
    "suraj": "sun",
    "mandir": "temple",
    "rasta": "road",
    "ghar": "house",
    "banao": "create",
    "dikhao": "show",
    "chahiye": "wanted",
    "badlo": "change",
    "hatao": "remove",
    "rang": "color",
    "piche": "background",
    "aage": "foreground",
    "lal": "red",
    "neela": "blue",
    "hara": "green",
    "peela": "yellow",
    "safed": "white",
    "kala": "black",
    "sundar": "beautiful",
    "bada": "big",
    "chhota": "small",
}

# Conversational stripping patterns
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


def detect_language(text: str) -> str:
    """Detects whether prompt is in English, Devanagari Hindi, or Hinglish."""
    # Check for Devanagari Unicode range
    if any("\u0900" <= ch <= "\u097F" for ch in text):
        return "hindi"

    lower = text.lower()
    words = re.findall(r"\b[a-z]+\b", lower)
    hinglish_count = sum(1 for w in words if w in HINGLISH_VOCAB)

    if hinglish_count >= 1 or any(
        phrase in lower for phrase in ["bana do", "ki photo", "banao na", "kar do", "karo", "mujhe", "chahiye"]
    ):
        return "hinglish"

    return "english"


def clean_conversational_prompt(text: str) -> str:
    """Strips conversational noise while strictly preserving subjects."""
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


def rule_based_translation(text: str) -> str:
    """Translates Hinglish words to English while maintaining proper nouns and specific subjects."""
    cleaned = clean_conversational_prompt(text)
    words = cleaned.split()
    translated_words = []
    for w in words:
        clean_w = re.sub(r"[^\w]", "", w.lower())
        if clean_w in HINGLISH_VOCAB:
            translated_words.append(HINGLISH_VOCAB[clean_w])
        else:
            translated_words.append(w)
    return " ".join(translated_words)


async def call_gemini_magic_prompt(raw_prompt: str, style: str) -> Optional[Dict[str, str]]:
    """Uses Gemini 1.5 Flash to faithfully translate, expand, and format the prompt."""
    settings = get_settings()
    api_key = settings.get_sanitized_gemini_key()
    if not api_key:
        return None

    url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key={api_key}"

    system_prompt = (
        "You are an expert prompt engineer for cutting-edge text-to-image AI generators (FLUX, Imagen 3, Midjourney). "
        "Task:\n"
        "1. Understand the user's prompt (which may be in English, Hindi, or Hinglish).\n"
        "2. If in Hindi or Hinglish, accurately translate the meaning to fluent English while preserving all specific nouns, names, cities, landmarks, vehicles, and brands exactly.\n"
        "3. Enhance the prompt into an ultra-descriptive, visual description highlighting lighting, composition, texture, and mood, matching requested style: '" + style + "'.\n"
        "4. DO NOT change specific subjects (e.g. if the user asked for Mumbai city, describe Mumbai city; if Royal Enfield bike, describe Royal Enfield motorcycle; do NOT substitute with cyberpunk or fantasy unless requested).\n"
        "5. Formulate a tailored negative prompt.\n"
        "Output ONLY valid JSON with keys:\n"
        "{\n"
        '  "detected_language": "english" | "hindi" | "hinglish",\n'
        '  "translated_subject": "...",\n'
        '  "final_prompt": "...",\n'
        '  "negative_prompt": "..."\n'
        "}\n"
        "No markdown backticks, no explanations."
    )

    body = {
        "contents": [
            {
                "parts": [
                    {"text": f"{system_prompt}\n\nUser Input: {raw_prompt}"}
                ]
            }
        ],
        "generationConfig": {"temperature": 0.4, "maxOutputTokens": 350},
    }

    try:
        async with httpx.AsyncClient(timeout=8.0) as client:
            resp = await client.post(url, json=body)
            if resp.status_code == 200:
                text = resp.json()["candidates"][0]["content"]["parts"][0]["text"].strip()
                # Remove markdown fences if present
                if text.startswith("```"):
                    text = re.sub(r"^```(?:json)?\s*", "", text)
                    text = re.sub(r"\s*```$", "", text)
                data = json.loads(text)
                return data
    except Exception as e:
        logger.warning(f"Gemini magic prompt generation failed: {e}. Falling back to rule-based engine.")

    return None


async def expand_magic_prompt(
    prompt: str,
    style: str = "photorealistic",
    aspect: str = "1:1",
    enable_magic: bool = True,
) -> Dict[str, Any]:
    """
    Core entrypoint for Magic Prompt expansion.
    """
    raw_prompt = prompt.strip()
    detected_lang = detect_language(raw_prompt)

    # 1. Try LLM-based Magic Prompt if enabled
    if enable_magic:
        llm_result = await call_gemini_magic_prompt(raw_prompt, style)
        if llm_result and "final_prompt" in llm_result:
            return {
                "original_prompt": raw_prompt,
                "detected_language": llm_result.get("detected_language", detected_lang),
                "translated_subject": llm_result.get("translated_subject", raw_prompt),
                "final_prompt": llm_result.get("final_prompt", raw_prompt),
                "negative_prompt": llm_result.get("negative_prompt", DEFAULT_NEGATIVE_PROMPT),
                "visual_style": style,
                "aspect": aspect,
                "expanded_by": "gemini_llm",
            }

    # 2. Rule-based translation and visual expansion
    cleaned_subject = clean_conversational_prompt(raw_prompt)
    translated_subject = rule_based_translation(cleaned_subject)

    # Normalize style
    norm_style = style.lower().replace(" ", "").replace("_", "").replace("-", "")
    style_modifier = STYLE_PRESETS.get(norm_style, STYLE_PRESETS["photorealistic"])

    # Build final prompt preserving user's precise subject
    if enable_magic:
        final_prompt = f"{translated_subject}, {style_modifier}"
    else:
        final_prompt = translated_subject

    return {
        "original_prompt": raw_prompt,
        "detected_language": detected_lang,
        "translated_subject": translated_subject,
        "final_prompt": final_prompt,
        "negative_prompt": DEFAULT_NEGATIVE_PROMPT,
        "visual_style": style,
        "aspect": aspect,
        "expanded_by": "rule_engine",
    }
