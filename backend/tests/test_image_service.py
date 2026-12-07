import asyncio
import base64
import io
import json
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock, patch

from fastapi.testclient import TestClient
import httpx
from PIL import Image
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.providers.image.base import (
    BaseImageProvider,
    ImageGenerationError,
    ImageProviderUnavailableError,
    ImageResult,
)
from backend.providers.image.cloudflare_provider import (
    CLOUDFLARE_FLUX_MODEL,
    CloudflareImageProvider,
    estimate_cloudflare_neurons,
    get_cloudflare_neuron_usage,
    reset_cloudflare_neuron_usage,
)
from backend.providers.image.gemini_provider import GeminiImageProvider
from backend.providers.image.mock_provider import MockImageProvider
import backend.providers.image.router as img_router
from backend.services.auth import create_device_token
from backend.services.gemini_models import reset_gemini_model_discovery, verify_gemini_models
from backend.services.intent_router import classify_intent
from backend.services.limiter import reset_rate_limiters
import backend.services.magic_prompt as magic_prompt_mod
from backend.services.magic_prompt import (
    DEFAULT_NEGATIVE_PROMPT,
    clean_conversational_prompt,
    detect_language,
    expand_magic_prompt,
    normalize_style,
)


def _tiny_png_bytes() -> bytes:
    buf = io.BytesIO()
    Image.new("RGB", (64, 64), color=(40, 120, 210)).save(buf, format="PNG")
    return buf.getvalue()


@pytest.fixture(autouse=True)
def _isolated_image_env(monkeypatch: pytest.MonkeyPatch):
    for k in (
        "GEMINI_API_KEY",
        "GEMINI_IMAGE_MODEL",
        "CLOUDFLARE_ACCOUNT_ID",
        "CLOUDFLARE_API_TOKEN",
        "CLOUDFLARE_NEURON_DAILY_LIMIT",
        "IMAGE_PROVIDER",
        "IMAGE_PROVIDER_FALLBACK_ORDER",
        "IMAGE_PROVIDER_TIMEOUT_SECONDS",
        "IMAGE_DAILY_QUOTA",
    ):
        monkeypatch.delenv(k, raising=False)
    monkeypatch.setitem(config_mod.Settings.model_config, "env_file", None)
    config_mod.reload_settings()
    reset_gemini_model_discovery()
    reset_cloudflare_neuron_usage()
    img_router.reset_providers()
    main_mod.clear_image_caches_and_quotas()
    reset_rate_limiters()
    yield
    monkeypatch.undo()
    config_mod.reload_settings()
    reset_gemini_model_discovery()
    reset_cloudflare_neuron_usage()
    img_router.reset_providers()
    main_mod.clear_image_caches_and_quotas()
    reset_rate_limiters()


def test_config_defaults_and_fallback_order_puts_aihorde_last():
    s = config_mod.Settings(_env_file=None)
    assert s.IMAGE_PROVIDER == "gemini"
    assert s.IMAGE_PROVIDER_FALLBACK_ORDER == "gemini,cloudflare,pollinations,aihorde"
    assert s.GEMINI_IMAGE_MODEL == "gemini-3.1-flash-lite-image"
    assert s.IMAGE_PROVIDER_TIMEOUT_SECONDS == 40.0
    assert s.CLOUDFLARE_NEURON_DAILY_LIMIT == 10000

    chain = img_router.get_fallback_chain()
    names = [p.name for p in chain]
    assert names == ["gemini", "cloudflare", "pollinations", "aihorde"]
    assert names[-1] == "aihorde"
    assert "mock" not in names


def test_detect_language_clean_prompt_styles_and_aspects():
    assert detect_language("a photo of a cat") == "english"
    assert detect_language("ek sher ki photo bana do") == "hinglish"
    assert detect_language("यह एक बिल्ली है") == "hindi"

    assert clean_conversational_prompt("can you please generate an image of sunset") == "sunset"
    assert clean_conversational_prompt("mujhe ek royal enfield bike ki photo bana do") == "royal enfield bike"

    assert normalize_style("photoreal") == "photoreal"
    assert normalize_style("cinematic") == "cinematic"
    assert normalize_style("anime") == "anime"
    assert normalize_style("3D render") == "3d_render"
    assert normalize_style("illustration") == "illustration"
    assert normalize_style("product shot") == "product_shot"


