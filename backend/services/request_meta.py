from contextvars import ContextVar, Token
from typing import Any, Dict, Optional

_REPLY_META_CTX: ContextVar[Optional[Dict[str, Any]]] = ContextVar(
    "hitech_reply_meta",
    default=None,
)


def set_request_meta_collector(
    collector: Dict[str, Any],
) -> Token[Optional[Dict[str, Any]]]:
    """Attaches a per-request reply metadata dict to the current async context."""
    return _REPLY_META_CTX.set(collector)


def reset_request_meta_collector(
    token: Token[Optional[Dict[str, Any]]],
) -> None:
    """Restores the per-request metadata context variable."""
    _REPLY_META_CTX.reset(token)


def record_request_meta(
    *,
    model: str,
    provider: str,
    live_search: bool = False,
    offline: bool = False,
) -> None:
    """Populates reply metadata for the active SSE stream if a collector is attached."""
    collector = _REPLY_META_CTX.get()
    if collector is None:
        return
    collector.clear()
    collector.update(
        {
            "model": model,
            "provider": provider,
            "live_search": bool(live_search),
            "offline": bool(offline),
        }
    )
