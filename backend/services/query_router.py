"""
Query classification router for HiTech AI Assistant.

Classifies incoming user messages into:
- `DOC`: attached document Q&A (never uses web search)
- `MARKET`: forex, gold, crypto, indices, rates, central banks (uses live market snapshot)
- `FRESH`: news, today, latest, current, live scores, recent laws, 'abhi kya chal raha hai'
           (uses Gemini Google Search grounding + returns clickable sources)
- `STATIC`: timeless explanations, coding, grammar, math, writing

Uses a cheap LLM classification call (`TITLE_MODEL`) returning strict JSON,
with deterministic regex fallback if the client is unavailable or classification fails.
"""

import asyncio
from dataclasses import dataclass
import json
import logging
import re
from typing import Any, Literal, Optional

from google.genai import types

from backend.services.gemini_models import get_gemini_discovery_state
from backend.services.live_data.symbols import extract_symbols_from_query
from backend.services.market_snapshot import is_market_or_macro_query
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.query_router")

RouteCategory = Literal["STATIC", "FRESH", "MARKET", "DOC"]
VALID_ROUTES: frozenset[str] = frozenset({"STATIC", "FRESH", "MARKET", "DOC"})

_DOC_MARKERS = (
    "=== attached document context ===",
    "=== strict grounded document q&a rules ===",
)

_FRESH_REGEX = re.compile(
    r"(?:"
    r"\b(?:"
    r"news|headlines?|breaking|taaza\s+khabar|khabar|"
    r"today'?s?\s+(?:news|weather|score|match|update|updates|events?|law|laws|headline|headlines)|"
    r"latest(?:\s+(?:news|update|updates|version|stable\s+version|release|score|laws?|rules?|policy|policies))?|"
    r"current(?:ly)?\s+(?:pm|prime\s+minister|president|ceo|cm|governor|minister|chief|score|status|law|laws|rule|rules|version|weather|news|affairs|situation)|"
    r"recent(?:ly)?\s+(?:news|update|law|laws|amendment|judgment|ruling|release|election)|"
    r"abhi\s+kya\s+chal\s+raha(?:\s+hai)?|aaj\s+kya\s+(?:chal\s+raha|hua|news|khabar|score)(?:\s+hai)?|"
    r"kya\s+ho\s+raha\s+hai|aaj\s+ki\s+(?:taaza\s+)?khabar|sabse\s+badi\s+(?:latest\s+)?news|"
    r"live\s+(?:score|scores|match|updates?|news)|match\s+(?:score|kaun\s+jeeta|result)|who\s+won|"
    r"(?:new|amended|updated)\s+(?:law|laws|bill|act|tax\s+rule|regulation|policy|kanoon)|"
    r"naye\s+(?:kanoon|niyam|rules?)|election\s+results?|ipl\s+score|world\s+cup\s+score|"
    r"weather\s+(?:today|now|in\b)|mausam\s+(?:kaisa|aaj)"
    r")\b|"
    r"ता[जज़]ा\s*(?:खबर|समाचार)|मुख्य\s+समाचार|आज\s+की\s+(?:ता[जज़]ा\s+)?खबर|"
    r"अभी\s+क्या\s+चल\s+रहा|अभी\s+सबसे\s+ता[जज़]ा|लाइव\s+स्कोर|आज\s+का\s+मौसम"
    r")",
    re.IGNORECASE,
)

# Definitional questions about concepts like "CPI ka matlab kya hota hai" belong to STATIC.
_CONCEPTUAL_DEFINITION_REGEX = re.compile(
    r"\b("
    r"ka\s+matlab(?:\s+kya\s+(?:hota\s+)?hai)?|kya\s+matlab\s+hota\s+hai|"
    r"what\s+(?:does|is)\s+(?:the\s+)?(?:meaning|definition)\s+of|"
    r"define\b|syntax\s+of|grammar|difference\s+between|farak\s+kya\s+hai|"
    r"kya\s+(?:difference|farak)\s+(?:hota\s+)?hai"
    r")\b",
    re.IGNORECASE,
)

_LIVE_PRICE_OR_SCHEDULE_REGEX = re.compile(
    r"\b("
    r"price|rate|rates|kitna\s+(?:chal\s+raha\s+)?hai|value\s+today|right\s+now|live|"
    r"aaj\s+ka\s+(?:rate|bhav|price)|today'?s?\s+(?:rate|price|session)|"
    r"next\s+(?:meeting|fomc|cpi|nfp)|kab\s+hai|when\s+is"
    r")\b",
    re.IGNORECASE,
)

