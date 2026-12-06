import json
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.models import ChatMessageSchema
from backend.providers.gemini import GeminiProvider
from backend.services.auth import create_device_token
from backend.services.gemini_models import reset_gemini_model_discovery, verify_gemini_models
from backend.services.grounding_quota import reset_grounding_quota
from backend.services.limiter import reset_rate_limiters


@pytest.fixture(autouse=True)
def _isolate(monkeypatch):
    for key in (
        "GEMINI_API_KEY",
        "CHAT_MODEL",
        "TITLE_MODEL",
        "SEARCH_MODEL",
        "GROUNDING_PAID",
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
async def test_generate_followups_uses_title_model_in_users_language():
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-3.5-flash-lite", supported_actions=["generateContent"]),
    ]
    recorded_calls = []

    def fake_generate_content(*, model, contents, config):
        recorded_calls.append((model, contents, getattr(config, "response_mime_type", None)))
        return SimpleNamespace(
            text=json.dumps(
                {
                    "suggestions": [
                        "RBI repo rate kab badalta hai?",
                        "CPI aur WPI mein kya farak hai?",
                        "Aaj gold rate par iska kya asar padega?",
                    ]
                }
            )
        )

    mock_client.models.generate_content.side_effect = fake_generate_content
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-FollowUpTest")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-FollowUpTest", client=mock_client)
    provider.settings = settings

    suggestions = await provider.generate_followups(
        [
            ChatMessageSchema(id="u1", role="user", text="CPI inflation kya hota hai?"),
            ChatMessageSchema(id="a1", role="assistant", text="CPI consumer price inflation ko measure karta hai."),
        ]
    )

    assert len(suggestions) == 3
    assert recorded_calls[0][0] == "gemini-3.5-flash-lite"
    assert recorded_calls[0][2] == "application/json"
    assert "Hinglish" in recorded_calls[0][1]
    assert suggestions[0] == "RBI repo rate kab badalta hai?"


@pytest.mark.asyncio
async def test_followups_endpoint_strips_attached_document_and_handles_malformed_json():
    mock_client = MagicMock()
    captured_contents = []

    def fake_generate(*, model, contents, config):
        captured_contents.append(contents)
        return SimpleNamespace(text="not valid json at all")

    mock_client.models.generate_content.side_effect = fake_generate

    provider = GeminiProvider(api_key="AIzaSyD-EndpointTest", client=mock_client)
    provider.settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-EndpointTest")

    token, _, _ = create_device_token("device-followup-1")
    with patch.object(main_mod, "get_llm_provider", return_value=provider):
        client = TestClient(main_mod.app)
        resp = client.post(
            "/v1/followups",
            headers={"Authorization": f"Bearer {token}"},
            json={
                "history": [
                    {
                        "id": "u1",
                        "role": "user",
                        "text": (
                            "=== ATTACHED DOCUMENT CONTEXT ===\n"
                            'Document Name: "SecretContract.pdf"\n'
                            "EXCERPT 1: TOP_SECRET_SALARY_99999\n"
                            "User Query: Notice period kitne din ka hai?"
                        ),
                    },
                    {
                        "id": "a1",
                        "role": "assistant",
                        "text": "Contract ke Page 1 par 60 din ka notice period likha hai.",
                    },
                ],
                "language": "hinglish",
            },
        )

    assert resp.status_code == 200
    body = resp.json()
    assert len(body["suggestions"]) == 3
    assert all(isinstance(item, str) and len(item) >= 4 for item in body["suggestions"])
    assert "TOP_SECRET_SALARY_99999" not in captured_contents[0]
    assert "Notice period kitne din ka hai?" in captured_contents[0]


def test_sse_stream_emits_meta_event_for_live_search_and_static_chat():
    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
    ]

    def fake_classifier(*, model, contents, config):
        user_msg = contents.split("User message:")[-1].lower()
        if "abhi kya chal" in user_msg:
            return SimpleNamespace(text='{"category": "FRESH", "reason": "current news"}')
        return SimpleNamespace(text='{"category": "STATIC", "reason": "general explanation"}')

    mock_client.models.generate_content.side_effect = fake_classifier

    def fake_stream(*, model, contents, config):
        if model == "gemini-2.5-flash-lite":
            return [
                SimpleNamespace(
                    text="Live khabar yeh hai.",
                    candidates=[
                        SimpleNamespace(
                            grounding_metadata=SimpleNamespace(
                                grounding_chunks=[
                                    SimpleNamespace(web=SimpleNamespace(title="Mint", uri="https://www.livemint.com/news"))
                                ]
                            )
                        )
                    ],
                )
            ]
        return [SimpleNamespace(text="Asyncio event loop example.")]

    mock_client.models.generate_content_stream.side_effect = fake_stream

    test_settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-MetaStream", GROUNDING_PAID=False)
    provider = GeminiProvider(api_key="AIzaSyD-MetaStream", client=mock_client)
    provider.settings = test_settings

    token, _, _ = create_device_token("device-meta-1")

    with (
        patch.object(main_mod, "get_llm_provider", return_value=provider),
        patch("backend.providers.gemini.get_gemini_discovery_state") as mock_disc,
    ):
        mock_disc.return_value = SimpleNamespace(
            checked=True,
            key_present=True,
            discovery_succeeded=True,
            raw_models={"gemini-3.8-flash", "gemini-2.5-flash-lite"},
            verified_chat_models=["gemini-3.8-flash", "gemini-2.5-flash-lite"],
            active_chat_model="gemini-3.8-flash",
            available_models=["gemini-3.8-flash", "gemini-2.5-flash-lite"],
            discovery_error=None,
        )
        client = TestClient(main_mod.app)

        # 1. FRESH query -> SEARCH_MODEL + live_search: true + event: sources + event: meta
        resp_fresh = client.post(
            "/v1/chat/stream",
            headers={"Authorization": f"Bearer {token}"},
            json={
                "history": [{"id": "m1", "role": "user", "text": "abhi kya chal raha hai"}]
            },
        )
        assert resp_fresh.status_code == 200
        assert "event: sources" in resp_fresh.text
        assert "event: meta" in resp_fresh.text
        meta_line = next(
            line for line in resp_fresh.text.splitlines()
            if '"live_search": true' in line
        )
        assert '"model": "gemini-2.5-flash-lite"' in meta_line
        assert '"offline": false' in meta_line

        # 2. STATIC query -> CHAT_MODEL + live_search: false
        resp_static = client.post(
            "/v1/chat/stream",
            headers={"Authorization": f"Bearer {token}"},
            json={
                "history": [{"id": "m2", "role": "user", "text": "Python asyncio samjhao"}]
            },
        )
        assert resp_static.status_code == 200, resp_static.text
        assert "event: meta" in resp_static.text, resp_static.text
        static_meta_lines = [
            line for line in resp_static.text.splitlines()
            if '"gemini-3.8-flash"' in line
        ]
        assert static_meta_lines, resp_static.text
        static_meta_line = static_meta_lines[0]
        assert '"live_search": false' in static_meta_line, resp_static.text
        assert '"offline": false' in static_meta_line, resp_static.text
