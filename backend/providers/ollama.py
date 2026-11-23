import json
import logging
from typing import AsyncIterator, List, Optional
import httpx

from backend.config import get_settings
from backend.models import ChatMessageSchema
from backend.providers.base import LlmProvider, LlmProviderError

logger = logging.getLogger("hitech.ollama")


class OllamaProvider(LlmProvider):
    """
    Local Ollama Provider for 100% on-device, air-gapped sovereign inference.
    Connects to local Ollama daemon at OLLAMA_ENDPOINT (default: http://localhost:11434).
    """

    def __init__(self, endpoint: Optional[str] = None, model: Optional[str] = None):
        self.settings = get_settings()
        self.endpoint = (endpoint or self.settings.OLLAMA_ENDPOINT).rstrip("/")
        self.model = model or self.settings.OLLAMA_MODEL

    def _build_system_prompt(
        self, persona: Optional[str] = None, memories: Optional[List[str]] = None
    ) -> str:
        prompt = (
            "You are HiTech, an ultra-luxury sovereign AI assistant. "
            "Be concise, sharp, and structured with bottom-line-up-front (BLUF) delivery."
        )
        if persona:
            prompt += f" Active Persona: {persona}."
        if memories and len(memories) > 0:
            prompt += "\nExecutive Memory Context:\n" + "\n".join(f"- {m}" for m in memories)
        return prompt

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
    ) -> AsyncIterator[str]:
        url = f"{self.endpoint}/api/chat"
        messages = [{"role": "system", "content": self._build_system_prompt(persona, memories)}]

        for msg in history:
            messages.append({"role": msg.role, "content": msg.text})

        payload = {
            "model": self.model,
            "messages": messages,
            "stream": True,
            "options": {"temperature": self.settings.TEMPERATURE},
        }

        async with httpx.AsyncClient(timeout=self.settings.REQUEST_TIMEOUT_SECONDS) as client:
            try:
                async with client.stream("POST", url, json=payload) as response:
                    if response.status_code != 200:
                        err_text = await response.aread()
                        raise LlmProviderError(
                            f"Ollama server returned HTTP {response.status_code}: {err_text.decode('utf-8', 'ignore')}",
                            code="OLLAMA_ERROR",
                            status_code=response.status_code,
                        )

                    async for line in response.aiter_lines():
                        if not line or not line.strip():
                            continue
                        try:
                            data = json.loads(line)
                            message_obj = data.get("message", {})
                            content = message_obj.get("content", "")
                            if content:
                                yield content
                        except json.JSONDecodeError:
                            continue

            except httpx.ConnectError:
                raise LlmProviderError(
                    f"Cannot reach local Ollama daemon at {self.endpoint}. Ensure 'ollama serve' is running.",
                    code="OLLAMA_UNREACHABLE",
                    status_code=503,
                )
            except Exception as e:
                raise LlmProviderError(f"Ollama streaming failure: {e}")

    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        first_user = next((m for m in history if m.role == "user"), history[0])
        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."