@pytest.mark.asyncio
async def test_magic_prompt_uses_one_title_model_call_and_removes_rule_engine(monkeypatch: pytest.MonkeyPatch):
    assert not hasattr(magic_prompt_mod, "rule_based_translation")
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaSyTestMagicPromptKey123456")
    config_mod.reload_settings()

    fake_json = json.dumps({
        "detected_language": "hinglish",
        "translated_subject": "Royal Enfield classic motorcycle on mountain road",
        "final_prompt": (
            "Royal Enfield classic motorcycle parked on misty Ladakh mountain highway setting, "
            "golden hour rim lighting, 50mm f/1.8 lens, rule-of-thirds composition, "
            "photoreal style, ultra detailed 8k quality"
        ),
        "negative_prompt": "oversaturated, extra wheels",
    })
    fake_genai_client = MagicMock()
    fake_genai_client.models.generate_content.return_value = SimpleNamespace(text=fake_json)

    with patch.object(magic_prompt_mod.genai, "Client", return_value=fake_genai_client):
        res = await expand_magic_prompt(
            prompt="royal enfield bike ki photo banao",
            style="photoreal",
            aspect="16:9",
            enable_magic=True,
        )

    assert fake_genai_client.models.generate_content.call_count == 1
    call_kwargs = fake_genai_client.models.generate_content.call_args.kwargs
    assert call_kwargs["model"] == config_mod.get_settings().TITLE_MODEL
    assert res["original_prompt"] == "royal enfield bike ki photo banao"
    assert "royal enfield" in res["final_prompt"].lower()
    for term in ("blurry", "extra fingers", "deformed", "watermark", "text artifacts"):
        assert term in res["negative_prompt"].lower()


@pytest.mark.asyncio
async def test_intent_classification():
    assert classify_intent("create a luxury villa", has_image=False)["intent"] == "GENERATE_NEW"
    c2 = classify_intent("background change karke beach bana do", has_image=True, is_subsequent_edit=False)
    assert c2["intent"] == "EDIT_UPLOADED"
    assert c2["operation"] == "background_replacement"
    c3 = classify_intent("aur barish add karo", has_image=True, is_subsequent_edit=True)
    assert c3["intent"] == "CONTINUE_EDIT"


@pytest.mark.asyncio
async def test_gemini_image_startup_discovery_skip_and_generate_content_generate_edit(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaSyGeminiImageTest123456")
    config_mod.reload_settings()

    # 1. Key has NO image model access in startup models.list() -> Gemini skips immediately (no generateContent call!)
    discovery_client = MagicMock()
    discovery_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
    ]
    await verify_gemini_models(settings=config_mod.get_settings(), client=discovery_client, force=True)

    gemini_prov = GeminiImageProvider()
    assert gemini_prov.is_configured() is False
    with pytest.raises(ImageProviderUnavailableError):
        await gemini_prov.generate("sunset beach")

    # 2. Key HAS gemini-3.1-flash-lite-image -> generates AND edits with generateContent + IMAGE modality
    discovery_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.1-flash-lite-image", supported_actions=["generateContent"]),
    ]
    await verify_gemini_models(settings=config_mod.get_settings(), client=discovery_client, force=True)

    png_bytes = _tiny_png_bytes()
    mock_genai = MagicMock()
    mock_genai.models.generate_content.return_value = SimpleNamespace(
        candidates=[
            SimpleNamespace(
                content=SimpleNamespace(
                    parts=[
                        SimpleNamespace(
                            inline_data=SimpleNamespace(data=png_bytes, mime_type="image/png")
                        )
                    ]
                )
            )
        ]
    )

    with patch("backend.providers.image.gemini_provider.genai.Client", return_value=mock_genai):
        gen_res = await gemini_prov.generate("Golden Temple at sunrise", aspect="16:9", seed=42)
        assert gen_res.provider == "gemini"
        assert gen_res.model == "gemini-3.1-flash-lite-image"
        assert gen_res.image_bytes == png_bytes
        gen_cfg = mock_genai.models.generate_content.call_args.kwargs["config"]
        assert "IMAGE" in gen_cfg.response_modalities

        edit_res = await gemini_prov.edit(image_bytes=png_bytes, instruction="Add warm twilight lanterns")
        assert edit_res.provider == "gemini"
        assert edit_res.model == "gemini-3.1-flash-lite-image"
        assert edit_res.image_bytes == png_bytes
        edit_contents = mock_genai.models.generate_content.call_args.kwargs["contents"]
        assert len(edit_contents) >= 2  # instruction + source image Part


