import logging
import os
import secrets
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Any, Optional

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict

_logger = logging.getLogger("hitech.config")
_BACKEND_DIR = Path(__file__).resolve().parent
_ROOT_DIR = _BACKEND_DIR.parent
_ENV_FILE_CANDIDATE = _BACKEND_DIR / ".env" if (_BACKEND_DIR / ".env").exists() else (_ROOT_DIR / ".env")
_PROCESS_EPHEMERAL_JWT_SECRET = secrets.token_urlsafe(32)
_WEAK_JWT_DEFAULTS = {
    "",
    "hitech_sovereign_proxy_jwt_secret_change_me",
    "your_random_jwt_secret_here",
    "change_me",
}
_DEV_DEFAULT_ORIGINS = [
    "http://localhost",
    "http://localhost:8080",
    "http://127.0.0.1",
    "http://127.0.0.1:8080",
]
_PROD_DEFAULT_ORIGINS = [
    "https://krishtande.github.io",
]
_DEV_DEFAULT_ORIGIN_REGEX = (
    r"^https?://(localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+)(:\d+)?$"
)


def _sanitize_secret(value: Optional[str]) -> Optional[str]:
    """Returns stripped non-placeholder secret value or None if unset/placeholder."""
    if not value:
        return None
    cleaned = value.strip()
    if (
        not cleaned
        or cleaned.startswith("your_")
        or "api_key_here" in cleaned
        or "api_token_here" in cleaned
        or "account_id_here" in cleaned
        or "_key_here" in cleaned
    ):
        return None
    return cleaned


def _strip_wildcard_origins(origins: list[str]) -> list[str]:
    filtered: list[str] = []
    removed_wildcard = False
    for origin in origins:
        cleaned = origin.strip().rstrip("/")
        if not cleaned:
            continue
        if cleaned == "*" or "://*." in cleaned and cleaned.endswith("*"):
            removed_wildcard = True
            continue
        if cleaned not in filtered:
            filtered.append(cleaned)
    if removed_wildcard:
        _logger.warning("Wildcard '*' removed from ALLOWED_ORIGINS; explicit origins are required.")
    return filtered


