import importlib
import logging
from unittest.mock import AsyncMock, MagicMock, patch

from fastapi.testclient import TestClient
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.services.auth import create_device_token
from backend.services.limiter import reset_rate_limiters
from backend.services.security import RedactingLogFilter, redact_secrets


@pytest.fixture(autouse=True)
def _clean_limiters_and_settings():
    reset_rate_limiters()
    config_mod.reload_settings()
    yield
    reset_rate_limiters()
    config_mod.reload_settings()


def test_cors_settings_comma_separated_and_no_wildcard(monkeypatch):
    monkeypatch.setenv("ENVIRONMENT", "production")
    monkeypatch.setenv("ALLOWED_ORIGINS", "https://krishtande.github.io/, *, https://hitech.example.com")
    monkeypatch.delenv("ALLOWED_ORIGIN_REGEX", raising=False)
    s = config_mod.Settings(_env_file=None)
    assert s.ALLOWED_ORIGINS == ["https://krishtande.github.io", "https://hitech.example.com"]
    assert "*" not in s.ALLOWED_ORIGINS
    assert s.ALLOWED_ORIGIN_REGEX is None


def test_cors_middleware_rejects_disallowed_origin(monkeypatch):
    monkeypatch.setenv("ENVIRONMENT", "production")
    monkeypatch.setenv("ALLOWED_ORIGINS", "https://krishtande.github.io")
    config_mod.reload_settings()
    importlib.reload(main_mod)
    try:
        client = TestClient(main_mod.app)
        allowed = client.options(
            "/health",
            headers={"Origin": "https://krishtande.github.io", "Access-Control-Request-Method": "GET"},
        )
        assert allowed.headers.get("access-control-allow-origin") == "https://krishtande.github.io"

        disallowed = client.options(
            "/health",
            headers={"Origin": "https://evil.example.com", "Access-Control-Request-Method": "GET"},
        )
        assert disallowed.headers.get("access-control-allow-origin") is None

        # Verify legacy raw image route never emits wildcard '*'
        with patch("backend.main.execute_generate_with_fallback") as mock_gen:
            mock_res = MagicMock()
            mock_res.image_bytes = b"\xff\xd8\xff\xe0" + b"0" * 32
            mock_res.mime_type = "image/jpeg"
            mock_res.final_prompt = "test"
            mock_res.provider = "mock"
            mock_res.model = "mock"
            mock_gen.return_value = mock_res
            img_resp = client.get("/api/generate-image?prompt=sunrise")
            assert img_resp.status_code == 200
            assert img_resp.headers.get("access-control-allow-origin") != "*"
    finally:
        monkeypatch.delenv("ENVIRONMENT", raising=False)
        monkeypatch.delenv("ALLOWED_ORIGINS", raising=False)
        config_mod.reload_settings()
        importlib.reload(main_mod)


def test_per_ip_separate_ai_and_image_rate_limits(monkeypatch):
    monkeypatch.setenv("IMAGE_RATE_LIMIT_PER_MINUTE", "2")
    monkeypatch.setenv("AI_RATE_LIMIT_PER_MINUTE", "4")
    config_mod.reload_settings()
    reset_rate_limiters()

    client = TestClient(main_mod.app)
    token, _, _ = create_device_token("rate_test_dev")
    auth = {"Authorization": f"Bearer {token}", "X-Forwarded-For": "203.0.113.10"}
    ip_a = {"X-Forwarded-For": "203.0.113.10"}
    ip_b = {"X-Forwarded-For": "203.0.113.20"}

    # Image endpoint hits limit after 2 requests from IP A
    with patch("backend.main.execute_generate_with_fallback") as mock_gen:
        mock_res = MagicMock()
        mock_res.image_bytes = b"jpegbytes"
        mock_res.provider = "mock"
        mock_res.model = "mock"
        mock_res.is_mock = True
        mock_gen.return_value = mock_res

        for _ in range(2):
            r = client.post(
                "/v1/image/generate",
                json={"prompt": "mountains", "magic_prompt": False},
                headers=ip_a,
            )
            assert r.status_code == 200

        blocked = client.post(
            "/v1/image/generate",
            json={"prompt": "mountains", "magic_prompt": False},
            headers=ip_a,
        )
        assert blocked.status_code == 429
        assert "Retry-After" in blocked.headers

        # Different IP still succeeds independently
        other_ip = client.post(
            "/v1/image/generate",
            json={"prompt": "mountains", "magic_prompt": False},
            headers=ip_b,
        )
        assert other_ip.status_code == 200

    # AI endpoint for IP A has its own limit bucket (4/min) and is NOT blocked by image bucket
    with patch("backend.main.get_llm_provider") as mock_get_provider:
        mock_provider = MagicMock()
        mock_provider.generate_title = AsyncMock(return_value="Clean Title")
        mock_get_provider.return_value = mock_provider

        for _ in range(4):
            r_ai = client.post(
                "/v1/title",
                json={"history": [{"id": "1", "role": "user", "text": "Hello"}]},
                headers=auth,
            )
            assert r_ai.status_code == 200

        blocked_ai = client.post(
            "/v1/title",
            json={"history": [{"id": "1", "role": "user", "text": "Hello"}]},
            headers=auth,
        )
        assert blocked_ai.status_code == 429


