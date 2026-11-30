import logging
import re
from typing import Iterable

_KEY_QUERY_RE = re.compile(
    r"([?&](?:key|api_key|apikey|token|prompt|instruction)=)[^&\s\"]+",
    re.IGNORECASE,
)
_BEARER_RE = re.compile(r"\bBearer\s+[^\s\"',}]+", re.IGNORECASE)
_HEADER_SECRET_RE = re.compile(
    r"((?:x-goog-api-key|x-api-key|authorization)\s*[:=]\s*)[^\s\"',}]+",
    re.IGNORECASE,
)
_GOOGLE_KEY_RE = re.compile(r"\bAIza[0-9A-Za-z\-_]{12,}")
_SK_KEY_RE = re.compile(r"\bsk-[A-Za-z0-9\-_]{12,}")
_HF_KEY_RE = re.compile(r"\bhf_[A-Za-z0-9]{12,}")
_INSTALLED_FILTER = None


def redact_secrets(raw: str) -> str:
    """Masks API keys, auth headers, and sensitive query values in logs/errors."""
    if not raw:
        return raw
    masked = _KEY_QUERY_RE.sub(r"\1[REDACTED]", raw)
    masked = _BEARER_RE.sub("Bearer [REDACTED]", masked)
    masked = _HEADER_SECRET_RE.sub(r"\1[REDACTED]", masked)
    masked = _GOOGLE_KEY_RE.sub("AIza[REDACTED]", masked)
    masked = _SK_KEY_RE.sub("sk-[REDACTED]", masked)
    masked = _HF_KEY_RE.sub("hf_[REDACTED]", masked)
    return masked


class RedactingLogFilter(logging.Filter):
    """Logging filter that scrubs API keys and query parameters before emitting records."""

    def filter(self, record: logging.LogRecord) -> bool:
        try:
            rendered = record.getMessage()
            redacted = redact_secrets(rendered)
            if redacted != rendered:
                record.msg = redacted
                record.args = ()
        except Exception:
            pass
        return True


def install_log_redaction(extra_loggers: Iterable[str] = ()) -> None:
    """Attaches RedactingLogFilter idempotently to root handlers and server loggers."""
    global _INSTALLED_FILTER
    if _INSTALLED_FILTER is None:
        _INSTALLED_FILTER = RedactingLogFilter()

    target_names = ("", "uvicorn", "uvicorn.access", "uvicorn.error", "httpx", *extra_loggers)
    for name in target_names:
        target_logger = logging.getLogger(name)
        if _INSTALLED_FILTER not in target_logger.filters:
            target_logger.addFilter(_INSTALLED_FILTER)
        for handler in target_logger.handlers:
            if _INSTALLED_FILTER not in handler.filters:
                handler.addFilter(_INSTALLED_FILTER)