class Settings(BaseSettings):
    """Configuration settings for HiTech Sovereign Backend Proxy."""

    # Runtime environment ("development" | "production")
    ENVIRONMENT: str = "development"

    # Server Networking
    PORT: int = 8000
    HOST: str = "0.0.0.0"

    # Active LLM Provider ("gemini" | "ollama" | "claude")
    LLM_PROVIDER: str = "gemini"

    # Google Gemini Configuration
    GEMINI_API_KEY: Optional[str] = None
    CHAT_MODEL: str = "gemini-3.8-flash"
    TITLE_MODEL: str = "gemini-3.5-flash-lite"
    CHAT_MODEL_FALLBACKS: Annotated[list[str], NoDecode] = [
        "gemini-3.6-flash",
        "gemini-3.5-flash-lite",
        "gemini-2.5-flash-lite",
    ]
    SEARCH_MODEL: str = "gemini-2.5-flash-lite"
    GROUNDING_PAID: bool = False
    GROUNDING_DAILY_LIMIT: int = 500
    TEMPERATURE: float = 0.4
    CREATIVE_TEMPERATURE: float = 0.8
    MAX_OUTPUT_TOKENS: int = 4096
    MAX_HISTORY_TURNS: int = 30
    REQUEST_TIMEOUT_SECONDS: int = 30

    # Local Ollama Configuration
    OLLAMA_ENDPOINT: str = "http://localhost:11434"
    OLLAMA_MODEL: str = "llama3.2"

    # Anthropic Claude Configuration (verified against platform.claude.com/docs/en/models/overview)
    ANTHROPIC_API_KEY: Optional[str] = None
    CLAUDE_MODEL: str = "claude-sonnet-5-5"

    # Whisper Audio Transcription Configuration
    WHISPER_MODEL: str = "small"

    # Authentication & Security
    JWT_SECRET: str = ""
    DEVICE_TOKEN_EXPIRY_MINUTES: int = 60

    # Rate Limiting (per-device and per-IP)
    RATE_LIMIT_PER_MINUTE: int = 15
    AI_RATE_LIMIT_PER_MINUTE: Optional[int] = None
    IMAGE_RATE_LIMIT_PER_MINUTE: int = 5
    AUTH_RATE_LIMIT_PER_MINUTE: int = 10
    CONCURRENCY_LIMIT: int = 2

    # Request Payload Size Limits
    MAX_JSON_BODY_BYTES: int = 1 * 1024 * 1024
    MAX_MEDIA_BODY_BYTES: int = 10 * 1024 * 1024

    # Allowed Origins for CORS (comma-separated string or JSON list; wildcard '*' is rejected)
    ALLOWED_ORIGINS: Annotated[list[str], NoDecode] = list(_DEV_DEFAULT_ORIGINS)
    ALLOWED_ORIGIN_REGEX: Optional[str] = None

    # Image Studio Generation & Editing Configuration
    # Fallback order puts zero-key AI Horde last and never default.
    IMAGE_PROVIDER: str = "gemini"
    IMAGE_PROVIDER_FALLBACK_ORDER: str = "gemini,cloudflare,pollinations,aihorde"
    # Default fast Gemini native image model; higher quality option: gemini-3.1-flash-image
    GEMINI_IMAGE_MODEL: str = "gemini-3.1-flash-lite-image"
    CLOUDFLARE_ACCOUNT_ID: Optional[str] = None
    CLOUDFLARE_API_TOKEN: Optional[str] = None
    CLOUDFLARE_NEURON_DAILY_LIMIT: int = 10000
    HUGGINGFACE_API_KEY: Optional[str] = None
    IMAGE_PROVIDER_TIMEOUT_SECONDS: float = 40.0
    IMAGE_DAILY_QUOTA: int = 50

    # Executive Briefing RSS Signals Configuration
    SIGNALS_FEEDS_CONFIG: str = str(_BACKEND_DIR / "signals_feeds.json")
    SIGNALS_CACHE_TTL_SECONDS: int = 720  # 12 minutes (within 10-15 min window)
    SIGNALS_FETCH_TIMEOUT_SECONDS: float = 8.0

    # Economic Calendar & Optional FRED Actuals Configuration
    FRED_API_KEY: Optional[str] = None
    ECONOMIC_CALENDAR_NEXT_WEEK_URL: Optional[str] = None
    ECONOMIC_CALENDAR_CACHE_TTL_SECONDS: int = 900      # 15 minutes
    ECONOMIC_CALENDAR_STALE_TTL_SECONDS: int = 21600    # 6 hours
    ECONOMIC_CALENDAR_TIMEOUT_SECONDS: float = 8.0

    # Live Market Data Provider Keys & Controls
    COINGECKO_DEMO_KEY: Optional[str] = None
    TWELVEDATA_KEY: Optional[str] = None
    FINNHUB_KEY: Optional[str] = None
    LIVE_DATA_CRYPTO_TTL_SECONDS: float = 5.0
    LIVE_DATA_MARKET_TTL_SECONDS: float = 15.0
    LIVE_DATA_STALE_AGE_SECONDS: float = 60.0
    LIVE_DATA_POLLER_INTERVAL_SECONDS: float = 12.0

    model_config = SettingsConfigDict(
        env_file=str(_ENV_FILE_CANDIDATE) if _ENV_FILE_CANDIDATE.exists() else ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def is_production(self) -> bool:
        return (
            self.ENVIRONMENT.strip().lower() == "production"
            or bool(os.environ.get("RENDER"))
        )

    @property
    def effective_ai_rate_limit(self) -> int:
        val = self.AI_RATE_LIMIT_PER_MINUTE
        return max(1, val if val is not None else self.RATE_LIMIT_PER_MINUTE)

    @property
    def effective_image_rate_limit(self) -> int:
        return max(1, self.IMAGE_RATE_LIMIT_PER_MINUTE)

    @property
    def effective_auth_rate_limit(self) -> int:
        return max(1, self.AUTH_RATE_LIMIT_PER_MINUTE)

    @field_validator("CHAT_MODEL_FALLBACKS", mode="before")
    @classmethod
    def _parse_chat_model_fallbacks(cls, value: Any) -> list[str]:
        if value is None:
            return []
        if isinstance(value, str):
            raw = value.strip()
            if not raw:
                return []
            if raw.startswith("["):
                import json
                try:
                    parsed = json.loads(raw)
                    if isinstance(parsed, list):
                        return [str(m).strip() for m in parsed if str(m).strip()]
                except Exception:
                    pass
            return [m.strip() for m in raw.split(",") if m.strip()]
        if isinstance(value, (list, tuple, set)):
            return [str(m).strip() for m in value if str(m).strip()]
        return []

    @field_validator("ALLOWED_ORIGINS", mode="before")
    @classmethod
    def _parse_allowed_origins(cls, value: Any) -> list[str]:
        if value is None:
            return []
        if isinstance(value, str):
            raw = value.strip()
            if not raw:
                return []
            if raw.startswith("["):
                import json
                try:
                    parsed = json.loads(raw)
                    if isinstance(parsed, list):
                        return _strip_wildcard_origins([str(item) for item in parsed])
                except Exception:
                    pass
            return _strip_wildcard_origins(raw.split(","))
        if isinstance(value, (list, tuple, set)):
            return _strip_wildcard_origins([str(item) for item in value])
        return []

    @model_validator(mode="after")
    def _finalize_security_settings(self) -> "Settings":
        # 1. Strong JWT secret without crashing if omitted
        candidate = (self.JWT_SECRET or "").strip()
        if candidate in _WEAK_JWT_DEFAULTS or len(candidate) < 16:
            _logger.warning(
                "Using ephemeral random JWT_SECRET for this process; set a >=16-char JWT_SECRET env var in production."
            )
            self.JWT_SECRET = _PROCESS_EPHEMERAL_JWT_SECRET

        # 2. CORS hardening: never leave wildcard '*', omit dev regex in production unless explicit
        self.ALLOWED_ORIGINS = _strip_wildcard_origins(self.ALLOWED_ORIGINS)
        if not self.ALLOWED_ORIGINS and "ALLOWED_ORIGINS" not in self.model_fields_set:
            self.ALLOWED_ORIGINS = list(_PROD_DEFAULT_ORIGINS if self.is_production else _DEV_DEFAULT_ORIGINS)

        if self.ALLOWED_ORIGIN_REGEX is None:
            self.ALLOWED_ORIGIN_REGEX = None if self.is_production else _DEV_DEFAULT_ORIGIN_REGEX
        else:
            regex_val = self.ALLOWED_ORIGIN_REGEX.strip()
            if not regex_val or regex_val in {"*", ".*", "^.*$", "^.*"}:
                if regex_val:
                    _logger.warning("Ignoring wildcard ALLOWED_ORIGIN_REGEX.")
                self.ALLOWED_ORIGIN_REGEX = None
            else:
                self.ALLOWED_ORIGIN_REGEX = regex_val

        return self

    def get_sanitized_gemini_key(self) -> Optional[str]:
        """Returns valid GEMINI_API_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.GEMINI_API_KEY)

    def get_sanitized_anthropic_key(self) -> Optional[str]:
        """Returns valid ANTHROPIC_API_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.ANTHROPIC_API_KEY)

    def get_sanitized_cloudflare_account_id(self) -> Optional[str]:
        """Returns valid CLOUDFLARE_ACCOUNT_ID or None if placeholder or empty."""
        return _sanitize_secret(self.CLOUDFLARE_ACCOUNT_ID)

    def get_sanitized_cloudflare_token(self) -> Optional[str]:
        """Returns valid CLOUDFLARE_API_TOKEN or None if placeholder or empty."""
        return _sanitize_secret(self.CLOUDFLARE_API_TOKEN)

    def get_sanitized_huggingface_key(self) -> Optional[str]:
        """Returns valid HUGGINGFACE_API_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.HUGGINGFACE_API_KEY)

    def get_sanitized_fred_key(self) -> Optional[str]:
        """Returns valid FRED_API_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.FRED_API_KEY)

    def get_sanitized_coingecko_key(self) -> Optional[str]:
        """Returns valid COINGECKO_DEMO_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.COINGECKO_DEMO_KEY)

    def get_sanitized_twelvedata_key(self) -> Optional[str]:
        """Returns valid TWELVEDATA_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.TWELVEDATA_KEY)

    def get_sanitized_finnhub_key(self) -> Optional[str]:
        """Returns valid FINNHUB_KEY or None if placeholder or empty."""
        return _sanitize_secret(self.FINNHUB_KEY)


@lru_cache()
def get_settings() -> Settings:
    """Return cached instance of application settings."""
    return Settings()


def reload_settings() -> Settings:
    """Invalidate settings cache and return freshly loaded instance."""
    get_settings.cache_clear()
    return get_settings()
