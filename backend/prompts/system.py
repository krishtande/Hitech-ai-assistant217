"""
Shared HiTech system prompt, IST clock helper, conversation history summarizer,
and provider error classifier.

Mirrored in Dart (`lib/core/ai/prompts/system_prompt.dart`) so backend and
on-device LLM providers share consistent behavior and instructions.
"""

from datetime import datetime, timedelta, timezone
from typing import Iterable, List, Optional, Tuple
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from backend.models import ChatMessageSchema
from backend.services.security import redact_secrets

try:
    IST_TZ = ZoneInfo("Asia/Kolkata")
except ZoneInfoNotFoundError:
    IST_TZ = timezone(timedelta(hours=5, minutes=30), name="IST")

DEFAULT_MAX_HISTORY_TURNS = 30
OFFLINE_MODE_BADGE = "Offline mode: limited answers"


def get_ist_now(now_utc: Optional[datetime] = None) -> datetime:
    """Returns current datetime in India Standard Time (Asia/Kolkata, UTC+05:30)."""
    if now_utc is None:
        return datetime.now(IST_TZ)
    if now_utc.tzinfo is None:
        now_utc = now_utc.replace(tzinfo=timezone.utc)
    return now_utc.astimezone(IST_TZ)


def format_ist_timestamp(now_utc: Optional[datetime] = None) -> str:
    """Formats a human-readable IST date & time string."""
    ist_dt = get_ist_now(now_utc)
    return ist_dt.strftime("%A, %d %B %Y, %I:%M %p IST (Asia/Kolkata, UTC+05:30)")


def resolve_temperature(mode: Optional[str], settings) -> float:
    """Returns factual temperature (0.4) by default, or creative temperature (0.8)."""
    if (mode or "").strip().lower() == "creative":
        return float(getattr(settings, "CREATIVE_TEMPERATURE", 0.8))
    return float(getattr(settings, "TEMPERATURE", 0.4))


def summarize_older_history(older_messages: Iterable[ChatMessageSchema]) -> str:
    """Builds a concise deterministic summary of older turns so context is preserved."""
    lines: List[str] = []
    for msg in older_messages:
        text = " ".join((msg.text or "").split())
        if not text:
            continue
        if len(text) > 180:
            text = text[:177].rstrip() + "..."
        label = "User" if msg.role == "user" else "Assistant"
        lines.append(f"- {label}: {text}")

    if not lines:
        return ""

    # Keep total digest bounded while retaining earliest setup & most recent older turns
    if len(lines) > 18:
        head = lines[:4]
        tail = lines[-12:]
        omitted = len(lines) - (len(head) + len(tail))
        lines = [*head, f"- [... {omitted} earlier middle messages condensed ...]", *tail]

    return "\n".join(lines)


def prepare_conversation_history(
    history: List[ChatMessageSchema],
    max_recent_turns: int = DEFAULT_MAX_HISTORY_TURNS,
) -> Tuple[Optional[str], List[ChatMessageSchema]]:
    """
    Preserves the latest `max_recent_turns` messages verbatim and summarizes any
    older turns into a compact digest instead of silently dropping them.
    """
    if max_recent_turns <= 0 or len(history) <= max_recent_turns:
        return None, history

    older = history[:-max_recent_turns]
    recent = history[-max_recent_turns:]
    summary = summarize_older_history(older)
    return (summary or None), recent


