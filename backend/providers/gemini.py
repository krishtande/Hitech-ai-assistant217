import asyncio
from contextvars import ContextVar, Token
import json
import logging
import random
from typing import Any, AsyncIterator, Dict, List, Optional
from urllib.parse import urlparse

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
from backend.services.followups import (
    build_followups_prompt,
    ensure_three_followups,
    fallback_followups,
    parse_followups_response,
)
from backend.services.gemini_models import (
    get_gemini_discovery_state,
    resolve_runtime_chat_models,
)
from backend.services.request_meta import record_request_meta
from backend.services.grounding_quota import (
    LIMIT_REACHED_NOTICE,
    check_and_consume_grounding_quota,
)
from backend.services.live_data import (
    MARKET_TOOLS,
    execute_market_tool,
    extract_symbols_from_query,
    fetch_quotes as live_fetch_quotes,
)
from backend.services.market_snapshot import (
    build_market_context_block,
    is_market_or_macro_query,
)
from backend.services.query_router import classify_query
from backend.services.security import redact_secrets
from backend.services.sovereign_intelligence import (
    _try_extract_datetime,
    _try_extract_math,
)

logger = logging.getLogger("hitech.gemini")

_GROUNDING_SOURCES_CTX: ContextVar[Optional[List[Dict[str, str]]]] = ContextVar(
    "hitech_grounding_sources",
    default=None,
)


def set_request_sources_collector(
    collector: List[Dict[str, str]],
) -> Token[Optional[List[Dict[str, str]]]]:
    """Attaches a per-request sources list to the current async context."""
    return _GROUNDING_SOURCES_CTX.set(collector)


def reset_request_sources_collector(
    token: Token[Optional[List[Dict[str, str]]]],
) -> None:
    """Restores the grounding sources context variable."""
    _GROUNDING_SOURCES_CTX.reset(token)


def _extract_grounding_sources_from_chunk(chunk: Any) -> List[Dict[str, str]]:
    """Extracts verified HTTP/HTTPS `{title, url}` sources from Gemini grounding metadata."""
    results: List[Dict[str, str]] = []
    candidates = getattr(chunk, "candidates", None)
    if candidates is None and isinstance(chunk, dict):
        candidates = chunk.get("candidates")
    if not candidates:
        return results

    for candidate in candidates:
        metadata = getattr(candidate, "grounding_metadata", None)
        if metadata is None and isinstance(candidate, dict):
            metadata = candidate.get("grounding_metadata") or candidate.get("groundingMetadata")
        if metadata is None:
            continue

        chunks = getattr(metadata, "grounding_chunks", None)
        if chunks is None and isinstance(metadata, dict):
            chunks = metadata.get("grounding_chunks") or metadata.get("groundingChunks")
        if not chunks:
            continue

        for gc in chunks:
            web = getattr(gc, "web", None)
            if web is None and isinstance(gc, dict):
                web = gc.get("web")
            if web is None:
                continue

            raw_url = getattr(web, "uri", None) or getattr(web, "url", None)
            if raw_url is None and isinstance(web, dict):
                raw_url = web.get("uri") or web.get("url")
            url = (raw_url or "").strip()
            if not url:
                continue

            parsed = urlparse(url)
            if parsed.scheme.lower() not in {"http", "https"} or not parsed.netloc:
                continue

            raw_title = getattr(web, "title", None)
            if raw_title is None and isinstance(web, dict):
                raw_title = web.get("title")
            title = (raw_title or "").strip()
            if not title:
                domain = parsed.netloc.lower()
                title = domain[4:] if domain.startswith("www.") else domain

            results.append({"title": title, "url": url})

    return results


def _extract_function_calls(response: Any) -> List[Any]:
    """Extract declared Gemini function_calls from a response or its candidates."""
    direct = getattr(response, "function_calls", None)
    if direct:
        return list(direct)
    calls: List[Any] = []
    candidates = getattr(response, "candidates", None) or []
    for cand in candidates:
        content = getattr(cand, "content", None)
        parts = getattr(content, "parts", None) or []
        for part in parts:
            fc = getattr(part, "function_call", None)
            if fc is not None and getattr(fc, "name", None):
                calls.append(fc)
    return calls


