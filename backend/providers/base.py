from abc import ABC, abstractmethod
from typing import AsyncIterator, List, Optional
from backend.models import ChatMessageSchema


class LlmProviderError(Exception):
    """Base exception for LLM provider execution failures."""
    def __init__(self, message: str, code: str = "PROVIDER_ERROR", status_code: int = 502):
        super().__init__(message)
        self.message = message
        self.code = code
        self.status_code = status_code


class LlmRateLimitError(LlmProviderError):
    """Raised when upstream LLM reports HTTP 429 / RESOURCE_EXHAUSTED."""
    def __init__(self, message: str = "HiTech is resting, try again in a minute", retry_after: int = 60):
        super().__init__(message=message, code="RATE_LIMIT_EXHAUSTED", status_code=429)
        self.retry_after = retry_after


class LlmProvider(ABC):
    """Abstract sovereign provider interface for LLM operations."""

    @abstractmethod
    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
        mode: str = "factual",
    ) -> AsyncIterator[str]:
        """
        Streams response tokens as string chunks.
        Injects persona style hints and memory snippets into the system instruction.
        """
        pass

    @abstractmethod
    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        """
        Generates a concise 3-5 word executive summary title for the conversation thread.
        """
        pass

    async def generate_followups(
        self,
        history: List[ChatMessageSchema],
        language: Optional[str] = None,
    ) -> List[str]:
        """
        Generates 3 concise follow-up questions in the user's language using a lightweight model.
        """
        return []