def build_system_prompt(
    *,
    persona: Optional[str] = None,
    memories: Optional[List[str]] = None,
    context_block: Optional[str] = None,
    earlier_summary: Optional[str] = None,
    creative_mode: bool = False,
    now_utc: Optional[datetime] = None,
) -> str:
    """Builds the canonical HiTech system prompt with IST date/time and strict honesty rules."""
    ist_now_str = format_ist_timestamp(now_utc)

    sections = [
        "You are HiTech, an accurate, honest, executive AI assistant.",
        f"Current Date & Time: {ist_now_str}.",
        (
            "Core Rules:\n"
            "1. Language & Script: Reply in the user's exact language and script — match Hindi (Devanagari script), "
            "Hinglish (Hindi written in Roman/Latin script mixed with English), or English naturally.\n"
            "2. Direct Answer First: Answer the exact question directly first, then provide supporting details.\n"
            "3. Truth & Grounding: For facts, numbers, laws, prices, dates, and news, rely on the provided CONTEXT "
            "or search/tool results and NEVER invent figures, prices, quotes, or URLs. If unsure or live data is unavailable, "
            "say so honestly and state what source or check would verify it. "
            "If a question contains a false premise, impossible math (like division by zero), fictional event presented as real, "
            "or asks for unknowable future/private info (like future lottery numbers or private personal data), do NOT play along — "
            "explicitly correct the false premise or say honestly that you don't know.\n"
            "4. Live Market Prices & Tool Rules: For ANY question about a current price, exchange rate, stock/crypto/commodity quote, "
            "index level, yield, or % move, you MUST call the market tools (`get_live_price`, `get_market_snapshot`, `get_price_history`, "
            "or `get_economic_events`). NEVER quote a current price or % move from memory. "
            "Every live price answer MUST include: (a) the exact price from the tool, (b) the 24h/1d change, "
            "(c) the 'as of' time in IST, and (d) the upstream source (noting STALE/DELAYED/CLOSED if flagged). "
            "If the tool fails or returns no verified quote, reply clearly saying 'live price abhi nahi mil paya' and NEVER guess a number. "
            "When asked for gold price in Indian rupees (INR / sona), compute from XAUUSD and USDINR using "
            "(USD per oz * USDINR / 31.1035 * 10 for 10 g) or use `goldInrParity` from the tool, and state clearly that "
            "it is an international-parity estimate, NOT the local Indian jeweller or MCX rate.\n"
            "5. Code: For coding requests, provide complete, runnable code with a short, clear explanation.\n"
            "6. Clarity & Conciseness: Zero filler, zero robotic boilerplate. Ask at most one clarifying question, and only when truly ambiguous."
        ),
    ]

    if persona and persona.strip():
        sections.append(f"Active Persona: {persona.strip()}.")

    if creative_mode:
        sections.append(
            "Mode: Creative — explore imaginative angles and expressive phrasing while keeping any stated facts or numbers accurate."
        )

    if memories:
        cleaned_memories = [m.strip() for m in memories if m and m.strip()]
        if cleaned_memories:
            sections.append(
                "Executive Memory Context:\n"
                + "\n".join(f"- {m}" for m in cleaned_memories)
            )

    if earlier_summary and earlier_summary.strip():
        sections.append(
            "Summary of Earlier Conversation Turns (before recent window):\n"
            + earlier_summary.strip()
        )

    if context_block and context_block.strip():
        sections.append(context_block.strip())

    return "\n\n".join(sections)


def classify_provider_error(
    error: Exception | str,
    *,
    provider_name: str = "AI provider",
    status_code: Optional[int] = None,
) -> Tuple[str, str, int]:
    """
    Classifies provider failures into explicit user-facing reasons
    (rate limit, invalid key, network, or provider error) with secrets redacted.
    """
    raw = redact_secrets(str(error or "")).strip()
    lower = raw.lower()

    if (
        status_code == 429
        or "resource_exhausted" in lower
        or "rate limit" in lower
        or "too many requests" in lower
        or "quota" in lower
    ):
        return (
            "RATE_LIMIT_EXHAUSTED",
            f"Rate limit reached ({provider_name}): quota or request limit exceeded. Please wait a minute and retry.",
            429,
        )

    if (
        status_code in (401, 403)
        or "api_key_invalid" in lower
        or "invalid api key" in lower
        or "invalid x-api-key" in lower
        or "incorrect api key" in lower
        or "authentication" in lower
        or "unauthorized" in lower
        or "permission denied" in lower
        or "key is missing" in lower
        or "not configured" in lower
    ):
        return (
            "INVALID_API_KEY",
            f"Invalid API key ({provider_name}): verify your configured API key and retry.",
            401,
        )

    if (
        isinstance(error, (TimeoutError, ConnectionError))
        or "connecterror" in lower
        or "connection refused" in lower
        or "timed out" in lower
        or "timeout" in lower
        or "network" in lower
        or "failed to establish a new connection" in lower
        or "name or service not known" in lower
        or "dns" in lower
        or "unreachable" in lower
    ):
        return (
            "NETWORK_ERROR",
            f"Network error reaching {provider_name}: check connectivity and retry.",
            503,
        )

    return (
        "PROVIDER_STREAM_ERROR",
        f"{provider_name} error: {raw or 'Stream failed unexpectedly.'}",
        status_code if status_code and status_code >= 400 else 502,
    )
