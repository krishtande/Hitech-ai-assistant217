import pytest
from backend.services.sovereign_intelligence import generate_sovereign_response


def test_sovereign_math_response():
    resp = generate_sovereign_response("what is 25 * 4?")
    assert "100" in resp
    assert "Calculation Result" in resp


def test_sovereign_percentage_response():
    resp = generate_sovereign_response("calculate 20% of 500")
    assert "100" in resp
    assert "Calculation Result" in resp


def test_sovereign_date_response():
    resp = generate_sovereign_response("aaj kya date hai")
    assert "Current Date & Time" in resp


def test_sovereign_hindi_guidance_response():
    resp = generate_sovereign_response("mujhe kuch chahiye")
    assert "HiTech Sovereign Sahayak" in resp
    assert "Coding & Programming" in resp


def test_sovereign_coding_response():
    resp = generate_sovereign_response("python loop example")
    assert "for i in range" in resp
    assert "Python" in resp


def test_sovereign_dynamic_topic_response():
    resp1 = generate_sovereign_response("What is Quantum Computing?")
    resp2 = generate_sovereign_response("Explain Blockchain Architecture")
    assert "quantum computing" in resp1.lower()
    assert "blockchain" in resp2.lower()
    # Verify that different questions give distinct answers, not the same string!
    assert resp1 != resp2


def test_sovereign_knowledge_base():
    paris_resp = generate_sovereign_response("capital of france")
    assert "Paris" in paris_resp
    assert "Eiffel Tower" in paris_resp

    water_resp = generate_sovereign_response("formula of water")
    assert "H₂O" in water_resp

    delhi_resp = generate_sovereign_response("bharat ki rajdhani kya hai")
    assert "New Delhi" in delhi_resp

    tea_resp = generate_sovereign_response("chai kaise banaye")
    assert "Masala Chai" in tea_resp