def _extract_response_text(response: Any) -> str:
    txt = getattr(response, "text", None)
    if isinstance(txt, str) and txt.strip():
        return txt
    chunks: List[str] = []
    for cand in getattr(response, "candidates", None) or []:
        content = getattr(cand, "content", None)
        for part in getattr(content, "parts", None) or []:
            pt = getattr(part, "text", None)
            if isinstance(pt, str) and pt:
                chunks.append(pt)
    return "".join(chunks)


async def _build_offline_market_tool_context(query: str) -> str:
    """When GEMINI_API_KEY is missing, pre-run live_data tool once for Pollinations fallback."""
    specs = extract_symbols_from_query(query)
    if specs:
        syms = [s.canonical for s in specs]
        res = await execute_market_tool("get_live_price", {"symbols": syms})
    else:
        res = await execute_market_tool("get_market_snapshot", {})
    if not res.get("ok"):
        return (
            "TOOL RESULT (LIVE DATA UNAVAILABLE): live price abhi nahi mil paya. "
            "Do NOT guess or invent any numbers; reply clearly saying 'live price abhi nahi mil paya'."
        )
    return (
        f"VERIFIED LIVE TOOL OUTPUT:\n{json.dumps(res, ensure_ascii=False)}\n"
        "Cite ONLY numbers, 24h changes, IST 'as of' times, and sources from this tool output."
    )


