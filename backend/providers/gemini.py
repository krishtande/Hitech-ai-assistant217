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
from backend.providers.base import LlmProvider, LlmProviderError, LlmRateLimitError
from backend.services.economic_calendar import fetch_economic_calendar
from backend.services.gemini_models import (
    get_gemini_discovery_state,
    resolve_runtime_chat_models,
)
from backend.services.market import fetch_live_market_quotes
from backend.services.security import redact_secrets
from backend.services.sovereign_intelligence import (
    _try_extract_datetime,
    _try_extract_math,
    generate_sovereign_response,
)

logger = logging.getLogger("hitech.gemini")


class GeminiProvider(LlmProvider):
    """
    Google Gemini Free Tier Provider using the official unified google-genai SDK.
    Features:
    - System instruction composition (Persona hint + memory injections)
    - Full Server-Sent Events (SSE) streaming compatibility
    - Free-tier rate limit (429 / RESOURCE_EXHAUSTED) mitigation with exponential backoff & jitter
    - Zero-key live AI LLM routing (Pollinations OpenAI-compatible) + live Market/Wiki tools when GEMINI_API_KEY is unset
    """

    def __init__(self, api_key: Optional[str] = None, client: Optional[genai.Client] = None):
        self.settings = get_settings()
        sanitized_key = self.settings.get_sanitized_gemini_key()
        self.api_key = api_key or sanitized_key
        if not self.api_key:
            logger.info("[GeminiProvider] No valid GEMINI_API_KEY detected. Live zero-key AI + sovereign engine active.")

        # Initialize the official google-genai client only when valid key is provided
        self.client = client or (genai.Client(api_key=self.api_key) if self.api_key else None)

    def _build_system_instruction(
        self, persona: Optional[str] = None, memories: Optional[List[str]] = None
    ) -> str:
        parts = [
            "You are HiTech, a sovereign executive AI assistant. "
            "Deliver accurate, truthful, direct, well-structured answers using clean Markdown formatting. "
            "You speak fluently in English, Hindi, and Hinglish (Hindi written in Roman script) — always match the user's language and tone naturally."
        ]
        if persona:
            parts.append(f"Active Persona Profile: {persona}. Tailor tone and depth to this role.")
        if memories and len(memories) > 0:
            parts.append(
                "Relevant Memory Context from Executive Storage:\n"
                + "\n".join(f"- {m}" for m in memories)
            )
        return "\n\n".join(parts)

    def _format_contents(self, history: List[ChatMessageSchema]) -> List[dict]:
        contents = []
        for msg in history:
            role = "user" if msg.role == "user" else "model"
            contents.append({
                "role": role,
                "parts": [{"text": msg.text}],
            })
        return contents

    def _get_sovereign_response(self, query: str, persona: Optional[str] = None) -> str:
        return generate_sovereign_response(query, persona)

    async def _try_fast_local_or_live_tool(self, query: str, persona: Optional[str]) -> Optional[str]:
        """Handles instant deterministic tools, image prompts, and live market feeds before calling an external LLM."""
        raw = query.strip()
        q = raw.lower()
        if not raw:
            return None

        # Never hijack grounded Document Q&A prompts with math/market shortcuts
        if "=== attached document context ===" in q:
            return None

        # 1. Exact pure arithmetic / unit math & live IST date/time
        math_res = _try_extract_math(raw)
        if math_res:
            return math_res

        date_res = _try_extract_datetime(raw)
        if date_res:
            return date_res

        # 2. Image generation intent inside chat
        image_keywords = [
            "image generate", "photo generate", "generate image", "generate an image",
            "create image", "make an image", "draw an image", "ki photo", "ki image",
            "ki tasveer", "ki picture", "image banao", "photo banao", "tasveer banao",
            "picture banao", "image dikhao", "photo dikhao", "/image", "ai photo"
        ]
        if any(k in q for k in image_keywords):
            return await asyncio.to_thread(generate_sovereign_response, raw, persona)

        # 3. Live market & economic calendar benchmarks
        market_keywords = [
            "forex", "fomc", "cpi", "nfp", "economic calendar",
            "market rate", "bitcoin price", "gold price", "gold rate", "btc price"
        ]
        if any(k in q for k in market_keywords) or q.strip() in ["markets", "calendar", "/briefing"]:
            try:
                quotes, events = await asyncio.gather(
                    fetch_live_market_quotes(),
                    fetch_economic_calendar(),
                )
                lines = [
                    "# 📈 Live Global Markets & Economic Calendar\n",
                    "| Asset / Benchmark | Symbol | Live Rate | 24h Change |",
                    "| :--- | :--- | :---: | :---: |",
                ]
                for item in quotes[:6]:
                    arrow = "🟢" if item.get("isPositive", True) else "🔴"
                    lines.append(
                        f"| **{item.get('name', '')}** | `{item.get('symbol', '')}` | `{item.get('price', '--')}` | {arrow} `{item.get('changePercent', '0%')}` |"
                    )
                if events:
                    lines.append("\n### 🔴 Upcoming High-Impact Events")
                    for ev in events[:4]:
                        lines.append(
                            f"- **{ev.get('country', 'USD')} · {ev.get('title', '')}** — {ev.get('date', '')} {ev.get('time', '')} (Forecast: `{ev.get('forecast', '--')}`, Prev: `{ev.get('previous', '--')}`)"
                        )
                return "\n".join(lines)
            except Exception as e:
                logger.warning(f"[GeminiProvider] Live market tool error: {e}")

        # 4. Built-in /plan & identity shortcuts
        if any(k in q for k in ["plan my day", "plan today", "daily plan", "today plan", "/plan", "aaj ka plan"]):
            return await asyncio.to_thread(generate_sovereign_response, raw, persona)

        if any(k in q for k in ["tum kaun ho", "who are you", "who made you", "what is hitech", "kya ho tum"]):
            return await asyncio.to_thread(generate_sovereign_response, raw, persona)

        return None

    async def _stream_pollinations_llm(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
    ) -> AsyncIterator[str]:
        """Streams live LLM answers via zero-key Pollinations OpenAI-compatible API."""
        system_instruction = self._build_system_instruction(persona, memories)
        recent_history = history[-14:] if len(history) > 14 else history

        messages = [{"role": "system", "content": system_instruction}]
        for msg in recent_history:
            if msg.text and msg.text.strip():
                messages.append({
                    "role": "user" if msg.role == "user" else "assistant",
                    "content": msg.text.strip(),
                })

        endpoint = "https://text.pollinations.ai/openai"
        yielded_any = False

        # Attempt 1: Streaming SSE
        try:
            async with httpx.AsyncClient(timeout=30.0) as http_client:
                async with http_client.stream(
                    "POST",
                    endpoint,
                    json={"model": "openai-fast", "stream": True, "messages": messages},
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
                                # Yield only user-facing content, never internal reasoning trace
                                content = delta.get("content")
                                if content:
                                    yielded_any = True
                                    yield content
                            except Exception:
                                continue
                        if yielded_any:
                            return
                    else:
                        logger.warning(f"[PollinationsLLM] Stream returned HTTP {resp.status_code}")
        except Exception as e:
            logger.warning(f"[PollinationsLLM] Stream attempt failed: {e}")

        if yielded_any:
            return

        # Attempt 2: Non-streaming JSON fallback after brief backoff
        await asyncio.sleep(0.8)
        async with httpx.AsyncClient(timeout=25.0) as http_client:
            resp = await http_client.post(
                endpoint,
                json={"model": "openai-fast", "stream": False, "messages": messages},
            )
            if resp.status_code != 200:
                raise LlmProviderError(f"Fallback LLM HTTP {resp.status_code}")
            payload = resp.json()
            choices = payload.get("choices") or []
            content = choices[0].get("message", {}).get("content", "") if choices else ""
            if not content or not content.strip():
                raise LlmProviderError("Fallback LLM returned empty text")
            words = content.split(" ")
            for i, word in enumerate(words):
                yield word if i == len(words) - 1 else word + " "
                await asyncio.sleep(0.012)

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
    ) -> AsyncIterator[str]:
        last_user_msg = next((m.text for m in reversed(history) if m.role == "user"), "")

        if not self.client:
            # 1. Try instant local/live tool first when appropriate
            tool_reply = await self._try_fast_local_or_live_tool(last_user_msg, persona)
            if tool_reply:
                words = tool_reply.split(" ")
                for i, word in enumerate(words):
                    yield word if i == len(words) - 1 else word + " "
                    await asyncio.sleep(0.012)
                return

            # 2. Try live zero-key LLM engine (handles any coding, Q&A, Hindi/Hinglish/English question)
            yielded_live = False
            try:
                async for chunk in self._stream_pollinations_llm(history, persona, memories):
                    yielded_live = True
                    yield chunk
                if yielded_live:
                    return
            except Exception as e:
                logger.warning(f"[GeminiProvider] Zero-key live LLM fallback triggered local knowledge: {e}")
                if yielded_live:
                    return

            # 3. Sovereign Knowledge / Wikipedia / Offline fallback
            response_text = await asyncio.to_thread(self._get_sovereign_response, last_user_msg, persona)
            words = response_text.split(" ")
            for i, word in enumerate(words):
                chunk = word if i == len(words) - 1 else word + " "
                yield chunk
                await asyncio.sleep(0.015)
            return

        contents = self._format_contents(history)
        system_instruction = self._build_system_instruction(persona, memories)

        config = types.GenerateContentConfig(
            system_instruction=system_instruction,
            temperature=self.settings.TEMPERATURE,
            max_output_tokens=self.settings.MAX_OUTPUT_TOKENS,
        )

        candidate_models = resolve_runtime_chat_models(self.settings)
        if not candidate_models:
            raise LlmProviderError(
                "No configured Gemini chat models are available on models.list().",
                code="GEMINI_MODEL_UNAVAILABLE",
                status_code=503,
            )

        # Retry parameters for handling free-tier 429 quota exhaustion & missing model fallback
        max_retries = max(3, len(candidate_models))
        base_delay = 1.5
        model_idx = 0

        for attempt in range(max_retries):
            active_model = candidate_models[min(model_idx, len(candidate_models) - 1)]
            try:
                # Wrap synchronous generator execution in an async executor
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

                # Successfully streamed all chunks
                return

            except APIError as e:
                status_code = getattr(e, "code", 500)
                error_msg = str(e)

                # Check for HTTP 429 / RESOURCE_EXHAUSTED
                if status_code == 429 or "RESOURCE_EXHAUSTED" in error_msg:
                    logger.warning(
                        f"[GeminiProvider] Free tier 429 rate limit hit (Attempt {attempt + 1}/{max_retries})"
                    )
                    if attempt < max_retries - 1:
                        # Exponential backoff with jitter
                        delay = (base_delay * (2 ** attempt)) + random.uniform(0.1, 0.9)
                        await asyncio.sleep(delay)
                        continue
                    else:
                        raise LlmRateLimitError("HiTech is resting, try again in a minute")

                # Check for retired/missing model on v1beta -> switch to next fallback model
                if status_code == 404 or "not found" in error_msg.lower() or "not supported" in error_msg.lower():
                    if model_idx + 1 < len(candidate_models):
                        model_idx += 1
                        continue

                safe_error_msg = redact_secrets(error_msg)
                logger.error(f"[GeminiProvider] Google API Error ({status_code}): {safe_error_msg}")
                try:
                    async for chunk in self._stream_pollinations_llm(history, persona, memories):
                        yield chunk
                    return
                except Exception:
                    pass
                fallback_text = (
                    f"> ⚠️ *Google API reported:* `{safe_error_msg}`. *Operating in sovereign local mode:*\n\n"
                    + await asyncio.to_thread(self._get_sovereign_response, last_user_msg, persona)
                )
                for word in fallback_text.split(" "):
                    yield word + " "
                    await asyncio.sleep(0.015)
                return

            except Exception as e:
                logger.error(f"[GeminiProvider] Unexpected failure during generation: {redact_secrets(str(e))}")
                try:
                    async for chunk in self._stream_pollinations_llm(history, persona, memories):
                        yield chunk
                    return
                except Exception:
                    pass
                fallback_text = await asyncio.to_thread(self._get_sovereign_response, last_user_msg, persona)
                for word in fallback_text.split(" "):
                    yield word + " "
                    await asyncio.sleep(0.015)
                return

    async def generate_title(self, history: List[ChatMessageSchema]) -> str:
        if not self.client:
            # Fallback to local heuristic if no key
            first_user = next((m for m in history if m.role == "user"), history[0])
            words = first_user.text.strip().split()
            return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."

        first_user = next((m for m in history if m.role == "user"), history[0])
        prompt = (
            "Generate a crisp, high-signal 3 to 5 word executive title for this discussion topic. "
            f"Return ONLY the plain title with zero quotes, bullets, or punctuation: '{first_user.text[:200]}'"
        )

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
            if 3 <= len(raw_title) <= 50:
                return raw_title
        except Exception as e:
            logger.warning(f"[GeminiProvider] Title generation fallback triggered: {redact_secrets(str(e))}")

        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."