_ROUTER_PROMPT_TEMPLATE = (
    "Classify the following user message into EXACTLY ONE category:\n"
    '- "DOC": asks about an attached or uploaded document/file.\n'
    '- "MARKET": asks about live/current prices, rates, share/stock quotes (e.g. Reliance, TCS, AAPL, NVDA), '
    "forex (dollar rupee, EUR/USD), gold/silver ('sona'/'chandi'), crude oil, crypto (Bitcoin, ETH, SOL), "
    "stock indices (Nifty 50, Sensex, S&P 500), bond yields, % moves, interest rates, FOMC/CPI/NFP schedules, "
    "or central bank policy moves — EVEN if phrased with 'abhi kya chal raha hai' or 'aaj' or 'today'.\n"
    '- "FRESH": asks for recent or real-time non-market info: current news, headlines, today\'s events, '
    "'abhi kya chal raha hai' (general news), sports scores, weather, newly passed laws/rules, or current officeholders.\n"
    '- "STATIC": timeless explanations/definitions (e.g. \'CPI ka matlab kya hota hai\'), coding help, '
    "grammar, math, translations, or general concepts.\n\n"
    'Respond ONLY with JSON matching: {"category": "STATIC|FRESH|MARKET|DOC", "reason": "short phrase"}\n\n'
    "User message:\n"
)


@dataclass(frozen=True)
class QueryRouteResult:
    category: RouteCategory
    used_llm: bool
    reason: str = ""


def _has_attached_document_context(query: str) -> bool:
    lower = (query or "").lower()
    return any(marker in lower for marker in _DOC_MARKERS)


def classify_query_regex(query: str) -> RouteCategory:
    """Deterministic word-boundary regex classifier used as fallback & fast DOC guard."""
    raw = (query or "").strip()
    if not raw:
        return "STATIC"

    if _has_attached_document_context(raw):
        return "DOC"

    # Keep purely conceptual/definitional questions on STATIC even if they name CPI/FOMC.
    if _CONCEPTUAL_DEFINITION_REGEX.search(raw) and not _LIVE_PRICE_OR_SCHEDULE_REGEX.search(raw):
        if not _FRESH_REGEX.search(raw):
            return "STATIC"

    matched_symbols = extract_symbols_from_query(raw)
    if is_market_or_macro_query(raw) or matched_symbols or re.search(
        r"\b(stock\s+price|share\s+price|ka\s+(?:bhav|rate|price)|ki\s+price|ticker|quote)\b",
        raw,
        re.IGNORECASE,
    ):
        if _CONCEPTUAL_DEFINITION_REGEX.search(raw) and not _LIVE_PRICE_OR_SCHEDULE_REGEX.search(raw):
            return "STATIC"
        return "MARKET"

    if _FRESH_REGEX.search(raw):
        return "FRESH"

    return "STATIC"


def _parse_router_json(raw_text: Any) -> Optional[QueryRouteResult]:
    if not isinstance(raw_text, str):
        return None
    cleaned = raw_text.strip()
    if not cleaned:
        return None

    # Strip optional markdown code fences if model returned ```json ... ```
    cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", cleaned, flags=re.IGNORECASE).strip()
    try:
        data = json.loads(cleaned)
    except Exception:
        match = re.search(r'"category"\s*:\s*"(STATIC|FRESH|MARKET|DOC)"', cleaned, re.IGNORECASE)
        if not match:
            return None
        cat = match.group(1).upper()
        return QueryRouteResult(category=cat, used_llm=True, reason="extracted_category")  # type: ignore[arg-type]

    if not isinstance(data, dict):
        return None
    raw_cat = str(data.get("category") or "").strip().upper()
    if raw_cat not in VALID_ROUTES:
        return None
    reason = str(data.get("reason") or "").strip()
    return QueryRouteResult(
        category=raw_cat,  # type: ignore[arg-type]
        used_llm=True,
        reason=reason,
    )


async def classify_query(
    query: str,
    *,
    client: Any = None,
    settings: Any = None,
) -> QueryRouteResult:
    """
    Classifies a user message as `STATIC`, `FRESH`, `MARKET`, or `DOC`.
    `DOC` messages are short-circuited directly; otherwise tries `TITLE_MODEL`
    with JSON output and falls back cleanly to regex rules on error/absence.
    """
    raw = (query or "").strip()
    if _has_attached_document_context(raw):
        return QueryRouteResult(category="DOC", used_llm=False, reason="attached_document_context")

    if client is not None:
        title_model = getattr(settings, "TITLE_MODEL", "gemini-3.5-flash-lite") if settings else "gemini-3.5-flash-lite"
        discovery = get_gemini_discovery_state()
        if discovery.discovery_succeeded and title_model not in discovery.raw_models:
            if discovery.active_chat_model:
                title_model = discovery.active_chat_model

        prompt = f"{_ROUTER_PROMPT_TEMPLATE}{raw[:600]}"
        try:
            def _call_classifier():
                return client.models.generate_content(
                    model=title_model,
                    contents=prompt,
                    config=types.GenerateContentConfig(
                        temperature=0.0,
                        max_output_tokens=60,
                        response_mime_type="application/json",
                    ),
                )

            response = await asyncio.wait_for(asyncio.to_thread(_call_classifier), timeout=4.0)
            parsed = _parse_router_json(getattr(response, "text", None))
            if parsed is not None:
                return parsed
        except Exception as exc:
            logger.debug(f"[QueryRouter] LLM router fallback to regex: {redact_secrets(str(exc))}")

    fallback_cat = classify_query_regex(raw)
    return QueryRouteResult(category=fallback_cat, used_llm=False, reason="regex_fallback")