def test_request_body_size_limits_and_pydantic_validation():
    client = TestClient(main_mod.app)

    # 1. Malformed Content-Length returns 400 safely
    bad_cl = client.post("/v1/auth/register", content=b"{}", headers={"Content-Length": "abc"})
    assert bad_cl.status_code == 400

    # 2. Oversized JSON payload (>1MB) returns 413 cleanly
    huge_payload = b'{"prompt": "' + (b"a" * (1024 * 1024 + 128)) + b'"}'
    too_big = client.post(
        "/v1/image/magic-prompt",
        content=huge_payload,
        headers={"Content-Type": "application/json", "X-Forwarded-For": "198.51.100.5"},
    )
    assert too_big.status_code == 413

    # 3. Pydantic field validations on AI and Image endpoints
    assert client.post("/v1/image/generate", json={"prompt": "   "}).status_code == 422
    assert client.post("/v1/image/generate", json={"prompt": "ok", "aspect": "99:1"}).status_code == 422
    assert client.post("/v1/image/generate", json={"prompt": "ok", "variants": 10}).status_code == 422
    assert client.post("/v1/image/magic-prompt", json={"prompt": "  "}).status_code == 422
    assert client.post("/v1/image/intent", json={"prompt": ""}).status_code == 422

    token, _, _ = create_device_token("val_dev")
    auth = {"Authorization": f"Bearer {token}", "X-Forwarded-For": "198.51.100.6"}
    assert client.post("/v1/chat/stream", json={"history": []}, headers=auth).status_code == 422
    assert client.post(
        "/v1/chat/stream",
        json={"history": [{"id": "1", "role": "user", "text": "   "}]},
        headers=auth,
    ).status_code == 422

    # 4. Empty / invalid upload check on image describe
    bad_img = client.post(
        "/v1/image/describe",
        files={"image": ("bad.txt", b"not-an-image", "text/plain")},
        headers={"X-Forwarded-For": "198.51.100.7"},
    )
    assert bad_img.status_code == 400


def test_missing_api_keys_safe_errors_no_crash(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", "your_gemini_api_key_here")
    monkeypatch.setenv("ANTHROPIC_API_KEY", "your_claude_key_here")
    monkeypatch.setenv("CLOUDFLARE_ACCOUNT_ID", "your_cloudflare_account_id_here")
    monkeypatch.setenv("CLOUDFLARE_API_TOKEN", "your_cloudflare_api_token_here")
    monkeypatch.setenv("HUGGINGFACE_API_KEY", "your_huggingface_api_key_here")
    monkeypatch.setenv("LLM_PROVIDER", "claude")
    config_mod.reload_settings()

    s = config_mod.get_settings()
    assert s.get_sanitized_gemini_key() is None
    assert s.get_sanitized_anthropic_key() is None
    assert s.get_sanitized_cloudflare_account_id() is None
    assert s.get_sanitized_cloudflare_token() is None
    assert s.get_sanitized_huggingface_key() is None

    client = TestClient(main_mod.app)
    token, _, _ = create_device_token("key_dev")
    auth = {"Authorization": f"Bearer {token}", "X-Forwarded-For": "198.51.100.8"}

    # Missing Anthropic key yields structured SSE error event instead of crashing
    resp = client.post(
        "/v1/chat/stream",
        json={"history": [{"id": "1", "role": "user", "text": "Test message"}]},
        headers=auth,
    )
    assert resp.status_code == 200
    assert "CLAUDE_KEY_MISSING" in resp.text

    # Unsupported LLM_PROVIDER returns clean 500 JSON rather than unhandled exception
    monkeypatch.setenv("LLM_PROVIDER", "invalid_provider")
    config_mod.reload_settings()
    bad_prov = client.post(
        "/v1/title",
        json={"history": [{"id": "1", "role": "user", "text": "Test message"}]},
        headers=auth,
    )
    assert bad_prov.status_code == 500
    assert bad_prov.json()["code"] == "UNSUPPORTED_PROVIDER"


def test_log_redaction_strips_secrets_and_query_prompts():
    fake_gemini = "AIzaSyFakeSecret1234567890"
    fake_sk = "sk-ant-api03-SecretTokenValue999999"
    fake_hf = "hf_SecretHuggingFaceToken12345"
    sample = (
        f"GET /api/generate-image?prompt=my+private+prompt&key={fake_gemini} "
        f"Authorization: Bearer my.jwt.token {fake_sk} {fake_hf}"
    )
    redacted = redact_secrets(sample)
    assert fake_gemini not in redacted
    assert fake_sk not in redacted
    assert fake_hf not in redacted
    assert "my.jwt.token" not in redacted
    assert "my+private+prompt" not in redacted

    filt = RedactingLogFilter()
    rec = logging.LogRecord(
        name="uvicorn.access",
        level=logging.INFO,
        pathname=__file__,
        lineno=1,
        msg='%s - "%s %s" %d',
        args=("127.0.0.1", "GET", f"/api/generate-image?prompt=topsecret&token={fake_sk}", 200),
        exc_info=None,
    )
    assert filt.filter(rec) is True
    rendered = rec.getMessage()
    assert "topsecret" not in rendered
    assert fake_sk not in rendered
