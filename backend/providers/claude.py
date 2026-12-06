"""
HiTech Anthropic Claude Provider.

Uses the verified CLAUDE_MODEL, shared system prompt with IST time injection,
30-turn conversation windowing + summary, temperature 0.4/0.8, 4096 max tokens,
and real LLM title generation.
"""

import json
import logging
from typing import AsyncIterator, List, Optional
import httpx

from backend.config import get_settings
from backend.models import ChatMessageSchema
from backend.prompts.system import (
    build_system_prompt,
    classify_provider_error,
    prepare_conversation_history,
    resolve_temperature,
)
from backend.providers.base import LlmProvider, LlmProviderError, LlmRateLimitError
from backend.services.followups import (
    build_followups_prompt,
    ensure_three_followups,
    fallback_followups,
    parse_followups_response,
)
from backend.services.market_snapshot import build_market_context_block
from backend.services.request_meta import record_request_meta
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
        self,
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
        *,
        context_block: Optional[str] = None,
        earlier_summary: Optional[str] = None,
        creative_mode: bool = False,
    ) -> str:
        return build_system_prompt(
            persona=persona,
            memories=memories,
            context_block=context_block,
            earlier_summary=earlier_summary,
            creative_mode=creative_mode,
        )

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
        mode: str = "factual",
    ) -> AsyncIterator[str]:
        if not self.api_key:
            raise LlmProviderError(
                "Invalid API key (Anthropic Claude): ANTHROPIC_API_KEY is missing or not configured on the backend proxy server.",
                code="CLAUDE_KEY_MISSING",
                status_code=401,
            )

        last_user_msg = next((m.text for m in reversed(history) if m.role == "user"), "")
        context_block = await build_market_context_block(last_user_msg)
        earlier_summary, recent_history = prepare_conversation_history(
            history,
            max_recent_turns=self.settings.MAX_HISTORY_TURNS,
        )
        is_creative = (mode or "").strip().lower() == "creative"
        temperature = resolve_temperature(mode, self.settings)

        url = "https://api.anthropic.com/v1/messages"
        headers = {
            "x-api-key": self.api_key,
            "anthropic-version": "2023-06-01",
            "content-type": "application/json",
        }

        messages = [
            {
                "role": "user" if msg.role == "user" else "assistant",
                "content": msg.text,
            }
            for msg in recent_history
        ]

        payload = {
            "model": self.model,
            "max_tokens": self.settings.MAX_OUTPUT_TOKENS,
            "temperature": temperature,
            "system": self._build_system_prompt(
                persona=persona,
                memories=memories,
                context_block=context_block,
                earlier_summary=earlier_summary,
                creative_mode=is_creative,
            ),
            "messages": messages,
            "stream": True,
        }

        async with httpx.AsyncClient(timeout=self.settings.REQUEST_TIMEOUT_SECONDS) as client:
            try:
                async with client.stream("POST", url, headers=headers, json=payload) as response:
                    if response.status_code != 200:
                        err_text = (await response.aread()).decode("utf-8", "ignore")
                        code, reason, http_status = classify_provider_error(
                            err_text or f"HTTP {response.status_code}",
                            provider_name="Anthropic Claude",
                            status_code=response.status_code,
                        )
                        if http_status == 429:
                            raise LlmRateLimitError(reason)
                        raise LlmProviderError(reason, code=code, status_code=http_status)

                    record_request_meta(
                        model=self.model,
                        provider="claude",
                        live_search=False,
                        offline=False,
                    )

                    async for line in response.aiter_lines():
                        if not line or not line.startswith("data: "):
                            continue
                        data_str = line[6:].strip()
                        if data_str == "[DONE]":
                            break
                        try:
                            data = json.loads(data_str)
                            if data.get("type") == "content_block_delta":
                                delta = data.get("delta", {})
                                if delta.get("type") == "text_delta":
                                    text = delta.get("text", "")
                                    if text:
                                        yield text
                        except json.JSONDecodeError:
                            continue

            except (LlmProviderError, LlmRateLimitError):
                raise
            except Exception as e:
                code, reason, http_status = classify_provider_error(e, provider_name="Anthropic Claude")
                logger.error(f"[ClaudeProvider] Streaming error: {redact_secrets(str(e))}")
                if http_status == 429:
                    raise LlmRateLimitError(reason) from e
                raise LlmProviderError(reason, code=code, status_code=http_status) from e

    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        first_user = next((m for m in history if m.role == "user"), history[0])
        if self.api_key:
            try:
                async with httpx.AsyncClient(timeout=10.0) as client:
                    resp = await client.post(
                        "https://api.anthropic.com/v1/messages",
                        headers={
                            "x-api-key": self.api_key,
                            "anthropic-version": "2023-06-01",
                            "content-type": "application/json",
                        },
                        json={
                            "model": self.model,
                            "max_tokens": 30,
                            "temperature": 0.2,
                            "messages": [
                                {
                                    "role": "user",
                                    "content": (
                                        "Generate a concise 3 to 5 word executive title for this topic. "
                                        f"Return ONLY plain title text: '{first_user.text[:250]}'"
                                    ),
                                }
                            ],
                        },
                    )
                    if resp.status_code == 200:
                        blocks = resp.json().get("content") or []
                        raw = (blocks[0].get("text", "") if blocks else "").strip().strip('"').strip("'")
                        if 2 <= len(raw) <= 60:
                            return raw
            except Exception as e:
                logger.warning(f"[ClaudeProvider] Title generation fallback: {redact_secrets(str(e))}")

        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."

    async def generate_followups(
        self,
        history: List[ChatMessageSchema],
        language: Optional[str] = None,
    ) -> List[str]:
        prompt, detected_lang = build_followups_prompt(history, language=language)
        if self.api_key:
            try:
                async with httpx.AsyncClient(timeout=10.0) as client:
                    resp = await client.post(
                        "https://api.anthropic.com/v1/messages",
                        headers={
                            "x-api-key": self.api_key,
                            "anthropic-version": "2023-06-01",
                            "content-type": "application/json",
                        },
                        json={
                            "model": self.model,
                            "max_tokens": 180,
                            "temperature": 0.4,
                            "messages": [{"role": "user", "content": prompt}],
                        },
                    )
                    if resp.status_code == 200:
                        blocks = resp.json().get("content") or []
                        raw = (blocks[0].get("text", "") if blocks else "").strip()
                        parsed = parse_followups_response(raw)
                        if parsed:
                            return ensure_three_followups(parsed, detected_lang)
            except Exception as e:
                logger.warning(f"[ClaudeProvider] Follow-ups fallback: {redact_secrets(str(e))}")
        return fallback_followups(detected_lang)
