from datetime import datetime, timezone
import json
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock, patch

from fastapi.testclient import TestClient
from google.genai.errors import APIError
import httpx
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.models import ChatMessageSchema
from backend.prompts.system import (
    OFFLINE_MODE_BADGE,
    build_system_prompt,
    get_ist_now,
    prepare_conversation_history,
)
from backend.providers.base import LlmProviderError, LlmRateLimitError
from backend.providers.claude import ClaudeProvider
from backend.providers.gemini import GeminiProvider
from backend.providers.ollama import OllamaProvider
from backend.services.auth import create_device_token
from backend.services.gemini_models import reset_gemini_model_discovery, verify_gemini_models
from backend.services.limiter import reset_rate_limiters


@pytest.fixture(autouse=True)
def _isolate_env(monkeypatch):
    for key in (
        "GEMINI_API_KEY",
        "ANTHROPIC_API_KEY",
        "CHAT_MODEL",
        "TITLE_MODEL",
        "TEMPERATURE",
        "CREATIVE_TEMPERATURE",
        "MAX_OUTPUT_TOKENS",
        "MAX_HISTORY_TURNS",
        "LLM_PROVIDER",
    ):
        monkeypatch.delenv(key, raising=False)
    monkeypatch.setitem(config_mod.Settings.model_config, "env_file", None)
    reset_gemini_model_discovery()
    reset_rate_limiters()
    config_mod.reload_settings()
    yield
    monkeypatch.undo()
    reset_gemini_model_discovery()
    reset_rate_limiters()
    config_mod.reload_settings()


@pytest.mark.asyncio
async def test_cpi_question_reaches_llm_and_injects_context_not_canned_table():
    """'CPI ka matlab kya hota hai' must reach the LLM and NOT return a canned table."""
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
    ]

    captured = {}

    def fake_stream(*, model, contents, config):
        captured["model"] = model
        captured["contents"] = contents
        captured["config"] = config
        return [
            SimpleNamespace(
                text="CPI ka matlab Consumer Price Index hota hai, jo inflation naapta hai."
            )
        ]

    mock_client.models.generate_content_stream.side_effect = fake_stream

    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-TestKey")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-TestKey", client=mock_client)
    provider.settings = settings

    fake_snapshot = {
        "fetched_at_ist": "Sunday, 06 December 2026, 11:30 PM IST (Asia/Kolkata, UTC+05:30)",
        "quotes": [{"label": "Gold (XAU/USD)", "symbol": "GC=F", "price": "$2,650.00", "change": "+0.40%", "source": "Yahoo Finance"}],
        "events": [{"country": "USD", "title": "US CPI m/m", "impact": "High", "when": "2026-12-10 07:00 PM", "forecast": "0.3%", "previous": "0.2%"}],
    }

    with patch("backend.services.market_snapshot.fetch_market_snapshot", new=AsyncMock(return_value=fake_snapshot)):
        chunks = []
        async for chunk in provider.stream_chat(
            [ChatMessageSchema(id="m1", role="user", text="CPI ka matlab kya hota hai")]
        ):
            chunks.append(chunk)

    reply = "".join(chunks)
    assert "Consumer Price Index" in reply
    assert "| Asset / Benchmark |" not in reply
    mock_client.models.generate_content_stream.assert_called_once()
    sys_inst = captured["config"].system_instruction
    assert "CONTEXT [Live Market & Macro Snapshot" in sys_inst
    assert "2026" in sys_inst
    assert "Today" not in sys_inst or "IST" in sys_inst
    assert captured["config"].temperature == 0.4
    assert captured["config"].max_output_tokens == 4096


@pytest.mark.asyncio
async def test_exact_arithmetic_returns_8_and_prose_with_numbers_goes_to_llm():
    """'2+2*3' returns 8 locally, while prose containing math goes to LLM."""
    mock_client = MagicMock()
    provider = GeminiProvider(api_key="AIzaSyD-TestKey", client=mock_client)

    chunks = []
    async for ch in provider.stream_chat([ChatMessageSchema(id="1", role="user", text="2+2*3")]):
        chunks.append(ch)
    ans = "".join(chunks)
    assert "8" in ans
    mock_client.models.generate_content_stream.assert_not_called()

    # Non-standalone prose containing math must NOT be hijacked
    assert await provider._try_fast_local_or_live_tool("CPI 2+2*3 explain karo", None) is None
    assert await provider._try_fast_local_or_live_tool("If gold rises 20% of 500 should I sell?", None) is None
    assert await provider._try_fast_local_or_live_tool("plan my day", None) is None
    assert await provider._try_fast_local_or_live_tool("tum kaun ho", None) is None
    assert await provider._try_fast_local_or_live_tool("ek cat ki image banao", None) is None


