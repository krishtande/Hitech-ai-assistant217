import json
import logging
import re
from typing import Optional, Dict, Any, Tuple
import httpx

from backend.config import get_settings
from backend.services.security import redact_secrets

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
    "blurry, low quality, distorted, bad anatomy, deformed limbs, extra arms, extra legs, "
    "extra hands, extra fingers, fused fingers, watermark, text, signature, low resolution, artifacts, mutated, poorly drawn"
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
    "barish": "rain",
    "nadi": "river",
    "samudra": "ocean",
    "ped": "tree",
    "phool": "flower",
    "tara": "star",
    "raat": "night",
    "subah": "morning",
    "shaam": "evening",
}

# Common chat typos, phonetic shortcuts, and iconic character aliases for fallback rule engine
TYPO_AND_ALIAS_MAP = {
    "spide": "Spider-Man in his iconic red and blue webbed superhero costume with sharp white mask eyes",
    "spidey": "Spider-Man in his iconic red and blue webbed superhero costume with sharp white mask eyes",
    "spiderman": "Spider-Man in his iconic red and blue webbed superhero costume with sharp white mask eyes",
    "spider-man": "Spider-Man in his iconic red and blue webbed superhero costume with sharp white mask eyes",
    "ironman": "Iron Man in sleek red and gold powered armor suit with glowing chest arc reactor",
    "batman": "Batman in dark knight armored cape and pointed cowl",
    "superman": "Superman in classic blue superhero suit with red cape and S emblem",
    "hulk": "The Incredible Hulk, massive green muscular superhero",
    "thor": "Thor, Norse thunder god holding enchanted Mjolnir hammer",
    "deadpool": "Deadpool in red and black tactical mercenary suit",
    "joker": "Joker in purple tailored suit with iconic smile",
    "hanuman": "Lord Hanuman, radiant Hindu deity holding golden mace",
    "krishna": "Lord Krishna playing golden bansuri flute",
    "ganesh": "Lord Ganesha with ornate golden crown",
    "mahadev": "Lord Shiva meditating in the snowy Himalayas",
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
    """Translates Hinglish words and common typos/aliases while preserving proper nouns."""
    cleaned = clean_conversational_prompt(text)
    words = cleaned.split()
    translated_words = []
    for w in words:
        clean_w = re.sub(r"[^\w-]", "", w.lower())
        if clean_w in TYPO_AND_ALIAS_MAP:
            translated_words.append(TYPO_AND_ALIAS_MAP[clean_w])
        elif clean_w in HINGLISH_VOCAB:
            translated_words.append(HINGLISH_VOCAB[clean_w])
        else:
            translated_words.append(w)
    return " ".join(translated_words)


def _build_magic_system_prompt(style: str) -> str:
    """Shared system instruction for LLM-based prompt translation & visual expansion."""
    return (
        "You are an expert prompt engineer for Stable Diffusion XL, AbsoluteReality, and FLUX image generators. "
        "Task:\n"
        "1. Understand the user's prompt (English, Hindi, or Hinglish) and fix typos/abbreviations/slang "
        "(for example, 'spide' or 'spidey' -> 'Spider-Man', 'spiderman' -> 'Spider-Man', 'ironman' -> 'Iron Man').\n"
        "2. Translate Hindi or Hinglish accurately to fluent English while preserving exact named cities, landmarks, "
        "vehicles, and brands verbatim (e.g., 'Mumbai city', 'Royal Enfield').\n"
        "3. Expand into a crisp, concrete visual scene description specifying subject features (costume/pose/details), "
        f"lighting, camera composition, mood, and style '{style}'.\n"
        "4. Formulate a concise negative_prompt blocking distortion, bad anatomy, extra fingers, and watermarks.\n"
        "Output ONLY valid JSON with keys:\n"
        "{\n"
        '  "detected_language": "english" | "hindi" | "hinglish",\n'
        '  "translated_subject": "...",\n'
        '  "final_prompt": "...",\n'
        '  "negative_prompt": "..."\n'
        "}\n"
        "No markdown fences, no commentary."
    )


def _parse_magic_json(text: str) -> Optional[Dict[str, str]]:
    """Extracts JSON object cleanly even if wrapped in code fences."""
    cleaned = text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start != -1 and end > start:
        cleaned = cleaned[start : end + 1]
    data = json.loads(cleaned)
    if isinstance(data, dict) and data.get("final_prompt"):
        return data
    return None


async def call_gemini_magic_prompt(raw_prompt: str, style: str) -> Optional[Dict[str, str]]:
    """Uses Gemini 2.5 Flash to faithfully translate, expand, and format the prompt."""
    settings = get_settings()
    api_key = settings.get_sanitized_gemini_key()
    if not api_key:
        return None

    url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"
    system_prompt = _build_magic_system_prompt(style)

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
            resp = await client.post(
                url,
                headers={"x-goog-api-key": api_key},
                json=body,
            )
            if resp.status_code == 200:
                text = resp.json()["candidates"][0]["content"]["parts"][0]["text"]
                parsed = _parse_magic_json(text)
                if parsed:
                    return parsed
    except Exception as e:
        logger.warning(f"Gemini magic prompt generation failed: {redact_secrets(str(e))}. Falling back.")

    return None


async def call_free_llm_magic_prompt(raw_prompt: str, style: str) -> Optional[Dict[str, str]]:
    """Zero-key OpenAI-compatible prompt engineer fallback via Pollinations text gateway."""
    url = "https://text.pollinations.ai/openai"
    body = {
        "model": "openai-fast",
        "temperature": 0.35,
        "max_tokens": 350,
        "seed": 42,
        "messages": [
            {"role": "system", "content": _build_magic_system_prompt(style)},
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
                    parsed = _parse_magic_json(text)
                    if parsed:
                        return parsed
    except Exception as e:
        logger.warning(f"Zero-key LLM magic prompt failed: {e}. Falling back to rule engine.")

    return None


def _finalize_llm_expansion(
    llm_result: Dict[str, str],
    raw_prompt: str,
    detected_lang: str,
    style: str,
    aspect: str,
    expanded_by: str,
) -> Dict[str, Any]:
    """Guarantees subject fidelity and style keywords on LLM-expanded prompts."""
    norm_style = style.lower().replace(" ", "").replace("_", "").replace("-", "")
    cleaned_subject = clean_conversational_prompt(raw_prompt)
    llm_subject = (llm_result.get("translated_subject") or cleaned_subject or raw_prompt).strip()

    # Preserve multi-word explicit English nouns (e.g. "Mumbai city", "Royal Enfield")
    if (
        len(cleaned_subject.split()) >= 2
        and detected_lang == "english"
        and cleaned_subject.lower() not in llm_subject.lower()
    ):
        llm_subject = f"{cleaned_subject} - {llm_subject}"

    final_prompt = (llm_result.get("final_prompt") or llm_subject).strip()
    if norm_style == "photorealistic" and (
        "hyperrealistic" not in final_prompt.lower() and "8k" not in final_prompt.lower()
    ):
        final_prompt = f"{final_prompt}, hyperrealistic, 8k resolution, sharp focus"
    elif norm_style in STYLE_PRESETS and style.lower() not in final_prompt.lower():
        final_prompt = f"{final_prompt}, {STYLE_PRESETS[norm_style]}"

    llm_neg = (llm_result.get("negative_prompt") or "").strip()
    merged_neg_parts = [p.strip() for p in f"{llm_neg}, {DEFAULT_NEGATIVE_PROMPT}".split(",") if p.strip()]
    seen_neg = set()
    final_neg_parts = []
    for part in merged_neg_parts:
        low = part.lower()
        if low not in seen_neg:
            seen_neg.add(low)
            final_neg_parts.append(part)

    return {
        "original_prompt": raw_prompt,
        "detected_language": llm_result.get("detected_language", detected_lang),
        "translated_subject": llm_subject,
        "final_prompt": final_prompt,
        "negative_prompt": ", ".join(final_neg_parts),
        "visual_style": style,
        "aspect": aspect,
        "expanded_by": expanded_by,
    }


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

    # 1. Try LLM-based Magic Prompt if enabled (Gemini first, then zero-key LLM)
    if enable_magic:
        llm_result = await call_gemini_magic_prompt(raw_prompt, style)
        if llm_result and "final_prompt" in llm_result:
            return _finalize_llm_expansion(
                llm_result, raw_prompt, detected_lang, style, aspect, "gemini_llm"
            )

        free_result = await call_free_llm_magic_prompt(raw_prompt, style)
        if free_result and "final_prompt" in free_result:
            return _finalize_llm_expansion(
                free_result, raw_prompt, detected_lang, style, aspect, "zero_key_llm"
            )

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
