import json
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock, patch

from fastapi.testclient import TestClient
from google.genai import types
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.models import ChatMessageSchema
from backend.providers.gemini import GeminiProvider
from backend.services.auth import create_device_token
from backend.services.gemini_models import reset_gemini_model_discovery, verify_gemini_models
from backend.services.grounding_quota import (
    LIMIT_REACHED_NOTICE,
    check_and_consume_grounding_quota,
    get_grounding_usage,
    reset_grounding_quota,
)
from backend.services.limiter import reset_rate_limiters
from backend.services.query_router import classify_query, classify_query_regex


@pytest.fixture(autouse=True)
def _isolate(monkeypatch):
    for key in (
        "GEMINI_API_KEY",
        "CHAT_MODEL",
        "TITLE_MODEL",
        "SEARCH_MODEL",
        "GROUNDING_PAID",
        "GROUNDING_DAILY_LIMIT",
        "LLM_PROVIDER",
    ):
        monkeypatch.delenv(key, raising=False)
    monkeypatch.setitem(config_mod.Settings.model_config, "env_file", None)
    reset_gemini_model_discovery()
    reset_rate_limiters()
    reset_grounding_quota()
    config_mod.reload_settings()
    yield
    monkeypatch.undo()
    reset_gemini_model_discovery()
    reset_rate_limiters()
    reset_grounding_quota()
    config_mod.reload_settings()


@pytest.mark.asyncio
async def test_query_router_uses_title_model_json_and_regex_fallback():
    # 1. LLM classification using TITLE_MODEL JSON output
    mock_client = MagicMock()
    mock_client.models.generate_content.return_value = SimpleNamespace(
        text='{"category": "FRESH", "reason": "asks for current news"}'
    )
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-RouterKey")

    res = await classify_query("abhi kya chal raha hai", client=mock_client, settings=settings)
    assert res.category == "FRESH"
    assert res.used_llm is True
    assert mock_client.models.generate_content.call_args.kwargs["model"] == "gemini-3.5-flash-lite"

    # 2. Malformed LLM JSON falls back to regex cleanly
    mock_client.models.generate_content.return_value = SimpleNamespace(text="not json")
    res_market = await classify_query("EUR/USD forex rate today?", client=mock_client, settings=settings)
    assert res_market.category == "MARKET"
    assert res_market.used_llm is False

    # 3. Attached document always routes to DOC without calling router LLM
    mock_client.models.generate_content.reset_mock()
    doc_prompt = (
        "=== ATTACHED DOCUMENT CONTEXT ===\n"
        'Document Name: "NDA.pdf"\n'
        "User Query: Summarize latest terms"
    )
    res_doc = await classify_query(doc_prompt, client=mock_client, settings=settings)
    assert res_doc.category == "DOC"
    assert res_doc.used_llm is False
    mock_client.models.generate_content.assert_not_called()

    # 4. Pure regex checks across all 4 categories
    assert classify_query_regex("Explain how Python asyncio works") == "STATIC"
    assert classify_query_regex("CPI ka matlab kya hota hai") == "STATIC"
    assert classify_query_regex("abhi kya chal raha hai news me") == "FRESH"
    assert classify_query_regex("What is the latest Bitcoin price?") == "MARKET"
    assert classify_query_regex(doc_prompt) == "DOC"


