import asyncio
import io
import pytest
from httpx import AsyncClient, ASGITransport
from PIL import Image

from backend.main import app
from backend.services.magic_prompt import expand_magic_prompt, detect_language, clean_conversational_prompt
from backend.services.intent_router import classify_intent
from backend.providers.image.mock_provider import MockImageProvider
from backend.providers.image.router import execute_generate_with_fallback, get_fallback_chain


@pytest.mark.asyncio
async def test_detect_language():
    assert detect_language("a photo of a cat") == "english"
    assert detect_language("ek sher ki photo bana do") == "hinglish"
    assert detect_language("royal enfield bike ki photo chahiye") == "hinglish"
    assert detect_language("यह एक बिल्ली है") == "hindi"


@pytest.mark.asyncio
async def test_clean_conversational_prompt():
    assert clean_conversational_prompt("can you please generate an image of sunset") == "sunset"
    assert clean_conversational_prompt("mujhe ek royal enfield bike ki photo bana do") == "royal enfield bike"
    assert clean_conversational_prompt("give me a mumbai city photo") == "mumbai city"


@pytest.mark.asyncio
async def test_magic_prompt_expansion_subject_fidelity():
    # Verify Mumbai city does NOT turn into cyberpunk
    res = await expand_magic_prompt("give me a mumbai city photo", style="photorealistic", enable_magic=True)
    assert "mumbai city" in res["translated_subject"].lower()
    assert "hyperrealistic" in res["final_prompt"].lower() or "8k" in res["final_prompt"].lower()

    # Verify Royal Enfield bike
    res2 = await expand_magic_prompt("royal enfield bike ki photo", style="photorealistic", enable_magic=True)
    assert "royal enfield" in res2["translated_subject"].lower()


@pytest.mark.asyncio
async def test_intent_classification():
    # Generate new (no image)
    c1 = classify_intent("create a luxury villa", has_image=False)
    assert c1["intent"] == "GENERATE_NEW"

    # Edit uploaded (first image)
    c2 = classify_intent("background change karke beach bana do", has_image=True, is_subsequent_edit=False)
    assert c2["intent"] == "EDIT_UPLOADED"
    assert c2["operation"] == "background_replacement"

    # Continue edit (iterative follow-up)
    c3 = classify_intent("aur barish add karo", has_image=True, is_subsequent_edit=True)
    assert c3["intent"] == "CONTINUE_EDIT"
    assert c3["operation"] == "object_addition"

    # Override with "new image" trigger even if image is open
    c4 = classify_intent("start over and make a new image of a supercar", has_image=True)
    assert c4["intent"] == "GENERATE_NEW"


@pytest.mark.asyncio
async def test_mock_provider_watermark():
    mock = MockImageProvider()
    res = await mock.generate(prompt="A futuristic neon tower", style="cyberpunk", width=512, height=512)
    assert res.is_mock is True
    assert res.provider == "mock"
    assert len(res.image_bytes) > 1000

    # Verify it can be parsed as a valid image
    img = Image.open(io.BytesIO(res.image_bytes))
    assert img.size == (512, 512)

    # Test edit
    edit_res = await mock.edit(image_bytes=res.image_bytes, instruction="make it morning")
    assert edit_res.is_mock is True
    assert edit_res.provider == "mock"


@pytest.mark.asyncio
async def test_router_fallback():
    chain = get_fallback_chain()
    assert len(chain) >= 2
    assert chain[-1].name == "mock"

    # Generating with preferred mock provider
    res = await execute_generate_with_fallback(
        prompt="Test fallbacks",
        preferred_provider="mock",
        width=512,
        height=512,
    )
    assert res.provider == "mock"
    assert res.is_mock is True


@pytest.mark.asyncio
async def test_fastapi_endpoints():
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as ac:
        # 1. Providers endpoint
        resp = await ac.get("/v1/image/providers")
        assert resp.status_code == 200
        providers_data = resp.json()
        assert "providers" in providers_data
        assert any(p["name"] == "mock" for p in providers_data["providers"])

        # 2. Magic prompt endpoint
        resp2 = await ac.post(
            "/v1/image/magic-prompt",
            json={"prompt": "ek safed ghoda beach par", "style": "photorealistic", "aspect": "1:1"},
        )
        assert resp2.status_code == 200
        mp_data = resp2.json()
        assert "ghoda" not in mp_data["translated_subject"].lower() or "horse" in mp_data["translated_subject"].lower()

        # 3. Intent endpoint
        resp3 = await ac.post(
            "/v1/image/intent",
            json={"prompt": "car ka color red kar do", "has_image": True, "has_previous_image": False},
        )
        assert resp3.status_code == 200
        intent_data = resp3.json()
        assert intent_data["intent"] == "EDIT_UPLOADED"

        # 4. Generate endpoint (mock mode or real)
        resp4 = await ac.post(
            "/v1/image/generate",
            json={"prompt": "A serene zen garden", "style": "photorealistic", "variants": 1, "magic_prompt": False},
        )
        assert resp4.status_code == 200
        gen_data = resp4.json()
        assert gen_data["status"] == "ok"
        assert len(gen_data["images"]) == 1
        assert gen_data["quota_remaining"] is not None