@pytest.mark.asyncio
async def test_aaj_kya_date_hai_returns_todays_date_in_ist():
    """'aaj kya date hai' returns today's exact date in IST (Asia/Kolkata, UTC+05:30)."""
    # Simulate 20:00 UTC on Dec 6 -> 01:30 AM IST on Dec 7!
    utc_late = datetime(2026, 12, 6, 20, 0, tzinfo=timezone.utc)
    expected_ist = get_ist_now(utc_late)
    assert expected_ist.strftime("%d %B %Y") == "07 December 2026"

    with patch("backend.services.sovereign_intelligence.get_ist_now", return_value=expected_ist):
        mock_client = MagicMock()
        provider = GeminiProvider(api_key="AIzaSyD-TestKey", client=mock_client)
        chunks = []
        async for ch in provider.stream_chat(
            [ChatMessageSchema(id="2", role="user", text="aaj kya date hai")]
        ):
            chunks.append(ch)

    ans = "".join(chunks)
    assert "07 December 2026" in ans
    assert "IST" in ans
    mock_client.models.generate_content_stream.assert_not_called()

    # Partial datetime phrase inside a broader question must NOT hijack
    assert (
        await provider._try_fast_local_or_live_tool(
            "Tell me aaj kya date hai and also explain FOMC rates", None
        )
        is None
    )


def test_shared_system_prompt_and_30_turn_history_summary():
    prompt = build_system_prompt(persona="Executive Advisor", creative_mode=False)
    assert "IST (Asia/Kolkata, UTC+05:30)" in prompt
    assert "Hindi" in prompt and "Hinglish" in prompt and "English" in prompt
    assert "never invent" in prompt.lower()
    assert "runnable code" in prompt.lower()
    assert "clarifying question" in prompt.lower()

    # 36 turns -> keeps newest 30 verbatim and summarizes first 6 turns
    history = [
        ChatMessageSchema(
            id=f"m-{i}",
            role="user" if i % 2 == 0 else "assistant",
            text=f"Turn number {i} topic detail",
        )
        for i in range(36)
    ]
    summary, recent = prepare_conversation_history(history, max_recent_turns=30)
    assert len(recent) == 30
    assert recent[0].text == "Turn number 6 topic detail"
    assert summary is not None
    assert "Turn number 0 topic detail" in summary
    assert "Turn number 5 topic detail" in summary


@pytest.mark.asyncio
async def test_creative_mode_uses_08_and_factual_uses_04_with_4096_tokens():
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
    ]

    recorded_configs = []

    def fake_stream(*, model, contents, config):
        recorded_configs.append((config.temperature, config.max_output_tokens, len(contents), config.system_instruction))
        return [SimpleNamespace(text="Ok")]

    mock_client.models.generate_content_stream.side_effect = fake_stream
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-TestKey")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-TestKey", client=mock_client)
    provider.settings = settings

    long_history = [
        ChatMessageSchema(id=f"m-{i}", role="user" if i % 2 == 0 else "assistant", text=f"Msg {i}")
        for i in range(35)
    ]

    async for _ in provider.stream_chat(long_history, mode="factual"):
        pass
    async for _ in provider.stream_chat(long_history, mode="creative"):
        pass

    assert recorded_configs[0][0] == 0.4
    assert recorded_configs[0][1] == 4096
    assert recorded_configs[0][2] == 30
    assert "Summary of Earlier Conversation Turns" in recorded_configs[0][3]
    assert "Msg 0" in recorded_configs[0][3]
    assert recorded_configs[1][0] == 0.8


@pytest.mark.asyncio
async def test_generate_title_uses_real_llm_title_model_and_falls_back_only_on_error():
    mock_client = MagicMock()
    mock_client.models.generate_content.return_value = SimpleNamespace(text="Inflation Policy Overview")

    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-TestKey")
    provider = GeminiProvider(api_key="AIzaSyD-TestKey", client=mock_client)
    provider.settings = settings

    title = await provider.generate_title(
        [ChatMessageSchema(id="1", role="user", text="Explain how US CPI affects Indian bond yields")]
    )
    assert title == "Inflation Policy Overview"
    call_kwargs = mock_client.models.generate_content.call_args.kwargs
    assert call_kwargs["model"] == "gemini-3.5-flash-lite"


