import logging
import re
from typing import Optional, Dict, Any, Tuple

from backend.services.magic_prompt import clean_conversational_prompt, rule_based_translation

logger = logging.getLogger("hitech.image.intent_router")

# Edit action keyword patterns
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
    Classifies the user's intent:
    - GENERATE_NEW
    - EDIT_UPLOADED
    - CONTINUE_EDIT
    """
    lower = prompt.lower().strip()

    # If user explicitly asks for a new image even if an image was open
    if any(re.search(pat, lower) for pat in NEW_IMAGE_TRIGGERS):
        cleaned = clean_conversational_prompt(prompt)
        return {
            "intent": "GENERATE_NEW",
            "operation": "new_generation",
            "instruction": cleaned,
            "confidence": 0.95,
            "requires_image": False,
        }

    # If no image is provided, default to GENERATE_NEW
    if not has_image:
        cleaned = clean_conversational_prompt(prompt)
        return {
            "intent": "GENERATE_NEW",
            "operation": "new_generation",
            "instruction": cleaned,
            "confidence": 1.0,
            "requires_image": False,
        }

    # If image IS provided, classify as edit
    operation = "general_edit"
    for pattern, op_name in EDIT_PATTERNS:
        if re.search(pattern, lower):
            operation = op_name
            break

    # Determine whether it is first edit on uploaded image or subsequent iterative edit
    intent_type = "CONTINUE_EDIT" if is_subsequent_edit else "EDIT_UPLOADED"

    # Translate instruction if Hinglish
    cleaned_instruction = clean_conversational_prompt(prompt)
    translated_instruction = rule_based_translation(cleaned_instruction)

    return {
        "intent": intent_type,
        "operation": operation,
        "instruction": translated_instruction or prompt.strip(),
        "confidence": 0.9,
        "requires_image": True,
    }
