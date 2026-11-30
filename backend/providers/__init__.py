from backend.config import get_settings
from backend.providers.base import LlmProvider, LlmProviderError, LlmRateLimitError
from backend.providers.gemini import GeminiProvider
from backend.providers.ollama import OllamaProvider
from backend.providers.claude import ClaudeProvider


def get_llm_provider() -> LlmProvider:
    """Factory returning the active LlmProvider based on the LLM_PROVIDER configuration."""
    settings = get_settings()
    provider_type = (settings.LLM_PROVIDER or "gemini").lower().strip()

    if provider_type == "gemini":
        return GeminiProvider()
    elif provider_type == "ollama":
        return OllamaProvider()
    elif provider_type == "claude":
        return ClaudeProvider()
    else:
        raise LlmProviderError(
            f"Unsupported LLM_PROVIDER '{provider_type}'. Must be 'gemini', 'ollama', or 'claude'.",
            code="UNSUPPORTED_PROVIDER",
            status_code=500,
        )


__all__ = [
    "LlmProvider",
    "LlmProviderError",
    "LlmRateLimitError",
    "GeminiProvider",
    "OllamaProvider",
    "ClaudeProvider",
    "get_llm_provider",
]
