import json
import re
from typing import List, Optional

from backend.models import ChatMessageSchema

_DEVANAGARI_RE = re.compile(r"[\u0900-\u097F]")
_HINGLISH_MARKERS = re.compile(
    r"\b(?:kya|hai|hain|kaise|kaisa|kaisi|abhi|aaj|kal|chal|raha|rahi|rahe|"
    r"batao|samjhao|likho|bana|banaye|karo|karna|chahiye|nahi|nhi|hota|hoti|"
    r"mein|me|aur|se|ko|ka|ki|ke|mujhe|mera|meri|hum|aap|yaar|bhai|kitna|kyu|kyon)\b",
    re.IGNORECASE,
)


def _extract_user_query(raw: str) -> str:
    """Strips document-grounding wrappers so follow-up prompts stay compact and safe."""
    text = (raw or "").strip()
    if "=== attached document context ===" in text.lower():
        match = re.search(r"User Query:\s*(.+)", text, re.IGNORECASE | re.DOTALL)
        if match:
            return match.group(1).strip()
    return text


def detect_followup_language(user_text: str, language_hint: Optional[str] = None) -> str:
    """Returns 'hi' (Devanagari Hindi), 'hinglish' (Roman Hindi+English), or 'en'."""
    hint = (language_hint or "").strip().lower()
    if _DEVANAGARI_RE.search(user_text):
        return "hi"
    if _HINGLISH_MARKERS.search(user_text):
        return "hinglish"
    if hint in {"hi", "hindi"}:
        return "hi"
    if hint == "hinglish":
        return "hinglish"
    return "en"


def build_followups_prompt(
    history: List[ChatMessageSchema],
    language: Optional[str] = None,
) -> tuple[str, str]:
    """Builds the prompt sent to TITLE_MODEL and returns `(prompt, detected_lang)`."""
    last_user = next(
        (_extract_user_query(m.text) for m in reversed(history) if m.role == "user"),
        "",
    )
    last_assistant = next(
        (m.text for m in reversed(history) if m.role == "assistant"),
        "",
    )
    detected_lang = detect_followup_language(last_user, language_hint=language)
    lang_label = {
        "hi": "Hindi (Devanagari script only)",
        "hinglish": "Hinglish (Hindi words mixed with English in Roman/Latin script only)",
        "en": "English",
    }[detected_lang]

    prompt = (
        f"Language requirement: write ALL 3 follow-up suggestions strictly in {lang_label}.\n"
        "Generate exactly 3 short, natural follow-up questions or next-step prompts the user "
        "might click next based on this exchange. Keep each under 60 characters, with no numbering.\n"
        'Return ONLY valid JSON matching: {"suggestions": ["...", "...", "..."]}\n\n'
        f"User question: {last_user[:400]}\n"
        f"Assistant answer snippet: {last_assistant[:700]}"
    )
    return prompt, detected_lang


def parse_followups_response(raw_text: str) -> List[str]:
    """Extracts up to 3 clean, deduplicated follow-up strings from JSON or plain text."""
    cleaned = (raw_text or "").strip()
    if not cleaned:
        return []

    candidates: List[str] = []
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.IGNORECASE | re.DOTALL).strip()

    try:
        parsed = json.loads(cleaned)
        if isinstance(parsed, dict):
            raw_list = parsed.get("suggestions") or parsed.get("followups") or parsed.get("items")
            if isinstance(raw_list, list):
                candidates = [str(item) for item in raw_list]
        elif isinstance(parsed, list):
            candidates = [str(item) for item in parsed]
    except Exception:
        json_obj_match = re.search(r"\{.*\}", cleaned, re.DOTALL)
        if json_obj_match:
            try:
                parsed = json.loads(json_obj_match.group(0))
                raw_list = parsed.get("suggestions") or parsed.get("followups")
                if isinstance(raw_list, list):
                    candidates = [str(item) for item in raw_list]
            except Exception:
                pass
        if not candidates:
            candidates = [line for line in cleaned.splitlines() if line.strip()]

    results: List[str] = []
    seen = set()
    for raw_item in candidates:
        item = re.sub(r"^\s*(?:[-*•]+|\d+[.)])\s*", "", raw_item).strip()
        item = item.strip("\"'` ").strip()
        if len(item) < 4:
            continue
        if len(item) > 90:
            item = item[:87].rstrip() + "..."
        key = item.lower()
        if key in seen:
            continue
        seen.add(key)
        results.append(item)
        if len(results) == 3:
            break
    return results


def fallback_followups(lang: str) -> List[str]:
    """Deterministic language-matched follow-up chips used only as last fallback."""
    if lang == "hi":
        return [
            "इसे एक सरल उदाहरण से समझाइए",
            "इसमें किन मुख्य बातों का ध्यान रखें?",
            "अगला कदम क्या होना चाहिए?",
        ]
    if lang == "hinglish":
        return [
            "Isse ek simple example ke saath samjhao",
            "Isme kin important points ka dhyan rakhein?",
            "Iske baad next step kya lena chahiye?",
        ]
    return [
        "Explain with a simple example",
        "What are the key takeaways?",
        "What should I check next?",
    ]


def ensure_three_followups(parsed: List[str], lang: str) -> List[str]:
    """Pads to 3 crisp suggestions using language-matched fallbacks when fewer are returned."""
    results = list(parsed[:3])
    seen = {item.lower() for item in results}
    for candidate in fallback_followups(lang):
        if len(results) == 3:
            break
        if candidate.lower() not in seen:
            seen.add(candidate.lower())
            results.append(candidate)
    return results[:3]
