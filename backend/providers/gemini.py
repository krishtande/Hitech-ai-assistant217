import asyncio
import json
import logging
import random
from typing import AsyncIterator, List, Optional

import httpx
from google import genai
from google.genai import types
from google.genai.errors import APIError

from backend.config import get_settings
from backend.models import ChatMessageSchema
from backend.prompts.system import (
    OFFLINE_MODE_BADGE,
    build_system_prompt,
    classify_provider_error,
    prepare_conversation_history,
    resolve_temperature,
)
from backend.providers.base import LlmProvider, LlmProviderError, LlmRateLimitError
from backend.services.gemini_models import (
    get_gemini_discovery_state,
    resolve_runtime_chat_models,
)
from backend.services.market_snapshot import build_market_context_block
from backend.services.security import redact_secrets
from backend.services.sovereign_intelligence import (
    _try_extract_datetime,
    _try_extract_math,
)

logger = logging.getLogger("hitech.gemini")


class GeminiProvider(LlmProvider):
    """
    Google Gemini Provider using the unified google-genai SDK.
    Features:
    - Shared HiTech system instruction with IST timestamp & strict honesty rules
    - Up to 30 turns of recent history preserved verbatim + summarized older turns
    - Live market/macro CONTEXT block injection (never canned tables)
    - Explicit offline zero-key fallback with 'Offline mode: limited answers' badge
    - Transparent error classification (429 rate limit, invalid key, network) without silent engine switching
    """

    def __init__(self, api_key: Optional[str] = None, client: Optional[genai.Client] = None):
        self.settings = get_settings()
        sanitized_key = self.settings.get_sanitized_gemini_key()
        self.api_key = api_key or sanitized_key
        if not self.api_key and not client:
            logger.info("[GeminiProvider] No GEMINI_API_KEY configured; degraded offline-fallback mode active.")

        self.client = client or (genai.Client(api_key=self.api_key) if self.api_key else None)

    def _build_system_instruction(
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

    def _format_contents(self, history: List[ChatMessageSchema]) -> List[dict]:
        contents = []
        for msg in history:
            role = "user" if msg.role == "user" else "model"
            contents.append({
                "role": role,
                "parts": [{"text": msg.text}],
            })
        return contents

    async def _try_fast_local_or_live_tool(self, query: str, persona: Optional[str]) -> Optional[str]:
        """
        Handles ONLY exact standalone arithmetic (safe parser) and standalone
        current IST date/time questions matched with word boundaries.
        All other questions go straight to the LLM.
        """
        raw = query.strip()
        if not raw:
            return None

        # Never hijack grounded Document Q&A prompts
        if "=== attached document context ===" in raw.lower():
            return None

        math_res = _try_extract_math(raw)
        if math_res:
            return math_res

        date_res = _try_extract_datetime(raw)
        if date_res:
            return date_res

        return None

    async def _stream_pollinations_llm(
        self,
        history: List[ChatMessageSchema],
        *,
        system_instruction: str,
        temperature: float,
    ) -> AsyncIterator[str]:
        """
        Streams answers via zero-key Pollinations OpenAI-compatible API as an
        explicit offline/no-key fallback, always prefixed with the offline badge.
        """
        messages = [{"role": "system", "content": system_instruction}]
        for msg in history:
            if msg.text and msg.text.strip():
                messages.append({
                    "role": "user" if msg.role == "user" else "assistant",
                    "content": msg.text.strip(),
                })

        endpoint = "https://text.pollinations.ai/openai"
        payload = {
            "model": "openai-fast",
            "stream": True,
            "temperature": temperature,
            "max_tokens": self.settings.MAX_OUTPUT_TOKENS,
            "messages": messages,
        }
        yielded_any = False
        badge_sent = False

        # Attempt 1: Streaming SSE
        try:
            async with httpx.AsyncClient(timeout=30.0) as http_client:
                async with http_client.stream(
                    "POST",
                    endpoint,
                    json=payload,
                    headers={"Accept": "text/event-stream"},
                ) as resp:
                    if resp.status_code == 200:
                        async for raw_line in resp.aiter_lines():
                            line = raw_line.strip()
                            if not line.startswith("data:"):
                                continue
                            data_str = line[5:].strip()
                            if not data_str or data_str == "[DONE]":
                                continue
                            try:
                                chunk_json = json.loads(data_str)
                                choices = chunk_json.get("choices") or []
                                if not choices:
                                    continue
                                delta = choices[0].get("delta") or {}
                                content = delta.get("content")
                                if content:
                                    if not badge_sent:
                                        badge_sent = True
                                        yield f"{OFFLINE_MODE_BADGE}\n\n"
                                    yielded_any = True
                                    yield content
                            except Exception:
                                continue
                        if yielded_any:
                            return
                    else:
                        logger.warning(f"[PollinationsLLM] Stream returned HTTP {resp.status_code}")
        except Exception as e:
            logger.warning(f"[PollinationsLLM] Stream attempt failed: {redact_secrets(str(e))}")

        if yielded_any:
            return

        # Attempt 2: Non-streaming JSON fallback after brief backoff
        await asyncio.sleep(0.5)
        try:
            async with httpx.AsyncClient(timeout=25.0) as http_client:
                resp = await http_client.post(
                    endpoint,
                    json={
                        "model": "openai-fast",
                        "stream": False,
                        "temperature": temperature,
                        "max_tokens": self.settings.MAX_OUTPUT_TOKENS,
                        "messages": messages,
                    },
                )
        except Exception as exc:
            code, reason, http_status = classify_provider_error(exc, provider_name="Offline Fallback LLM")
            raise LlmProviderError(reason, code=code, status_code=http_status) from exc

        if resp.status_code != 200:
            code, reason, http_status = classify_provider_error(
                f"HTTP {resp.status_code}",
                provider_name="Offline Fallback LLM",
                status_code=resp.status_code,
            )
            if http_status == 429:
                raise LlmRateLimitError(reason)
            raise LlmProviderError(reason, code=code, status_code=http_status)

        body_json = resp.json()
        choices = body_json.get("choices") or []
        content = choices[0].get("message", {}).get("content", "") if choices else ""
        if not content or not content.strip():
            raise LlmProviderError(
                "Offline Fallback LLM returned empty text.",
                code="EMPTY_RESPONSE",
                status_code=502,
            )
        yield f"{OFFLINE_MODE_BADGE}\n\n"
        yield content

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
        mode: str = "factual",
    ) -> AsyncIterator[str]:
        last_user_msg = next((m.text for m in reversed(history) if m.role == "user"), "")

        # 1. Exact deterministic tools ONLY (whole-message arithmetic & IST date/time)
        tool_reply = await self._try_fast_local_or_live_tool(last_user_msg, persona)
        if tool_reply:
            yield tool_reply
            return

        # 2. Inject live Market / Forex / Gold / CPI / FOMC CONTEXT block when relevant
        context_block = await build_market_context_block(last_user_msg)

        # 3. Preserve ~30 recent turns verbatim and summarize older turns
        earlier_summary, recent_history = prepare_conversation_history(
            history,
            max_recent_turns=self.settings.MAX_HISTORY_TURNS,
        )
        is_creative = (mode or "").strip().lower() == "creative"
        temperature = resolve_temperature(mode, self.settings)
        system_instruction = self._build_system_instruction(
            persona=persona,
            memories=memories,
            context_block=context_block,
            earlier_summary=earlier_summary,
            creative_mode=is_creative,
        )

        # 4. When GEMINI_API_KEY is missing, use explicit zero-key Pollinations fallback (with badge)
        if not self.client:
            async for chunk in self._stream_pollinations_llm(
                recent_history,
                system_instruction=system_instruction,
                temperature=temperature,
            ):
                yield chunk
            return

        # 5. Stream via live Google Gemini API (no silent switching to other engines on errors)
        contents = self._format_contents(recent_history)
        config = types.GenerateContentConfig(
            system_instruction=system_instruction,
            temperature=temperature,
            max_output_tokens=self.settings.MAX_OUTPUT_TOKENS,
        )

        candidate_models = resolve_runtime_chat_models(self.settings)
        if not candidate_models:
            raise LlmProviderError(
                "No configured Gemini chat models are available on models.list().",
                code="GEMINI_MODEL_UNAVAILABLE",
                status_code=503,
            )

        max_retries = max(3, len(candidate_models))
        base_delay = 1.5
        model_idx = 0

        for attempt in range(max_retries):
            active_model = candidate_models[min(model_idx, len(candidate_models) - 1)]
            try:
                def _call_stream(selected_model=active_model):
                    return self.client.models.generate_content_stream(
                        model=selected_model,
                        contents=contents,
                        config=config,
                    )

                response_stream = await asyncio.to_thread(_call_stream)

                def _next_chunk(it):
                    try:
                        return next(it)
                    except StopIteration:
                        return None

                iterator = iter(response_stream)
                while True:
                    chunk = await asyncio.to_thread(_next_chunk, iterator)
                    if chunk is None:
                        break
                    if chunk.text:
                        yield chunk.text

                return

            except APIError as e:
                status_code = getattr(e, "code", 500)
                error_msg = str(e)

                if status_code == 429 or "RESOURCE_EXHAUSTED" in error_msg:
                    logger.warning(
                        f"[GeminiProvider] Rate limit hit (Attempt {attempt + 1}/{max_retries})"
                    )
                    if attempt < max_retries - 1:
                        delay = (base_delay * (2 ** attempt)) + random.uniform(0.1, 0.9)
                        await asyncio.sleep(delay)
                        continue
                    raise LlmRateLimitError(
                        "Rate limit reached (Google Gemini): quota exceeded. Please wait a minute and retry."
                    )

                if status_code == 404 or "not found" in error_msg.lower() or "not supported" in error_msg.lower():
                    if model_idx + 1 < len(candidate_models):
                        model_idx += 1
                        continue
                    raise LlmProviderError(
                        f"Configured Gemini models unavailable: {redact_secrets(error_msg)}",
                        code="GEMINI_MODEL_UNAVAILABLE",
                        status_code=503,
                    )

                code, reason, http_status = classify_provider_error(
                    e,
                    provider_name="Google Gemini",
                    status_code=status_code,
                )
                logger.error(f"[GeminiProvider] Google API Error ({status_code}): {redact_secrets(error_msg)}")
                raise LlmProviderError(reason, code=code, status_code=http_status) from e

            except (LlmProviderError, LlmRateLimitError):
                raise

            except Exception as e:
                code, reason, http_status = classify_provider_error(e, provider_name="Google Gemini")
                logger.error(f"[GeminiProvider] Stream failure: {redact_secrets(str(e))}")
                if http_status == 429:
                    raise LlmRateLimitError(reason) from e
                raise LlmProviderError(reason, code=code, status_code=http_status) from e

    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        first_user = next((m for m in history if m.role == "user"), history[0])
        prompt = (
            "Generate a crisp, high-signal 3 to 5 word executive title for this discussion topic. "
            f"Return ONLY the plain title with zero quotes, bullets, or punctuation: '{first_user.text[:250]}'"
        )

        # 1. Primary: configured Gemini TITLE_MODEL
        if self.client:
            try:
                title_model = self.settings.TITLE_MODEL
                discovery = get_gemini_discovery_state()
                if discovery.discovery_succeeded and title_model not in discovery.raw_models:
                    if discovery.active_chat_model:
                        title_model = discovery.active_chat_model

                def _call_generate():
                    return self.client.models.generate_content(
                        model=title_model,
                        contents=prompt,
                        config=types.GenerateContentConfig(
                            temperature=0.2,
                            max_output_tokens=30,
                        ),
                    )

                response = await asyncio.to_thread(_call_generate)
                raw_title = response.text.strip().strip('"').strip("'") if response.text else ""
                if 2 <= len(raw_title) <= 60:
                    return raw_title
            except Exception as e:
                logger.warning(f"[GeminiProvider] TITLE_MODEL generation failed: {redact_secrets(str(e))}")

        # 2. Secondary: Pollinations zero-key LLM before local heuristic fallback
        try:
            async with httpx.AsyncClient(timeout=8.0) as http_client:
                resp = await http_client.post(
                    "https://text.pollinations.ai/openai",
                    json={
                        "model": "openai-fast",
                        "stream": False,
                        "temperature": 0.2,
                        "max_tokens": 30,
                        "messages": [{"role": "user", "content": prompt}],
                    },
                )
                if resp.status_code == 200:
                    choices = resp.json().get("choices") or []
                    raw = (choices[0].get("message", {}).get("content", "") if choices else "").strip()
                    clean = raw.strip('"').strip("'").splitlines()[0].strip() if raw else ""
                    if 2 <= len(clean) <= 60:
                        return clean
        except Exception as e:
            logger.warning(f"[GeminiProvider] Pollinations title fallback failed: {redact_secrets(str(e))}")

        # 3. Last resort: local word truncation
        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."
