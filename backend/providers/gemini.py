import asyncio
import logging
import random
from typing import AsyncIterator, List, Optional
from google import genai
from google.genai import types
from google.genai.errors import APIError

from backend.config import get_settings
from backend.models import ChatMessageSchema
from backend.providers.base import LlmProvider, LlmProviderError, LlmRateLimitError
from backend.services.sovereign_intelligence import generate_sovereign_response

logger = logging.getLogger("hitech.gemini")


class GeminiProvider(LlmProvider):
    """
    Google Gemini Free Tier Provider using the official unified google-genai SDK.
    Features:
    - System instruction composition (Persona hint + memory injections)
    - Full Server-Sent Events (SSE) streaming compatibility
    - Free-tier rate limit (429 / RESOURCE_EXHAUSTED) mitigation with exponential backoff & jitter
    - Intelligent dynamic sovereign local engine fallback when API key is not configured
    """

    def __init__(self, api_key: Optional[str] = None, client: Optional[genai.Client] = None):
        self.settings = get_settings()
        sanitized_key = self.settings.get_sanitized_gemini_key()
        self.api_key = api_key or sanitized_key
        if not self.api_key:
            logger.info("[GeminiProvider] No valid GEMINI_API_KEY detected. Dynamic sovereign engine active.")

        # Initialize the official google-genai client only when valid key is provided
        self.client = client or (genai.Client(api_key=self.api_key) if self.api_key else None)

    def _build_system_instruction(
        self, persona: Optional[str] = None, memories: Optional[List[str]] = None
    ) -> str:
        parts = [
            "You are HiTech, a sovereign executive luxury AI assistant. "
            "Deliver concise, high-signal, bottom-line-up-front (BLUF) responses. "
            "Maintain an impeccably professional, refined, and decisive executive tone."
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

    async def stream_chat(
        self,
        history: List[ChatMessageSchema],
        persona: Optional[str] = None,
        memories: Optional[List[str]] = None,
    ) -> AsyncIterator[str]:
        last_user_msg = next((m.text for m in reversed(history) if m.role == "user"), "")

        if not self.client:
            # Sovereign Executive Fallback when cloud API key is not configured
            response_text = self._get_sovereign_response(last_user_msg, persona)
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

        # Retry parameters for handling free-tier 429 quota exhaustion
        max_retries = 3
        base_delay = 1.5

        for attempt in range(max_retries):
            try:
                # Wrap synchronous generator execution in an async executor
                def _call_stream():
                    return self.client.models.generate_content_stream(
                        model=self.settings.CHAT_MODEL,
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

                logger.error(f"[GeminiProvider] Google API Error ({status_code}): {error_msg}")
                # Seamlessly fall back to sovereign intelligence if key is rejected
                fallback_text = (
                    f"> ⚠️ *Google API reported:* `{error_msg}`. *Operating in sovereign local mode:*\n\n"
                    + self._get_sovereign_response(last_user_msg, persona)
                )
                for word in fallback_text.split(" "):
                    yield word + " "
                    await asyncio.sleep(0.015)
                return

            except Exception as e:
                logger.error(f"[GeminiProvider] Unexpected failure during generation: {e}")
                fallback_text = self._get_sovereign_response(last_user_msg, persona)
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
            def _call_generate():
                return self.client.models.generate_content(
                    model=self.settings.TITLE_MODEL,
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
            logger.warning(f"[GeminiProvider] Title generation fallback triggered: {e}")

        words = first_user.text.strip().split()
        return " ".join(words[:4]) if len(words) <= 4 else f"{' '.join(words[:4])}..."