@pytest.mark.asyncio
async def test_cloudflare_flux_steps_1024_and_daily_neuron_limit(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.setenv("CLOUDFLARE_ACCOUNT_ID", "cf_acc_test_123")
    monkeypatch.setenv("CLOUDFLARE_API_TOKEN", "cf_tok_test_123")
    config_mod.reload_settings()

    png_bytes = _tiny_png_bytes()
    captured_bodies = []

    class _MockCfClient(httpx.AsyncClient):
        def __init__(self, *args, **kwargs):
            def handler(req: httpx.Request) -> httpx.Response:
                assert CLOUDFLARE_FLUX_MODEL in str(req.url)
                captured_bodies.append(json.loads(req.content.decode("utf-8")))
                return httpx.Response(200, json={"result": {"image": base64.b64encode(png_bytes).decode()}})

            kwargs["transport"] = httpx.MockTransport(handler)
            super().__init__(*args, **kwargs)

    monkeypatch.setattr("backend.providers.image.cloudflare_provider.httpx.AsyncClient", _MockCfClient)
    cf = CloudflareImageProvider()

    res = await cf.generate("Cyberpunk rickshaw in Mumbai", steps=12)  # Clamps >8 steps down to max 8
    assert res.provider == "cloudflare"
    assert res.model == CLOUDFLARE_FLUX_MODEL
    assert captured_bodies[0]["width"] == 1024
    assert captured_bodies[0]["height"] == 1024
    assert captured_bodies[0]["steps"] == 8
    assert get_cloudflare_neuron_usage() == estimate_cloudflare_neurons(1024, 1024, 8)

    # Set neuron limit right above remaining budget -> stops BEFORE exceeding 10,000 limit
    monkeypatch.setenv("CLOUDFLARE_NEURON_DAILY_LIMIT", str(get_cloudflare_neuron_usage() + 50))
    config_mod.reload_settings()
    with pytest.raises(ImageProviderUnavailableError) as exc_info:
        await cf.generate("Another prompt", steps=6)
    assert exc_info.value.code == "CLOUDFLARE_NEURON_LIMIT"


@pytest.mark.asyncio
async def test_router_fallback_order_timeout_retry_once_and_never_returns_placeholder(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.setenv("IMAGE_PROVIDER_TIMEOUT_SECONDS", "0.05")
    config_mod.reload_settings()
    png_bytes = _tiny_png_bytes()

    call_log = []

    class _SlowProvider(BaseImageProvider):
        name = "gemini"

        async def generate(self, *args, **kwargs):
            call_log.append(("gemini", "timeout"))
            await asyncio.sleep(0.25)
            return ImageResult(image_bytes=png_bytes, mime_type="image/png", seed=1, provider="gemini", model="m", final_prompt="p")

    class _FailingOnceThenFail(BaseImageProvider):
        name = "cloudflare"

        async def generate(self, *args, **kwargs):
            call_log.append(("cloudflare", "err"))
            raise RuntimeError("CF 500")

    class _UnavailableFastSkip(BaseImageProvider):
        name = "pollinations"

        def is_configured(self) -> bool:
            return False

        async def generate(self, *args, **kwargs):
            call_log.append(("pollinations", "should_not_call"))
            raise AssertionError("Should skip unconfigured")

    class _FinalSuccessAiHorde(BaseImageProvider):
        name = "aihorde"

        async def generate(self, *args, **kwargs):
            call_log.append(("aihorde", "ok"))
            return ImageResult(image_bytes=png_bytes, mime_type="image/jpeg", seed=7, provider="aihorde", model="Deliberate", final_prompt="p", is_mock=False)

    fake_map = {
        "gemini": _SlowProvider(),
        "cloudflare": _FailingOnceThenFail(),
        "pollinations": _UnavailableFastSkip(),
        "aihorde": _FinalSuccessAiHorde(),
        "mock": MockImageProvider(),
    }
    monkeypatch.setattr(img_router, "init_providers", lambda: fake_map)

    # 1. Timeout (x2 retry) on gemini -> Fail (x2 retry) on cloudflare -> instant skip pollinations -> success on aihorde
    res = await img_router.execute_generate_with_fallback(prompt="test order")
    assert res.provider == "aihorde"
    assert call_log == [
        ("gemini", "timeout"),
        ("gemini", "timeout"),
        ("cloudflare", "err"),
        ("cloudflare", "err"),
        ("aihorde", "ok"),
    ]

    # 2. All real providers fail -> raises ImageGenerationError (NEVER returns MockImageProvider placeholder!)
    class _BrokenAiHorde(BaseImageProvider):
        name = "aihorde"

        async def generate(self, *args, **kwargs):
            raise RuntimeError("Horde queue full")

    fake_map["aihorde"] = _BrokenAiHorde()
    with pytest.raises(ImageGenerationError) as err_exc:
        await img_router.execute_generate_with_fallback(prompt="all broken")
    assert err_exc.value.code == "IMAGE_GENERATION_FAILED"


def test_api_hash_caching_per_device_quota_and_no_fake_success(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.setenv("IMAGE_DAILY_QUOTA", "2")
    monkeypatch.setenv("IMAGE_RATE_LIMIT_PER_MINUTE", "20")
    config_mod.reload_settings()
    reset_rate_limiters()
    main_mod.clear_image_caches_and_quotas()

    png_bytes = _tiny_png_bytes()
    client = TestClient(main_mod.app)
    token_a, _, _ = create_device_token("device_alpha")
    token_b, _, _ = create_device_token("device_beta")
    headers_a = {"Authorization": f"Bearer {token_a}"}
    headers_b = {"Authorization": f"Bearer {token_b}"}

    gen_calls = 0

    async def fake_exec(*args, **kwargs):
        nonlocal gen_calls
        gen_calls += 1
        return ImageResult(
            image_bytes=png_bytes,
            mime_type="image/png",
            seed=kwargs.get("seed") or 123,
            provider="cloudflare",
            model=CLOUDFLARE_FLUX_MODEL,
            final_prompt=kwargs.get("prompt") or "p",
            is_mock=False,
        )

    with patch("backend.main.execute_generate_with_fallback", side_effect=fake_exec):
        # 1. Deterministic seed generates & caches by hash(prompt+style+aspect+seed)
        r1 = client.post(
            "/v1/image/generate",
            json={"prompt": "Golden peacock", "style": "photoreal", "aspect": "1:1", "seed": 42, "magic_prompt": False},
            headers=headers_a,
        )
        assert r1.status_code == 200
        assert r1.json()["cached"] is False
        assert r1.json()["quota_remaining"] == 1
        assert gen_calls == 1

        # 2. Exact same prompt+style+aspect+seed hits cache (no second provider call, quota untouched)
        r_cached = client.post(
            "/v1/image/generate",
            json={"prompt": "Golden peacock", "style": "photoreal", "aspect": "1:1", "seed": 42, "magic_prompt": False},
            headers=headers_a,
        )
        assert r_cached.status_code == 200
        assert r_cached.json()["cached"] is True
        assert r_cached.json()["quota_remaining"] == 1
        assert gen_calls == 1

        # 3. Different seed consumes second quota slot for device A
        r2 = client.post(
            "/v1/image/generate",
            json={"prompt": "Golden peacock", "style": "cinematic", "aspect": "16:9", "seed": 99, "magic_prompt": False},
            headers=headers_a,
        )
        assert r2.status_code == 200
        assert r2.json()["quota_remaining"] == 0

        # 4. Device A third unique generation blocked with 429; Device B still has its own quota!
        r_quota = client.post(
            "/v1/image/generate",
            json={"prompt": "Mountain lake", "style": "anime", "aspect": "9:16", "seed": 7, "magic_prompt": False},
            headers=headers_a,
        )
        assert r_quota.status_code == 429

        r_dev_b = client.post(
            "/v1/image/generate",
            json={"prompt": "Mountain lake", "style": "anime", "aspect": "4:5", "seed": 7, "magic_prompt": False},
            headers=headers_b,
        )
        assert r_dev_b.status_code == 200

    # 5. Provider failure returns explicit error JSON (503/code/message), NEVER fake mock image!
    async def fail_exec(*args, **kwargs):
        raise ImageGenerationError("IMAGE_GENERATION_FAILED", "All providers down", status_code=503)

    with patch("backend.main.execute_generate_with_fallback", side_effect=fail_exec):
        r_fail = client.post(
            "/v1/image/generate",
            json={"prompt": "Fail test", "style": "3D render", "aspect": "1:1", "seed": 1, "magic_prompt": False},
            headers=headers_b,
        )
        assert r_fail.status_code == 503
        err_json = r_fail.json()
        assert err_json["status"] == "error"
        assert err_json["code"] == "IMAGE_GENERATION_FAILED"
        assert "All providers down" in err_json["message"]


@pytest.mark.asyncio
async def test_gemini_safety_block_raises_content_blocked_without_fallback(monkeypatch: pytest.MonkeyPatch):
    blocked_resp = SimpleNamespace(
        prompt_feedback=SimpleNamespace(block_reason="SAFETY"),
        candidates=[],
    )
    fake_client = MagicMock()
    fake_client.models.generate_content.return_value = blocked_resp
    provider = GeminiImageProvider(api_key="AIzaSyFakeKey123", model="gemini-3.1-flash-lite-image", client=fake_client)

    with pytest.raises(ImageGenerationError) as exc_info:
        await provider.generate(prompt="restricted prompt", style="photoreal", aspect="1:1")

    assert exc_info.value.code == "CONTENT_BLOCKED"
    assert exc_info.value.status_code == 400
    assert fake_client.models.generate_content.call_count == 1


def test_stream_endpoint_emits_real_progress_stages_and_result(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.setenv("IMAGE_DAILY_QUOTA", "10")
    config_mod.reload_settings()
    main_mod.clear_image_caches_and_quotas()

    png_bytes = _tiny_png_bytes()
    client = TestClient(main_mod.app)
    token, _, _ = create_device_token("device_stream")
    headers = {"Authorization": f"Bearer {token}"}

    async def fake_magic(**kwargs):
        return {
            "original_prompt": kwargs["prompt"],
            "detected_language": "hinglish",
            "translated_subject": "golden sunrise",
            "final_prompt": "Golden sunrise over tranquil Ganga ghats, 50mm f/1.8 lens, photoreal",
            "negative_prompt": DEFAULT_NEGATIVE_PROMPT,
        }

    async def fake_exec(*args, **kwargs):
        cb = kwargs.get("on_progress")
        if cb is not None:
            await cb("generating", "cloudflare", CLOUDFLARE_FLUX_MODEL)
        return ImageResult(
            image_bytes=png_bytes,
            mime_type="image/png",
            seed=kwargs.get("seed") or 555,
            provider="cloudflare",
            model=CLOUDFLARE_FLUX_MODEL,
            final_prompt=kwargs.get("prompt") or "p",
            is_mock=False,
        )

    with patch("backend.main.expand_magic_prompt", side_effect=fake_magic), patch(
        "backend.main.execute_generate_with_fallback", side_effect=fake_exec
    ):
        resp = client.post(
            "/v1/image/generate/stream",
            json={"prompt": "subah ka suraj", "style": "photoreal", "aspect": "16:9", "seed": 555, "magic_prompt": True},
            headers=headers,
        )

    assert resp.status_code == 200
    body = resp.text
    assert "event: progress" in body
    assert '"stage": "enhancing"' in body
    assert '"stage": "generating"' in body
    assert '"provider": "cloudflare"' in body
    assert '"stage": "finalising"' in body
    assert "event: enhanced" in body
    assert "event: result" in body

