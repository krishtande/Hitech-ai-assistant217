import asyncio
from unittest.mock import AsyncMock, MagicMock, patch
import pytest
from fastapi.testclient import TestClient

from backend.config import get_settings
from backend.main import app
from backend.providers.base import LlmRateLimitError
from backend.services.auth import create_device_token


@pytest.fixture
def client():
    return TestClient(app)


@pytest.fixture
def auth_headers():
    token, _, _ = create_device_token("test_device_001")
    return {"Authorization": f"Bearer {token}"}


def test_health_endpoint(client):
    """Test GET /health returns operational telemetry."""
    response = client.get("/health")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "ok"
    assert "provider" in data
    assert "chat_model" in data


def test_auth_register(client):
    """Test POST /v1/auth/register issues a valid token."""
    response = client.post("/v1/auth/register", json={"device_id": "client_hardware_123"})
    assert response.status_code == 200
    data = response.json()
    assert "token" in data
    assert data["device_id"] == "client_hardware_123"
    assert data["expires_in_minutes"] > 0


def test_unauthorized_access(client):
    """Test endpoints reject requests without a valid Bearer token."""
    payload = {
        "history": [{"id": "1", "role": "user", "text": "Hello HiTech"}]
    }
    response = client.post("/v1/chat/stream", json=payload)
    assert response.status_code == 401
    assert "Authorization header" in response.json()["detail"]


@patch("backend.main.get_llm_provider")
def test_chat_stream_mocked_gemini(mock_get_provider, client, auth_headers):
    """
    Test POST /v1/chat/stream with mocked Gemini provider.
    Ensures tests consume zero actual Google AI quota.
    """
    mock_provider = MagicMock()

    async def fake_stream(*args, **kwargs):
        yield "Executive "
        yield "briefing "
        yield "ready."

    mock_provider.stream_chat = fake_stream
    mock_get_provider.return_value = mock_provider

    payload = {
        "history": [{"id": "msg-1", "role": "user", "text": "Status report"}],
        "persona": "Executive Advisor",
        "memories": ["Q3 target achieved"],
    }

    response = client.post("/v1/chat/stream", json=payload, headers=auth_headers)
    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/event-stream")

    content = response.text
    assert '{"token": "Executive "}' in content
    assert '{"token": "briefing "}' in content
    assert '{"token": "ready."}' in content
    assert "[DONE]" in content


@patch("backend.main.get_llm_provider")
def test_429_upstream_backoff_handling(mock_get_provider, client, auth_headers):
    """
    Test that when upstream LLM reports HTTP 429 quota exhaustion,
    the proxy yields a structured SSE error event with the friendly user message.
    """
    mock_provider = MagicMock()

    async def fake_failing_stream(*args, **kwargs):
        raise LlmRateLimitError("HiTech is resting, try again in a minute", retry_after=30)
        yield ""

    mock_provider.stream_chat = fake_failing_stream
    mock_get_provider.return_value = mock_provider

    payload = {
        "history": [{"id": "msg-2", "role": "user", "text": "Urgent compute task"}],
    }

    response = client.post("/v1/chat/stream", json=payload, headers=auth_headers)
    assert response.status_code == 200
    content = response.text
    assert "event: error" in content
    assert "RATE_LIMIT_EXHAUSTED" in content
    assert "HiTech is resting, try again in a minute" in content


@patch("backend.main.get_llm_provider")
def test_title_generation(mock_get_provider, client, auth_headers):
    """Test POST /v1/title returns concise 3-5 word title."""
    mock_provider = MagicMock()
    mock_provider.generate_title = AsyncMock(return_value="Q4 Portfolio Review")
    mock_get_provider.return_value = mock_provider

    payload = {
        "history": [{"id": "msg-3", "role": "user", "text": "Let us review Q4 portfolio targets"}],
    }

    response = client.post("/v1/title", json=payload, headers=auth_headers)
    assert response.status_code == 200
    assert response.json()["title"] == "Q4 Portfolio Review"


def test_security_jwt_and_gemini_key_endpoint(client, auth_headers):
    """Ensure weak default JWT secret is replaced and key endpoint enforces auth & format."""
    settings = get_settings()
    assert len(settings.JWT_SECRET) >= 16
    assert settings.JWT_SECRET != "hitech_sovereign_proxy_jwt_secret_change_me"

    unauth = client.post("/v1/settings/gemini-key", json={"api_key": "test_key_value"})
    assert unauth.status_code == 401

    injected = client.post(
        "/v1/settings/gemini-key",
        json={"api_key": "abc\nMALICIOUS=1"},
        headers=auth_headers,
    )
    assert injected.status_code == 400
