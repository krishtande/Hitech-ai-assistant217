import logging
import os
import secrets
from functools import lru_cache
from typing import Optional
from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


from pathlib import Path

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


class Settings(BaseSettings):
    """Configuration settings for HiTech Sovereign Backend Proxy."""

    # Server Networking
    PORT: int = 8000
    HOST: str = "0.0.0.0"

    # Active LLM Provider ("gemini" | "ollama" | "claude")
    LLM_PROVIDER: str = "gemini"

    # Google Gemini Configuration
    GEMINI_API_KEY: Optional[str] = None
    CHAT_MODEL: str = "gemini-2.5-flash"
    TITLE_MODEL: str = "gemini-2.5-flash"
    TEMPERATURE: float = 0.7
    MAX_OUTPUT_TOKENS: int = 2048
    REQUEST_TIMEOUT_SECONDS: int = 30

    # Local Ollama Configuration
    OLLAMA_ENDPOINT: str = "http://localhost:11434"
    OLLAMA_MODEL: str = "llama3.2"

    # Anthropic Claude Configuration (Reserved for future paid integration)
    ANTHROPIC_API_KEY: Optional[str] = None
    CLAUDE_MODEL: str = "claude-3-5-sonnet-20241022"

    # Whisper Audio Transcription Configuration
    WHISPER_MODEL: str = "small"

    # Authentication & Security
    JWT_SECRET: str = ""
    DEVICE_TOKEN_EXPIRY_MINUTES: int = 60

    # Rate Limiting
    RATE_LIMIT_PER_MINUTE: int = 15
    CONCURRENCY_LIMIT: int = 2

    # Allowed Origins for CORS (loopback + private LAN; override via ALLOWED_ORIGIN_REGEX if needed)
    ALLOWED_ORIGINS: list[str] = [
        "http://localhost",
        "http://localhost:8080",
        "http://127.0.0.1",
        "http://127.0.0.1:8080",
    ]
    ALLOWED_ORIGIN_REGEX: str = (
        r"^https?://(localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+)(:\d+)?$"
    )

    # Image Studio Generation & Editing Configuration
    IMAGE_PROVIDER: str = "aihorde"  # "gemini" | "cloudflare" | "aihorde" | "pollinations" | "huggingface" | "mock"
    IMAGE_PROVIDER_FALLBACK_ORDER: str = "gemini,cloudflare,aihorde,pollinations,mock"
    CLOUDFLARE_ACCOUNT_ID: Optional[str] = None
    CLOUDFLARE_API_TOKEN: Optional[str] = None
    HUGGINGFACE_API_KEY: Optional[str] = None
    IMAGE_DAILY_QUOTA: int = 50

    model_config = SettingsConfigDict(
        env_file=str(_ENV_FILE_CANDIDATE) if _ENV_FILE_CANDIDATE.exists() else ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @model_validator(mode="after")
    def _ensure_strong_jwt_secret(self) -> "Settings":
        candidate = (self.JWT_SECRET or "").strip()
        if candidate in _WEAK_JWT_DEFAULTS or len(candidate) < 16:
            _logger.warning(
                "Using ephemeral random JWT_SECRET for this process; set a strong >=16-char JWT_SECRET in backend/.env."
            )
            self.JWT_SECRET = _PROCESS_EPHEMERAL_JWT_SECRET
        return self

    def get_sanitized_gemini_key(self) -> Optional[str]:
        """Returns valid GEMINI_API_KEY or None if placeholder or empty."""
        if not self.GEMINI_API_KEY:
            return None
        key = self.GEMINI_API_KEY.strip()
        if not key or key.startswith("your_") or "api_key_here" in key:
            return None
        return key

    def get_sanitized_cloudflare_token(self) -> Optional[str]:
        """Returns valid CLOUDFLARE_API_TOKEN or None if placeholder or empty."""
        if not self.CLOUDFLARE_API_TOKEN:
            return None
        tok = self.CLOUDFLARE_API_TOKEN.strip()
        if not tok or tok.startswith("your_") or "api_token_here" in tok:
            return None
        return tok

    def get_sanitized_huggingface_key(self) -> Optional[str]:
        """Returns valid HUGGINGFACE_API_KEY or None if placeholder or empty."""
        if not self.HUGGINGFACE_API_KEY:
            return None
        key = self.HUGGINGFACE_API_KEY.strip()
        if not key or key.startswith("your_") or "api_key_here" in key:
            return None
        return key


@lru_cache()
def get_settings() -> Settings:
    """Return cached instance of application settings."""
    return Settings()


def reload_settings() -> Settings:
    """Invalidate settings cache and return freshly loaded instance."""
    get_settings.cache_clear()
    return get_settings()
