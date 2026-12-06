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

logger = logging.getLogger("hitech.ollama")


class OllamaProvider(LlmProvider):
    """
    Local Ollama Provider for 100% on-device, air-gapped inference.
    Connects to local Ollama daemon at OLLAMA_ENDPOINT (default: http://localhost:11434).
    """

    def __init__(self, endpoint: Optional[str] = None, model: Optional[str] = None):
        self.settings = get_settings()
        self.endpoint = (endpoint or self.settings.OLLAMA_ENDPOINT).rstrip("/")
        self.model = model or self.settings.OLLAMA_MODEL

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
        last_user_msg = next((m.text for m in reversed(history) if m.role == "user"), "")
        context_block = await build_market_context_block(last_user_msg)
        earlier_summary, recent_history = prepare_conversation_history(
            history,
            max_recent_turns=self.settings.MAX_HISTORY_TURNS,
        )
        is_creative = (mode or "").strip().lower() == "creative"
        temperature = resolve_temperature(mode, self.settings)

        url = f"{self.endpoint}/api/chat"
        messages = [
            {
                "role": "system",
                "content": self._build_system_prompt(
                    persona=persona,
                    memories=memories,
                    context_block=context_block,
                    earlier_summary=earlier_summary,
                    creative_mode=is_creative,
                ),
            }
        ]
        for msg in recent_history:
            messages.append({"role": msg.role, "content": msg.text})

        payload = {
            "model": self.model,
            "messages": messages,
            "stream": True,
            "options": {
                "temperature": temperature,
                "num_predict": self.settings.MAX_OUTPUT_TOKENS,
            },
        }

        async with httpx.AsyncClient(timeout=self.settings.REQUEST_TIMEOUT_SECONDS) as client:
            try:
                async with client.stream("POST", url, json=payload) as response:
                    if response.status_code != 200:
                        err_text = (await response.aread()).decode("utf-8", "ignore")
                        code, reason, http_status = classify_provider_error(
                            err_text or f"HTTP {response.status_code}",
                            provider_name="Local Ollama",
                            status_code=response.status_code,
                        )
                        if http_status == 429:
                            raise LlmRateLimitError(reason)
                        raise LlmProviderError(reason, code=code, status_code=http_status)

                    record_request_meta(
                        model=f"Ollama · {self.model}",
                        provider="ollama",
                        live_search=False,
                        offline=True,
                    )

                    async for line in response.aiter_lines():
                        if not line or not line.strip():
                            continue
                        try:
                            data = json.loads(line)
                            content = data.get("message", {}).get("content", "")
                            if content:
                                yield content
                        except json.JSONDecodeError:
                            continue

            except (LlmProviderError, LlmRateLimitError):
                raise
            except httpx.ConnectError as e:
                raise LlmProviderError(
                    f"Network error reaching Local Ollama at {self.endpoint}: ensure 'ollama serve' is running and retry.",
                    code="NETWORK_ERROR",
                    status_code=503,
                ) from e
            except Exception as e:
                code, reason, http_status = classify_provider_error(e, provider_name="Local Ollama")
                logger.error(f"[OllamaProvider] Streaming failure: {redact_secrets(str(e))}")
                raise LlmProviderError(reason, code=code, status_code=http_status) from e

    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        first_user = next((m for m in history if m.role == "user"), history[0])
        try:
            async with httpx.AsyncClient(timeout=8.0) as client:
                resp = await client.post(
                    f"{self.endpoint}/api/chat",
                    json={
                        "model": self.model,
                        "stream": False,
                        "options": {"temperature": 0.2, "num_predict": 30},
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
                    raw = (resp.json().get("message", {}).get("content", "") or "").strip()
                    clean = raw.strip('"').strip("'").splitlines()[0].strip() if raw else ""
                    if 2 <= len(clean) <= 60:
                        return clean
        except Exception as e:
            logger.warning(f"[OllamaProvider] Title generation fallback: {redact_secrets(str(e))}")

        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."

    async def generate_followups(
        self,
        history: List[ChatMessageSchema],
        language: Optional[str] = None,
    ) -> List[str]:
        prompt, detected_lang = build_followups_prompt(history, language=language)
        try:
            async with httpx.AsyncClient(timeout=8.0) as client:
                resp = await client.post(
                    f"{self.endpoint}/api/chat",
                    json={
                        "model": self.model,
                        "stream": False,
                        "options": {"temperature": 0.4, "num_predict": 160},
                        "messages": [{"role": "user", "content": prompt}],
                    },
                )
                if resp.status_code == 200:
                    raw = (resp.json().get("message", {}).get("content", "") or "").strip()
                    parsed = parse_followups_response(raw)
                    if parsed:
                        return ensure_three_followups(parsed, detected_lang)
        except Exception as e:
            logger.warning(f"[OllamaProvider] Follow-ups fallback: {redact_secrets(str(e))}")
        return fallback_followups(detected_lang)
