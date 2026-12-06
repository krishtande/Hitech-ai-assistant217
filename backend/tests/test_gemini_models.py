from pathlib import Path
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.models import ChatMessageSchema
from backend.providers.gemini import GeminiProvider
from backend.services.gemini_models import (
    get_gemini_discovery_state,
    reset_gemini_model_discovery,
    resolve_runtime_chat_models,
    verify_gemini_models,
)
from backend.services.limiter import reset_rate_limiters


@pytest.fixture(autouse=True)
def _reset_discovery_and_settings(monkeypatch):
    for key in (
        "GEMINI_API_KEY",
        "CHAT_MODEL",
        "TITLE_MODEL",
        "CHAT_MODEL_FALLBACKS",
        "SEARCH_MODEL",
        "TEMPERATURE",
        "MAX_OUTPUT_TOKENS",
        "CLAUDE_MODEL",
        "ENVIRONMENT",
    ):
        monkeypatch.delenv(key, raising=False)
    # Isolate unit/integration tests from any developer-local backend/.env overrides
    monkeypatch.setitem(config_mod.Settings.model_config, "env_file", None)
    reset_gemini_model_discovery()
    reset_rate_limiters()
    config_mod.reload_settings()
    yield
    monkeypatch.undo()
    reset_gemini_model_discovery()
    reset_rate_limiters()
    config_mod.reload_settings()


def test_config_defaults_and_env_example_variables():
    settings = config_mod.Settings(_env_file=None)
    assert settings.CHAT_MODEL == "gemini-3.8-flash"
    assert settings.TITLE_MODEL == "gemini-3.5-flash-lite"
    assert settings.CHAT_MODEL_FALLBACKS == [
        "gemini-3.6-flash",
        "gemini-3.5-flash-lite",
        "gemini-2.5-flash-lite",
    ]
    assert settings.SEARCH_MODEL == "gemini-2.5-flash-lite"
    assert settings.TEMPERATURE == 0.4
    assert settings.MAX_OUTPUT_TOKENS == 4096
    assert settings.CLAUDE_MODEL == "claude-sonnet-5-5"

    env_example = (Path(__file__).resolve().parent.parent / ".env.example").read_text(encoding="utf-8")
    for var_name in (
        "CHAT_MODEL=gemini-3.8-flash",
        "TITLE_MODEL=gemini-3.5-flash-lite",
        "CHAT_MODEL_FALLBACKS=gemini-3.6-flash,gemini-3.5-flash-lite,gemini-2.5-flash-lite",
        "SEARCH_MODEL=gemini-2.5-flash-lite",
        "TEMPERATURE=0.4",
        "MAX_OUTPUT_TOKENS=4096",
        "CLAUDE_MODEL=claude-sonnet-5-5",
    ):
        assert var_name in env_example


@pytest.mark.asyncio
async def test_startup_models_list_filters_missing_models_and_logs(caplog):
    caplog.set_level("INFO", logger="hitech.gemini.models")

    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.6-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/embedding-001", supported_actions=["embedContent"]),
    ]

    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-TestKeyForDiscovery")
    state = await verify_gemini_models(settings=settings, client=mock_client, force=True)

    mock_client.models.list.assert_called_once()
    assert state.discovery_succeeded is True
    assert state.available_models == ["gemini-3.6-flash", "gemini-2.5-flash-lite"]
    assert state.verified_chat_models == ["gemini-3.6-flash", "gemini-2.5-flash-lite"]
    assert "gemini-3.8-flash" in state.missing_models
    assert "gemini-3.5-flash-lite" in state.missing_models
    assert "embedding-001" not in state.available_models
    assert resolve_runtime_chat_models(settings) == [
        "gemini-3.6-flash",
        "gemini-2.5-flash-lite",
    ]
    assert "AIzaSyD-TestKeyForDiscovery" not in caplog.text


@pytest.mark.asyncio
async def test_gemini_provider_uses_filtered_fallback_chain_skipping_missing_models():
    mock_client = MagicMock()
    # Only gemini-2.5-flash-lite exists; configured gemini-3.8-flash/3.6-flash/3.5-flash-lite are absent
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-2.5-flash-lite", supported_actions=["generateContent"]),
    ]

    called_models = []

    def fake_stream(*, model, contents, config):
        called_models.append(model)
        assert config.temperature == 0.4
        assert config.max_output_tokens == 4096
        return [SimpleNamespace(text="Verified live stream.")]

    mock_client.models.generate_content_stream.side_effect = fake_stream

    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-LiveTest")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-LiveTest", client=mock_client)
    provider.settings = settings
    chunks = []
    async for ch in provider.stream_chat([ChatMessageSchema(id="1", role="user", text="Hello")]):
        chunks.append(ch)

    assert "".join(chunks) == "Verified live stream."
    # Skipped missing gemini-3.8-flash & gemini-3.6-flash directly cleanly
    assert called_models == ["gemini-2.5-flash-lite"]


def test_health_reports_degraded_when_gemini_key_missing_in_production(monkeypatch):
    monkeypatch.setenv("ENVIRONMENT", "production")
    monkeypatch.setenv("LLM_PROVIDER", "gemini")
    monkeypatch.setenv("GEMINI_API_KEY", "")
    config_mod.reload_settings()

    with TestClient(main_mod.app) as client:
        resp = client.get("/health")
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] == "ok"
        assert data["key_present"] is False
        assert data["chat_mode"] == "degraded"
        assert data["available_models"] == []
        assert data["chat_model"] == "gemini-3.8-flash"


def test_health_lifespan_live_mode_with_mocked_models_list(monkeypatch):
    monkeypatch.setenv("ENVIRONMENT", "production")
    monkeypatch.setenv("LLM_PROVIDER", "gemini")
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaSyD-FakeProdKeyForTest")
    config_mod.reload_settings()

    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.6-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-3.5-flash-lite", supported_actions=["generateContent"]),
    ]

    with patch("backend.services.gemini_models.genai.Client", return_value=mock_client):
        with TestClient(main_mod.app) as client:
            resp = client.get("/health")
            assert resp.status_code == 200
            data = resp.json()
            assert data["key_present"] is True
            assert data["chat_mode"] == "live"
            assert data["chat_model"] == "gemini-3.6-flash"
            assert data["available_models"] == [
                "gemini-3.6-flash",
                "gemini-3.5-flash-lite",
            ]
            assert get_gemini_discovery_state().checked is True