@pytest.mark.asyncio
async def test_fresh_uses_search_model_with_google_search_and_grounding_paid_switches_to_chat_model():
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
    ]

    def fake_classifier_then_answer(*, model, contents, config):
        return SimpleNamespace(text='{"category": "FRESH", "reason": "latest news"}')

    mock_client.models.generate_content.side_effect = fake_classifier_then_answer

    recorded_calls = []

    def fake_stream(*, model, contents, config):
        recorded_calls.append((model, config.tools))
        chunk = SimpleNamespace(
            text="Aaj ki mukhya khabar yeh hai.",
            candidates=[
                SimpleNamespace(
                    grounding_metadata=SimpleNamespace(
                        grounding_chunks=[
                            SimpleNamespace(web=SimpleNamespace(title="Reuters", uri="https://www.reuters.com/world")),
                            SimpleNamespace(web=SimpleNamespace(title="Bad", uri="javascript:alert(1)")),
                            SimpleNamespace(web=SimpleNamespace(title="Reuters", uri="https://www.reuters.com/world")),
                        ]
                    )
                )
            ],
        )
        return [chunk]

    mock_client.models.generate_content_stream.side_effect = fake_stream

    # Free grounding: GROUNDING_PAID=False -> uses SEARCH_MODEL (gemini-2.5-flash-lite)
    free_settings = config_mod.Settings(
        _env_file=None,
        GEMINI_API_KEY="AIzaSyD-FreshTest",
        GROUNDING_PAID=False,
    )
    await verify_gemini_models(settings=free_settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-FreshTest", client=mock_client)
    provider.settings = free_settings
    out = []
    async for ch in provider.stream_chat([ChatMessageSchema(id="1", role="user", text="abhi kya chal raha hai")]):
        out.append(ch)

    assert "mukhya khabar" in "".join(out)
    assert recorded_calls[0][0] == "gemini-2.5-flash-lite"
    assert recorded_calls[0][1] is not None
    assert isinstance(recorded_calls[0][1][0], types.Tool)
    assert recorded_calls[0][1][0].google_search is not None
    assert provider.last_sources == [{"title": "Reuters", "url": "https://www.reuters.com/world"}]

    # Paid grounding: GROUNDING_PAID=True -> uses CHAT_MODEL (gemini-3.8-flash)
    paid_settings = config_mod.Settings(
        _env_file=None,
        GEMINI_API_KEY="AIzaSyD-FreshTest",
        GROUNDING_PAID=True,
    )
    provider.settings = paid_settings
    async for _ in provider.stream_chat([ChatMessageSchema(id="2", role="user", text="abhi kya chal raha hai")]):
        pass
    assert recorded_calls[1][0] == "gemini-3.8-flash"
    assert recorded_calls[1][1] is not None


def test_sse_stream_emits_final_sources_event_before_done(monkeypatch):
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
    ]
    mock_client.models.generate_content.return_value = SimpleNamespace(
        text='{"category": "FRESH", "reason": "current headlines"}'
    )
    mock_client.models.generate_content_stream.return_value = [
        SimpleNamespace(
            text="Latest headline update.",
            candidates=[
                SimpleNamespace(
                    grounding_metadata=SimpleNamespace(
                        grounding_chunks=[
                            SimpleNamespace(web=SimpleNamespace(title="BBC News", uri="https://www.bbc.com/news")),
                            SimpleNamespace(web=SimpleNamespace(title="Mint", uri="https://www.livemint.com/market")),
                        ]
                    )
                )
            ],
        )
    ]

    monkeypatch.setenv("GEMINI_API_KEY", "AIzaSyD-SSETest")
    monkeypatch.setenv("LLM_PROVIDER", "gemini")
    config_mod.reload_settings()

    provider = GeminiProvider(api_key="AIzaSyD-SSETest", client=mock_client)
    provider.settings = config_mod.get_settings()

    client = TestClient(main_mod.app)
    token, _, _ = create_device_token("sse_sources_dev")
    with patch("backend.main.get_llm_provider", return_value=provider):
        resp = client.post(
            "/v1/chat/stream",
            json={"history": [{"id": "1", "role": "user", "text": "Latest India news today"}]},
            headers={"Authorization": f"Bearer {token}"},
        )

    assert resp.status_code == 200
    body = resp.text
    assert "event: sources\n" in body
    sources_idx = body.index("event: sources\n")
    done_idx = body.index("event: done\ndata: [DONE]")
    assert sources_idx < done_idx
    sources_line = [ln for ln in body[sources_idx:].splitlines() if ln.startswith("data: ")][0]
    parsed = json.loads(sources_line[6:])
    assert parsed == [
        {"title": "BBC News", "url": "https://www.bbc.com/news"},
        {"title": "Mint", "url": "https://www.livemint.com/market"},
    ]


@pytest.mark.asyncio
async def test_daily_grounding_limit_disables_search_and_adds_outdated_notice():
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
    ]
    mock_client.models.generate_content.return_value = SimpleNamespace(
        text='{"category": "FRESH", "reason": "live news"}'
    )

    seen_tools = []
    seen_models = []

    def fake_stream(*, model, contents, config):
        seen_models.append(model)
        seen_tools.append(config.tools)
        return [SimpleNamespace(text="General summary answer.")]

    mock_client.models.generate_content_stream.side_effect = fake_stream

    settings = config_mod.Settings(
        _env_file=None,
        GEMINI_API_KEY="AIzaSyD-QuotaTest",
        GROUNDING_DAILY_LIMIT=2,
    )
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-QuotaTest", client=mock_client)
    provider.settings = settings

    # First 2 FRESH requests consume daily quota cleanly
    for i in range(2):
        res = []
        async for ch in provider.stream_chat([ChatMessageSchema(id=f"q{i}", role="user", text="latest headlines")]):
            res.append(ch)
        assert LIMIT_REACHED_NOTICE not in "".join(res)
        assert seen_tools[-1] is not None

    # 3rd request hits limit -> runs WITHOUT google_search tool using CHAT_MODEL + warning notice
    limited = []
    async for ch in provider.stream_chat([ChatMessageSchema(id="q3", role="user", text="latest headlines")]):
        limited.append(ch)
    combined = "".join(limited)
    assert LIMIT_REACHED_NOTICE in combined
    assert "General summary answer." in combined
    assert seen_models[-1] == "gemini-3.8-flash"
    assert seen_tools[-1] is None

    # Quota resets when IST date rolls over
    reset_grounding_quota(count=2, date_str="2026-01-01")
    allowed, count, _ = check_and_consume_grounding_quota(2)
    assert allowed is True
    assert count == 1
    assert get_grounding_usage()["count"] == 1


@pytest.mark.asyncio
async def test_doc_questions_keep_grounded_path_and_never_use_web_search():
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
    ]

    captured = {}

    def fake_stream(*, model, contents, config):
        captured["model"] = model
        captured["tools"] = config.tools
        captured["sys"] = config.system_instruction
        return [SimpleNamespace(text="Coverage is 36 months [Page 1].")]

    mock_client.models.generate_content_stream.side_effect = fake_stream
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-DocTest")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-DocTest", client=mock_client)
    provider.settings = settings

    doc_prompt = (
        "=== ATTACHED DOCUMENT CONTEXT ===\n"
        'Document Name: "Contract.txt"\n'
        "Page 1: Coverage extends for 36 months.\n"
        "User Query: What is latest news or coverage period in this contract?"
    )

    with patch("backend.services.market_snapshot.build_market_context_block", new=AsyncMock()) as market_mock:
        chunks = []
        async for ch in provider.stream_chat([ChatMessageSchema(id="d1", role="user", text=doc_prompt)]):
            chunks.append(ch)
        market_mock.assert_not_awaited()

    assert "36 months" in "".join(chunks)
    assert captured["tools"] is None
    assert captured["model"] == "gemini-3.8-flash"
    assert provider.last_sources == []
