import logging
import re
from typing import Any, Dict

from backend.services.magic_prompt import call_title_model_magic_prompt, clean_conversational_prompt

logger = logging.getLogger("hitech.image.intent_router")

EDIT_PATTERNS = [
    (r"(?:remove|delete|erase|hatao|hata\s+do|mitao)", "object_removal"),
    (r"(?:add|insert|include|daalo|jodo|lagao|banao)", "object_addition"),
    (r"(?:background|piche|bg)\s*(?:change|badlo|badal\s+do|replace)", "background_replacement"),
    (r"(?:change|badlo|badal\s+do|replace|swap)", "general_edit"),
    (r"(?:color|colour|rang)\s*(?:change|badlo|kar\s+do)", "color_adjustment"),
    (r"(?:light|lighting|bright|dark|ujala|roshni)", "lighting_change"),
    (r"(?:cartoon|anime|sketch|painting|art|style)", "style_transfer"),
    (r"(?:make\s+it|isko\s+banao|ise\s+karo)", "general_edit"),
]

NEW_IMAGE_TRIGGERS = [
    r"\b(?:new\s+image|naya\s+photo|nayi\s+tasveer|start\s+over|fresh\s+canvas)\b",
    r"\b(?:from\s+scratch|bilkul\s+naya)\b",
]


def classify_intent(
    prompt: str,
    has_image: bool = False,
    is_subsequent_edit: bool = False,
) -> Dict[str, Any]:
    """
    Classifies user image intent cleanly without rule-based translation tables:
    - GENERATE_NEW
    - EDIT_UPLOADED
    - CONTINUE_EDIT
    """
    lower = prompt.lower().strip()
    cleaned = clean_conversational_prompt(prompt)

    if any(re.search(pat, lower) for pat in NEW_IMAGE_TRIGGERS):
        return {
            "intent": "GENERATE_NEW",
            "operation": "new_generation",
            "instruction": cleaned,
            "confidence": 0.95,
            "requires_image": False,
        }

    if not has_image:
        return {
            "intent": "GENERATE_NEW",
            "operation": "new_generation",
            "instruction": cleaned,
            "confidence": 1.0,
            "requires_image": False,
        }

    operation = "general_edit"
    for pattern, op_name in EDIT_PATTERNS:
        if re.search(pattern, lower):
            operation = op_name
            break

    intent_type = "CONTINUE_EDIT" if is_subsequent_edit else "EDIT_UPLOADED"
    return {
        "intent": intent_type,
        "operation": operation,
        "instruction": cleaned or prompt.strip(),
        "confidence": 0.9,
        "requires_image": True,
    }


async def translate_edit_instruction(instruction: str) -> str:
    """Translates Hindi/Hinglish edit instruction cleanly using TITLE_MODEL when available."""
    cleaned = clean_conversational_prompt(instruction)
    llm_res = await call_title_model_magic_prompt(cleaned, "photoreal", "1:1")
    if llm_res and llm_res.get("translated_subject"):
        return llm_res["translated_subject"].strip()
    return cleaned or instruction.strip()
