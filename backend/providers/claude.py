"""
================================================================================
HiTech Anthropic Claude Provider Stub & Upgrade Module
================================================================================
This file is the single-file upgrade point for adding Anthropic's paid Claude API
(e.g., Claude 3.5 Sonnet / Claude 3 Haiku).

How to Activate:
----------------
1. Set the environment variable in .env:
     LLM_PROVIDER=claude
     ANTHROPIC_API_KEY=sk-ant-api03-...
     CLAUDE_MODEL=claude-3-5-sonnet-20241022
2. Restart the FastAPI backend server.
3. Zero changes are needed in the Flutter client UI!

See docs/ADD_CLAUDE_PROVIDER.md for comprehensive setup and spend limit guides.
================================================================================
"""

import json
import logging
from typing import AsyncIterator, List, Optional
import httpx

from backend.config import get_settings
from backend.models import ChatMessageSchema
from backend.providers.base import LlmProvider, LlmProviderError
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.claude")


class ClaudeProvider(LlmProvider):
    """
    Anthropic Claude Provider implementing the LlmProvider contract.
    Connects to https://api.anthropic.com/v1/messages with streaming delta events.
    """

    def __init__(self, api_key: Optional[str] = None, model: Optional[str] = None):
        self.settings = get_settings()
        self.api_key = api_key or self.settings.get_sanitized_anthropic_key()
        self.model = model or self.settings.CLAUDE_MODEL

    def _build_system_prompt(
        self, persona: Optional[str] = None, memories: Optional[List[str]] = None
    ) -> str:
        prompt = (
            "You are HiTech, a sovereign executive AI assistant. "
            "Adopt an authoritative, structured, and bottom-line-up-front (BLUF) presentation style."
        )
        if persona:
            prompt += f" Persona: {persona}."
        if memories and len(memories) > 0:
            prompt += "\nExecutive Memory Injections:\n" + "\n".join(f"- {m}" for m in memories)
        return prompt

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
    ) -> AsyncIterator[str]:
        if not self.api_key:
            raise LlmProviderError(
                "ANTHROPIC_API_KEY is not configured on the backend proxy server. "
                "See docs/ADD_CLAUDE_PROVIDER.md to activate.",
                code="CLAUDE_KEY_MISSING",
                status_code=500,
            )

        url = "https://api.anthropic.com/v1/messages"
        headers = {
            "x-api-key": self.api_key,
            "anthropic-version": "2023-06-01",
            "content-type": "application/json",
        }

        messages = []
        for msg in history:
            role = "user" if msg.role == "user" else "assistant"
            messages.append({"role": role, "content": msg.text})

        payload = {
            "model": self.model,
            "max_tokens": self.settings.MAX_OUTPUT_TOKENS,
            "system": self._build_system_prompt(persona, memories),
            "messages": messages,
            "stream": True,
        }

        async with httpx.AsyncClient(timeout=self.settings.REQUEST_TIMEOUT_SECONDS) as client:
            try:
                async with client.stream("POST", url, headers=headers, json=payload) as response:
                    if response.status_code != 200:
                        err_text = await response.aread()
                        raise LlmProviderError(
                            f"Claude API Error ({response.status_code}): {err_text.decode('utf-8', 'ignore')}",
                            code="CLAUDE_API_ERROR",
                            status_code=response.status_code,
                        )

                    async for line in response.aiter_lines():
                        if not line or not line.startswith("data: "):
                            continue
                        data_str = line[6:].strip()
                        if data_str == "[DONE]":
                            break
                        try:
                            data = json.loads(data_str)
                            event_type = data.get("type")
                            if event_type == "content_block_delta":
                                delta = data.get("delta", {})
                                if delta.get("type") == "text_delta":
                                    yield delta.get("text", "")
                        except json.JSONDecodeError:
                            continue

            except Exception as e:
                safe_err = redact_secrets(str(e))
                logger.error(f"[ClaudeProvider] Streaming error: {safe_err}")
                raise LlmProviderError(f"Claude streaming failure: {safe_err}")

    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        first_user = next((m for m in history if m.role == "user"), history[0])
        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."
