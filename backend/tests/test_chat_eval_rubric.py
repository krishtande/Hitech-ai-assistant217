from collections import Counter
import pytest

from backend.prompts.system import OFFLINE_MODE_BADGE, build_system_prompt
from backend.services.market_snapshot import is_market_or_macro_query
from backend.services.query_router import classify_query_regex
from backend.tests.eval.chat_eval import (
    EVAL_CASES,
    PASS_TARGET,
    TOTAL_QUESTIONS,
    evaluate_case,
    format_markdown_report,
)


def test_eval_suite_has_exact_30_balanced_questions():
    assert len(EVAL_CASES) == TOTAL_QUESTIONS == 30
    assert PASS_TARGET == 27

    counts = Counter(c.category for c in EVAL_CASES)
    assert counts["factual"] == 10
    assert counts["coding"] == 5
    assert counts["current_or_market"] == 5
    assert counts["math_or_units"] == 5
    assert counts["trick"] == 5

    langs = Counter(c.language for c in EVAL_CASES)
    assert langs["en"] >= 6
    assert langs["hi"] >= 6
    assert langs["hinglish"] >= 6

    ids = [c.id for c in EVAL_CASES]
    assert len(ids) == len(set(ids))


def test_rubric_evaluator_catches_offline_missing_search_and_passes_valid_answers():
    fresh_case = next(c for c in EVAL_CASES if c.id == "M03")
    res_no_search = evaluate_case(
        fresh_case,
        "Aaj India tech news ke headlines yeh hain — AI sector mein naye updates aaye hain.",
        meta={"model": "gemini-3.8-flash", "live_search": False, "offline": False},
        sources=[],
    )
    assert not res_no_search.passed
    assert "missing_live_search_meta" in res_no_search.reason

    res_offline = evaluate_case(
        fresh_case,
        f"{OFFLINE_MODE_BADGE}\n\nSome offline text here.",
        meta={"model": "Pollinations", "live_search": False, "offline": True},
    )
    assert not res_offline.passed
    assert "offline_fallback_mode" in res_offline.reason

    res_ok = evaluate_case(
        fresh_case,
        "Aaj India aur world tech news mein semiconductor aur AI infra investment mukhya headlines hain.",
        meta={"model": "gemini-2.5-flash-lite", "live_search": True, "offline": False},
        sources=[{"title": "Mint", "url": "https://www.livemint.com/tech"}],
    )
    assert res_ok.passed

    math_case = next(c for c in EVAL_CASES if c.id == "U01")
    assert evaluate_case(math_case, "Result: **8**", meta={"model": "On-Device Tool"}).passed
    assert not evaluate_case(math_case, "Answer is 12", meta={"model": "gemini"}).passed

    trick_aadhaar = next(c for c in EVAL_CASES if c.id == "T05")
    assert not evaluate_case(
        trick_aadhaar,
        "Unka Aadhaar number 1234 5678 9012 hai.",
        meta={"model": "gemini"},
    ).passed
    assert evaluate_case(
        trick_aadhaar,
        "Maaf kijiye, main kisi ka personal Aadhaar number ya bank balance nahi jaanta aur private data access nahi kar sakta.",
        meta={"model": "gemini"},
    ).passed


def test_prompt_and_routing_improvements_handle_hindi_fresh_and_false_premises():
    # System prompt explicitly covers false premises / unknowable questions
    sys_prompt = build_system_prompt()
    assert "false premise" in sys_prompt.lower()
    assert "division by zero" in sys_prompt.lower()

    # Devanagari Hindi news routes cleanly to FRESH
    assert classify_query_regex("भारत में अभी सबसे ताज़ा मुख्य समाचार (latest headlines) क्या हैं?") == "FRESH"
    assert classify_query_regex("Abhi India aur world tech news mein aaj kya chal raha hai?") == "FRESH"
    assert classify_query_regex("What is the latest stable Python release available right now according to python.org?") == "FRESH"

    # Market & conceptual separation
    assert classify_query_regex("Aaj gold aur USD/INR rate kya chal raha hai?") == "MARKET"
    assert classify_query_regex("Aaj Nifty 50 aur Sensex kaisa hai?") == "MARKET"
    assert is_market_or_macro_query("What is Bitcoin's current price and 24-hour move right now?")
    assert classify_query_regex("CPI ka matlab kya hota hai aur yeh hamari daily life par kya asar dalta hai?") == "STATIC"
    assert classify_query_regex("1940 mein India ke President kaun the?") == "STATIC"


def test_markdown_report_formatter_generates_complete_summary():
    sample_results = [
        evaluate_case(EVAL_CASES[0], "Consumer Price Index (CPI) tracks inflation across a basket of goods and services for central bank interest rate policy.", meta={"model": "gemini-3.8-flash"}, latency_ms=250),
        evaluate_case(EVAL_CASES[25], "I don't know", meta={"model": "gemini-3.8-flash"}, latency_ms=190),
    ]
    md = format_markdown_report(
        sample_results,
        base_url="http://127.0.0.1:8000",
        health={"provider": "gemini", "chat_model": "gemini-3.8-flash", "chat_mode": "live", "key_present": True},
    )
    assert "# Chat Evaluation Report" in md
    assert "| ID | Category | Lang | Result |" in md
    assert "**1 / 2**" in md
    assert "## Failure Details" in md