class GeminiProvider(LlmProvider):
    """
    Google Gemini Provider using the unified google-genai SDK.
    Features:
    - Shared HiTech system instruction with IST timestamp & strict honesty rules
    - Query router (STATIC / FRESH / MARKET / DOC) using TITLE_MODEL JSON + regex fallback
    - FRESH queries use Gemini Google Search grounding (SEARCH_MODEL or CHAT_MODEL when GROUNDING_PAID=true)
      subject to daily grounding quota; grounding sources flow cleanly to SSE `event: sources`
    - MARKET queries use real Gemini function calling (never combined with google_search)
    - DOC queries never invoke web search
    - Up to 30 turns of recent history preserved verbatim + summarized older turns
    - Transparent error classification without silent engine switching on live errors
    """

    def __init__(self, api_key: Optional[str] = None, client: Optional[genai.Client] = None):
        self.settings = get_settings()
        sanitized_key = self.settings.get_sanitized_gemini_key()
        self.api_key = api_key or sanitized_key
        if not self.api_key and not client:
            logger.info("[GeminiProvider] No GEMINI_API_KEY configured; degraded offline-fallback mode active.")

        self.client = client or (genai.Client(api_key=self.api_key) if self.api_key else None)
        self.last_sources: List[Dict[str, str]] = []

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

    def _resolve_grounding_models(self) -> List[str]:
        """Selects CHAT_MODEL when GROUNDING_PAID=true, else SEARCH_MODEL first."""
        primary = (
            self.settings.CHAT_MODEL
            if getattr(self.settings, "GROUNDING_PAID", False)
            else self.settings.SEARCH_MODEL
        )
        runtime = resolve_runtime_chat_models(self.settings)
        discovery = get_gemini_discovery_state()
        ordered: List[str] = []

        # Respect verified model list when discovery ran, while preferring primary when available
        if discovery.discovery_succeeded:
            if primary in discovery.raw_models:
                ordered.append(primary)
            for candidate in runtime:
                if candidate not in ordered:
                    ordered.append(candidate)
            return ordered

        for candidate in [primary, *runtime]:
            if candidate and candidate not in ordered:
                ordered.append(candidate)
        return ordered

    async def _try_fast_local_or_live_tool(self, query: str, persona: Optional[str]) -> Optional[str]:
        """
        Handles ONLY exact standalone arithmetic (safe parser) and standalone
        current IST date/time questions matched with word boundaries.
        All other questions go straight to the LLM.
        """
        raw = query.strip()
        if not raw:
            return None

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

    async def _call_market_generate(
        self,
        *,
        candidate_models: List[str],
        contents: List[Any],
        config: types.GenerateContentConfig,
    ) -> tuple[Any, str]:
        """Run non-streaming Gemini generate_content with 429 backoff and 404 model fallback."""
        max_retries = max(3, len(candidate_models))
        base_delay = 1.5
        model_idx = 0

        for attempt in range(max_retries):
            active_model = candidate_models[min(model_idx, len(candidate_models) - 1)]
            try:
                def _call(selected_model=active_model):
                    return self.client.models.generate_content(
                        model=selected_model,
                        contents=contents,
                        config=config,
                    )

                response = await asyncio.to_thread(_call)
                return response, active_model
            except APIError as e:
                status_code = getattr(e, "code", 500)
                error_msg = str(e)
                if status_code == 429 or "RESOURCE_EXHAUSTED" in error_msg:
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
                raise LlmProviderError(reason, code=code, status_code=http_status) from e
            except (LlmProviderError, LlmRateLimitError):
                raise
            except Exception as e:
                code, reason, http_status = classify_provider_error(e, provider_name="Google Gemini")
                if http_status == 429:
                    raise LlmRateLimitError(reason) from e
                raise LlmProviderError(reason, code=code, status_code=http_status) from e

        raise LlmProviderError(
            "Unable to complete Gemini tool call.",
            code="GEMINI_TOOL_FAILED",
            status_code=503,
        )

    async def _run_market_tool_loop(
        self,
        recent_history: List[ChatMessageSchema],
        *,
        system_instruction: str,
        temperature: float,
    ) -> str:
        """
        Execute Gemini function calling loop for MARKET queries (max 3 tool rounds).
        Never enables Google Search grounding on the same request.
        """
        candidate_models = resolve_runtime_chat_models(self.settings)
        if not candidate_models:
            raise LlmProviderError(
                "No configured Gemini chat models are available on models.list().",
                code="GEMINI_MODEL_UNAVAILABLE",
                status_code=503,
            )

        convo: List[Any] = self._format_contents(recent_history)
        tool_config = types.GenerateContentConfig(
            system_instruction=system_instruction,
            temperature=temperature,
            max_output_tokens=self.settings.MAX_OUTPUT_TOKENS,
            tools=[MARKET_TOOLS],
        )

        saw_tool_success = False
        saw_tool_failure = False
        active_model = candidate_models[0]

        for _round in range(3):
            resp, active_model = await self._call_market_generate(
                candidate_models=candidate_models,
                contents=convo,
                config=tool_config,
            )
            fcs = _extract_function_calls(resp)
            if not fcs:
                text = _extract_response_text(resp).strip()
                if saw_tool_failure and not saw_tool_success and "live price abhi nahi mil paya" not in text.lower():
                    text = "Live price abhi nahi mil paya — upstream market feed se live rate fetch nahi ho saka."
                record_request_meta(
                    model=active_model,
                    provider="gemini",
                    live_search=False,
                    offline=False,
                )
                return text

            # Append model's function-call turn
            cand0 = (getattr(resp, "candidates", None) or [None])[0]
            cand_content = getattr(cand0, "content", None) if cand0 is not None else None
            if cand_content is not None and getattr(cand_content, "parts", None):
                convo.append(cand_content)
            else:
                convo.append(
                    types.Content(
                        role="model",
                        parts=[
                            types.Part.from_function_call(
                                name=str(getattr(fc, "name", "")),
                                args=dict(getattr(fc, "args", None) or {}),
                            )
                            for fc in fcs
                        ],
                    )
                )

            # Execute requested market tools concurrently
            tool_results = await asyncio.gather(
                *[
                    execute_market_tool(
                        str(getattr(fc, "name", "")),
                        dict(getattr(fc, "args", None) or {}),
                    )
                    for fc in fcs
                ]
            )
            for res in tool_results:
                if res.get("ok"):
                    saw_tool_success = True
                else:
                    saw_tool_failure = True

            convo.append(
                types.Content(
                    role="tool",
                    parts=[
                        types.Part.from_function_response(
                            name=str(getattr(fc, "name", "")),
                            response=res,
                        )
                        for fc, res in zip(fcs, tool_results)
                    ],
                )
            )

        # Max 3 tool rounds completed: force final text synthesis without tools
        final_config = types.GenerateContentConfig(
            system_instruction=system_instruction,
            temperature=temperature,
            max_output_tokens=self.settings.MAX_OUTPUT_TOKENS,
        )
        final_resp, active_model = await self._call_market_generate(
            candidate_models=candidate_models,
            contents=convo,
            config=final_config,
        )
        final_text = _extract_response_text(final_resp).strip()
        if not final_text or (saw_tool_failure and not saw_tool_success and "live price abhi nahi mil paya" not in final_text.lower()):
            final_text = "Live price abhi nahi mil paya — abhi upstream market feed reachable nahi hai."
        record_request_meta(
            model=active_model,
            provider="gemini",
            live_search=False,
            offline=False,
        )
        return final_text

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
        mode: str = "factual",
    ) -> AsyncIterator[str]:
        self.last_sources = []
        last_user_msg = next((m.text for m in reversed(history) if m.role == "user"), "")

        # 1. Exact deterministic tools ONLY (whole-message arithmetic & IST date/time)
        tool_reply = await self._try_fast_local_or_live_tool(last_user_msg, persona)
        if tool_reply:
            record_request_meta(
                model="On-Device Tool",
                provider="local",
                live_search=False,
                offline=True,
            )
            yield tool_reply
            return

        # 2. Classify message: DOC, MARKET, FRESH, or STATIC
        route = await classify_query(last_user_msg, client=self.client, settings=self.settings)

        # 3. Prepare context & tools according to route (NEVER combine google_search + market tools)
        context_block: Optional[str] = None
        use_search_grounding = False
        use_market_tools = False
        limit_notice_prefix: Optional[str] = None

        if route.category == "DOC":
            # Rule 5: DOC questions use existing grounded document prompt and NEVER use web search
            use_search_grounding = False
            use_market_tools = False
            context_block = None
        elif route.category == "MARKET":
            use_search_grounding = False
            if self.client is not None:
                # Live Gemini uses real tool-calling (no old text-dump hijack)
                use_market_tools = True
                context_block = None
            else:
                context_block = await _build_offline_market_tool_context(last_user_msg)
        elif route.category == "STATIC" and is_market_or_macro_query(last_user_msg):
            context_block = await build_market_context_block(last_user_msg)
        elif route.category == "FRESH":
            if self.client:
                allowed, _, _ = check_and_consume_grounding_quota(
                    getattr(self.settings, "GROUNDING_DAILY_LIMIT", 500)
                )
                if allowed:
                    use_search_grounding = True
                else:
                    use_search_grounding = False
                    limit_notice_prefix = f"> **Note:** {LIMIT_REACHED_NOTICE}\n\n"
                    context_block = (
                        "CONTEXT: Live web search daily limit has been reached. Answer without web search, "
                        "do not fabricate recent post-cutoff facts, and state clearly what cannot be verified live."
                    )
            else:
                context_block = (
                    "CONTEXT: Live web search grounding is unavailable without a configured GEMINI_API_KEY. "
                    "Do not invent current news, live scores, or recent dates; clearly state what live source would verify it."
                )

        # 4. Preserve ~30 recent turns verbatim and summarize older turns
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

        # 5. When GEMINI_API_KEY is missing, use explicit zero-key Pollinations fallback (with badge)
        if not self.client:
            record_request_meta(
                model="Pollinations (openai-fast)",
                provider="pollinations",
                live_search=False,
                offline=True,
            )
            async for chunk in self._stream_pollinations_llm(
                recent_history,
                system_instruction=system_instruction,
                temperature=temperature,
            ):
                yield chunk
            return

        # 6A. Live MARKET route -> run Gemini function-calling loop (max 3 rounds, no google_search)
        if use_market_tools:
            answer = await self._run_market_tool_loop(
                recent_history,
                system_instruction=system_instruction,
                temperature=temperature,
            )
            if answer:
                yield answer
            return

        # 6B. Stream via live Google Gemini API (with Google Search tool only for FRESH under quota)
        contents = self._format_contents(recent_history)
        config_kwargs: Dict[str, Any] = {
            "system_instruction": system_instruction,
            "temperature": temperature,
            "max_output_tokens": self.settings.MAX_OUTPUT_TOKENS,
        }
        if use_search_grounding:
            config_kwargs["tools"] = [types.Tool(google_search=types.GoogleSearch())]

        config = types.GenerateContentConfig(**config_kwargs)

        candidate_models = (
            self._resolve_grounding_models()
            if use_search_grounding
            else resolve_runtime_chat_models(self.settings)
        )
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
                seen_urls = {s["url"] for s in self.last_sources}
                collector = _GROUNDING_SOURCES_CTX.get()
                sent_limit_notice = False
                record_request_meta(
                    model=active_model,
                    provider="gemini",
                    live_search=bool(use_search_grounding),
                    offline=False,
                )

                while True:
                    chunk = await asyncio.to_thread(_next_chunk, iterator)
                    if chunk is None:
                        break

                    if use_search_grounding:
                        for src in _extract_grounding_sources_from_chunk(chunk):
                            if src["url"] not in seen_urls:
                                seen_urls.add(src["url"])
                                self.last_sources.append(src)
                                if collector is not None:
                                    collector.append(src)
                                record_request_meta(
                                    model=active_model,
                                    provider="gemini",
                                    live_search=True,
                                    offline=False,
                                )

                    chunk_text = getattr(chunk, "text", None)
                    if chunk_text:
                        if limit_notice_prefix and not sent_limit_notice:
                            sent_limit_notice = True
                            yield limit_notice_prefix
                        yield chunk_text

                if limit_notice_prefix and not sent_limit_notice:
                    yield limit_notice_prefix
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

        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."

    async def generate_followups(
        self,
        history: List[ChatMessageSchema],
        language: Optional[str] = None,
    ) -> List[str]:
        prompt, detected_lang = build_followups_prompt(history, language=language)

        if self.client:
            try:
                title_model = self.settings.TITLE_MODEL
                discovery = get_gemini_discovery_state()
                if discovery.discovery_succeeded and title_model not in discovery.raw_models:
                    if discovery.active_chat_model:
                        title_model = discovery.active_chat_model

                def _call_followups():
                    return self.client.models.generate_content(
                        model=title_model,
                        contents=prompt,
                        config=types.GenerateContentConfig(
                            temperature=0.4,
                            max_output_tokens=180,
                            response_mime_type="application/json",
                        ),
                    )

                response = await asyncio.to_thread(_call_followups)
                parsed = parse_followups_response(getattr(response, "text", "") or "")
                if parsed:
                    return ensure_three_followups(parsed, detected_lang)
            except Exception as e:
                logger.warning(f"[GeminiProvider] TITLE_MODEL follow-ups failed: {redact_secrets(str(e))}")

        try:
            async with httpx.AsyncClient(timeout=8.0) as http_client:
                resp = await http_client.post(
                    "https://text.pollinations.ai/openai",
                    json={
                        "model": "openai-fast",
                        "stream": False,
                        "temperature": 0.4,
                        "max_tokens": 160,
                        "messages": [{"role": "user", "content": prompt}],
                    },
                )
                if resp.status_code == 200:
                    choices = resp.json().get("choices") or []
                    raw = (choices[0].get("message", {}).get("content", "") if choices else "").strip()
                    parsed = parse_followups_response(raw)
                    if parsed:
                        return ensure_three_followups(parsed, detected_lang)
        except Exception as e:
            logger.warning(f"[GeminiProvider] Pollinations follow-ups fallback failed: {redact_secrets(str(e))}")

        return fallback_followups(detected_lang)
