"""
Daily Google Search grounding quota tracker (resets each IST calendar day).

When the configured `GROUNDING_DAILY_LIMIT` is reached, `FRESH` queries fall back
to answering without live web search and clearly prepend:
`'live search limit reached, this answer may be outdated'`.
"""

from threading import Lock
from typing import Optional

from backend.prompts.system import get_ist_now

LIMIT_REACHED_NOTICE = "live search limit reached, this answer may be outdated"

_LOCK = Lock()
_USAGE_DATE: str = ""
_USAGE_COUNT: int = 0


def _today_ist() -> str:
    return get_ist_now().date().isoformat()


def check_and_consume_grounding_quota(limit: int) -> tuple[bool, int, int]:
    """
    Checks if another grounded search request is permitted today (IST).
    If permitted, increments the daily counter and returns `(True, count, limit)`.
    If at or over `limit`, returns `(False, count, limit)` without incrementing.
    """
    global _USAGE_DATE, _USAGE_COUNT
    safe_limit = max(0, int(limit))
    today = _today_ist()

    with _LOCK:
        if _USAGE_DATE != today:
            _USAGE_DATE = today
            _USAGE_COUNT = 0

        if _USAGE_COUNT >= safe_limit:
            return False, _USAGE_COUNT, safe_limit

        _USAGE_COUNT += 1
        return True, _USAGE_COUNT, safe_limit


def get_grounding_usage(limit: Optional[int] = None) -> dict[str, int | str]:
    """Returns current IST date and consumed grounded-search request count."""
    global _USAGE_DATE, _USAGE_COUNT
    today = _today_ist()
    with _LOCK:
        if _USAGE_DATE != today:
            _USAGE_DATE = today
            _USAGE_COUNT = 0
        payload: dict[str, int | str] = {
            "date": _USAGE_DATE,
            "count": _USAGE_COUNT,
        }
        if limit is not None:
            payload["limit"] = max(0, int(limit))
        return payload


def reset_grounding_quota(*, count: int = 0, date_str: Optional[str] = None) -> None:
    """Resets daily grounding usage counters (primarily for tests)."""
    global _USAGE_DATE, _USAGE_COUNT
    with _LOCK:
        _USAGE_DATE = date_str if date_str is not None else _today_ist()
        _USAGE_COUNT = max(0, int(count))