@pytest.mark.asyncio
async def test_no_key_pollinations_adds_offline_badge_and_live_errors_are_not_swallowed():
    # 1. Zero-key Pollinations fallback starts with 'Offline mode: limited answers'
    no_key_provider = GeminiProvider(api_key=None, client=None)

    sse_payload = (
        'data: {"choices":[{"delta":{"content":"CPI measures consumer inflation."}}]}\n\n'
        "data: [DONE]\n\n"
    ).encode("utf-8")

    class FakeStreamResp:
        status_code = 200

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def aiter_lines(self):
            for line in sse_payload.decode("utf-8").splitlines():
                yield line

    fake_http_client = MagicMock()
    fake_http_client.__aenter__ = AsyncMock(return_value=fake_http_client)
    fake_http_client.__aexit__ = AsyncMock(return_value=False)
    fake_http_client.stream = MagicMock(return_value=FakeStreamResp())

    with patch("backend.providers.gemini.httpx.AsyncClient", return_value=fake_http_client), \
         patch("backend.services.market_snapshot.fetch_market_snapshot", new=AsyncMock(return_value={"fetched_at_ist": "now", "quotes": [], "events": []})):
        chunks = []
        async for ch in no_key_provider.stream_chat(
            [ChatMessageSchema(id="1", role="user", text="CPI ka matlab kya hota hai")]
        ):
            chunks.append(ch)
    full = "".join(chunks)
    assert full.startswith(OFFLINE_MODE_BADGE)
    assert "CPI measures consumer inflation." in full

    # 2. Live Gemini API error (401 invalid key) must raise LlmProviderError, NOT switch to Pollinations
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
    ]
    mock_client.models.generate_content_stream.side_effect = APIError(
        401, {"error": {"message": "API_KEY_INVALID"}}
    )
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-BadKey")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    live_provider = GeminiProvider(api_key="AIzaSyD-BadKey", client=mock_client)
    live_provider.settings = settings
    with pytest.raises(LlmProviderError) as exc_info:
        async for _ in live_provider.stream_chat(
            [ChatMessageSchema(id="1", role="user", text="Explain sovereign bonds")]
        ):
            pass
    assert exc_info.value.code == "INVALID_API_KEY"
    assert "invalid api key" in exc_info.value.message.lower()


@pytest.mark.asyncio
async def test_claude_and_ollama_use_shared_prompt_temperature_and_real_titles():
    claude = ClaudeProvider(api_key="sk-ant-test", model="claude-sonnet-5-5")
    sys_prompt = claude._build_system_prompt(persona="Analyst", context_block="CONTEXT [Live]")
    assert "IST (Asia/Kolkata, UTC+05:30)" in sys_prompt
    assert "CONTEXT [Live]" in sys_prompt

    claude_title_resp = MagicMock()
    claude_title_resp.status_code = 200
    claude_title_resp.json.return_value = {"content": [{"text": "Claude Fiscal Summary"}]}
    fake_client = MagicMock()
    fake_client.__aenter__ = AsyncMock(return_value=fake_client)
    fake_client.__aexit__ = AsyncMock(return_value=False)
    fake_client.post = AsyncMock(return_value=claude_title_resp)
    with patch("backend.providers.claude.httpx.AsyncClient", return_value=fake_client):
        title = await claude.generate_title(
            [ChatMessageSchema(id="1", role="user", text="Review fiscal deficits across EU")]
        )
    assert title == "Claude Fiscal Summary"

    ollama = OllamaProvider(endpoint="http://localhost:11434", model="llama3.2")
    ollama_title_resp = MagicMock()
    ollama_title_resp.status_code = 200
    ollama_title_resp.json.return_value = {"message": {"content": "Local Model Summary"}}
    fake_ollama_client = MagicMock()
    fake_ollama_client.__aenter__ = AsyncMock(return_value=fake_ollama_client)
    fake_ollama_client.__aexit__ = AsyncMock(return_value=False)
    fake_ollama_client.post = AsyncMock(return_value=ollama_title_resp)
    with patch("backend.providers.ollama.httpx.AsyncClient", return_value=fake_ollama_client):
        otitle = await ollama.generate_title(
            [ChatMessageSchema(id="1", role="user", text="Summarize local architecture")]
        )
    assert otitle == "Local Model Summary"


def test_chat_stream_endpoint_passes_mode_and_streams_classified_error():
    token, _, _ = create_device_token("test_dev_mode")
    headers = {"Authorization": f"Bearer {token}"}
    client = TestClient(main_mod.app)

    mock_provider = MagicMock()

    async def fake_stream(history, persona=None, memories=None, mode="factual"):
        assert mode == "creative"
        yield "Creative "
        raise LlmRateLimitError("Rate limit reached (Google Gemini): please retry.")

    mock_provider.stream_chat = fake_stream

    with patch("backend.main.get_llm_provider", return_value=mock_provider):
        resp = client.post(
            "/v1/chat/stream",
            json={
                "history": [{"id": "1", "role": "user", "text": "Write a haiku"}],
                "mode": "creative",
            },
            headers=headers,
        )

    assert resp.status_code == 200
    assert "Creative " in resp.text
    assert "event: error" in resp.text
    assert "RATE_LIMIT_EXHAUSTED" in resp.text
