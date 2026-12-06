from datetime import datetime, timedelta, timezone
import json
from typing import Any, Dict, List

from fastapi.testclient import TestClient
import httpx
import pytest

import backend.config as config_mod
import backend.main as main_mod
import backend.services.economic_calendar as ec
import backend.services.market as market_svc
from backend.services.limiter import reset_rate_limiters

_ORIG_ASYNC_CLIENT = httpx.AsyncClient


def _yahoo_chart(
    symbol: str,
    price: float,
    prev: float,
    high: float,
    low: float,
    reg_time: float,
    *,
    market_state: Any = None,
    reg_start: float = 0,
    reg_end: float = 0,
) -> Dict[str, Any]:
    return {
        "chart": {
            "result": [
                {
                    "meta": {
                        "symbol": symbol,
                        "regularMarketPrice": price,
                        "chartPreviousClose": prev,
                        "regularMarketDayHigh": high,
                        "regularMarketDayLow": low,
                        "regularMarketTime": reg_time,
                        "marketState": market_state,
                        "currentTradingPeriod": {
                            "pre": {"start": reg_start, "end": reg_start},
                            "regular": {"start": reg_start, "end": reg_end},
                            "post": {"start": reg_end, "end": reg_end},
                        },
                    }
                }
            ]
        }
    }


def _mock_market_data(now_epoch: float, *, vix_price: float = 14.2, vix_prev: float = 15.0) -> Dict[str, Any]:
    live_start = now_epoch - 1800
    live_end = now_epoch + 3600
    closed_start = now_epoch - 7200
    closed_end = now_epoch - 3600

    return {
        "INR=X": _yahoo_chart("INR=X", 92.96, 92.80, 93.05, 92.75, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "DX-Y.NYB": _yahoo_chart("DX-Y.NYB", 104.20, 104.80, 104.90, 104.10, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "EURUSD=X": _yahoo_chart("EURUSD=X", 1.0840, 1.0800, 1.0855, 1.0790, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "GBPUSD=X": _yahoo_chart("GBPUSD=X", 1.2750, 1.2710, 1.2770, 1.2700, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "JPY=X": _yahoo_chart("JPY=X", 150.10, 150.60, 150.80, 149.90, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "GC=F": _yahoo_chart("GC=F", 3783.30, 3770.90, 3821.80, 3653.60, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "SI=F": _yahoo_chart("SI=F", 32.15, 31.80, 32.40, 31.65, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "BZ=F": _yahoo_chart("BZ=F", 74.50, 73.90, 75.10, 73.60, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "^NSEI": _yahoo_chart("^NSEI", 25698.90, 25500.00, 25802.65, 25457.15, now_epoch - 4000, reg_start=closed_start, reg_end=closed_end),
        "^BSESN": _yahoo_chart("^BSESN", 84120.50, 83500.00, 84300.00, 83400.00, now_epoch - 4000, market_state="CLOSED", reg_start=closed_start, reg_end=closed_end),
        "^GSPC": _yahoo_chart("^GSPC", 6050.25, 6010.00, 6065.00, 6005.00, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "QQQ": _yahoo_chart("QQQ", 518.40, 514.00, 520.00, 513.50, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "^VIX": _yahoo_chart("^VIX", vix_price, vix_prev, vix_price + 0.5, vix_price - 0.5, now_epoch - 120, reg_start=live_start, reg_end=live_end),
        "^TNX": _yahoo_chart("^TNX", 4.10, 4.20, 4.22, 4.08, now_epoch - 120, reg_start=live_start, reg_end=live_end),
    }


def _patch_market_and_calendar_clients(monkeypatch: pytest.MonkeyPatch, market_handler, cal_handler=None):
    def combined_handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if cal_handler is not None and ("faireconomy.media" in url or "stlouisfed.org" in url):
            return cal_handler(request)
        return market_handler(request)

    class _MockAsyncClient(_ORIG_ASYNC_CLIENT):
        def __init__(self, *args, **kwargs):
            kwargs["transport"] = httpx.MockTransport(combined_handler)
            super().__init__(*args, **kwargs)

    monkeypatch.setattr(httpx, "AsyncClient", _MockAsyncClient)


@pytest.fixture(autouse=True)
def _clean_market_state(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.delenv("FRED_API_KEY", raising=False)
    market_svc.clear_market_caches()
    ec.clear_calendar_cache()
    reset_rate_limiters()
    config_mod.reload_settings()
    yield
    market_svc.clear_market_caches()
    ec.clear_calendar_cache()
    reset_rate_limiters()
    config_mod.reload_settings()


def test_yahoo_market_state_marks_closed_markets():
    now_epoch = 1796600000.0
    assert market_svc._resolve_yahoo_market_state({"marketState": "CLOSED"}, now_epoch) == "closed"
    assert market_svc._resolve_yahoo_market_state({"marketState": "POSTPOST"}, now_epoch) == "closed"
    assert market_svc._resolve_yahoo_market_state({"marketState": "REGULAR"}, now_epoch) == "open"

    # Expired trading period -> closed
    assert market_svc._resolve_yahoo_market_state(
        {
            "marketState": None,
            "regularMarketTime": now_epoch - 5000,
            "currentTradingPeriod": {"regular": {"start": now_epoch - 9000, "end": now_epoch - 100}},
        },
        now_epoch,
    ) == "closed"

    # Inside template window, but last tick > 1h stale -> closed
    assert market_svc._resolve_yahoo_market_state(
        {
            "marketState": None,
            "regularMarketTime": now_epoch - 4000,
            "currentTradingPeriod": {"regular": {"start": now_epoch - 1800, "end": now_epoch + 1800}},
        },
        now_epoch,
    ) == "closed"

    # Inside window & fresh tick -> open
    assert market_svc._resolve_yahoo_market_state(
        {
            "marketState": None,
            "regularMarketTime": now_epoch - 60,
            "currentTradingPeriod": {"regular": {"start": now_epoch - 1800, "end": now_epoch + 1800}},
        },
        now_epoch,
    ) == "open"


def test_deterministic_mood_risk_on_risk_off_and_mixed():
    risk_on_mood, risk_on_reasons = market_svc.compute_market_mood([
        {"symbol": "VIX", "ticker": "^VIX", "price": 13.8, "change": -0.7, "changePercent": -4.8},
        {"symbol": "DXY", "ticker": "DX-Y.NYB", "price": 103.5, "change": -0.6, "changePercent": -0.58},
        {"symbol": "Nifty 50", "ticker": "^NSEI", "price": 25800.0, "change": 220.0, "changePercent": 0.86},
        {"symbol": "US 10Y", "ticker": "^TNX", "price": 4.02, "change": -0.10, "changePercent": -2.4},
    ])
    assert risk_on_mood == "risk-on"
    assert any("VIX" in r for r in risk_on_reasons)
    assert any("DXY" in r for r in risk_on_reasons)
    assert any("Equities" in r for r in risk_on_reasons)
    assert any("US 10Y" in r for r in risk_on_reasons)

    risk_off_mood, risk_off_reasons = market_svc.compute_market_mood([
        {"symbol": "VIX", "ticker": "^VIX", "price": 27.4, "change": 2.4, "changePercent": 9.6},
        {"symbol": "DXY", "ticker": "DX-Y.NYB", "price": 106.2, "change": 0.8, "changePercent": 0.76},
        {"symbol": "Nifty 50", "ticker": "^NSEI", "price": 24900.0, "change": -350.0, "changePercent": -1.39},
        {"symbol": "US 10Y", "ticker": "^TNX", "price": 4.48, "change": 0.10, "changePercent": 2.28},
    ])
    assert risk_off_mood == "risk-off"
    assert len(risk_off_reasons) == 4

    mixed_mood, mixed_reasons = market_svc.compute_market_mood([
        {"symbol": "VIX", "ticker": "^VIX", "price": 19.0, "change": 0.05, "changePercent": 0.2},
    ])
    assert mixed_mood == "mixed"
    assert any("unavailable" in r.lower() for r in mixed_reasons)


def test_snapshot_and_quotes_endpoints_return_all_symbols_fields_and_closed_state(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796600000.0
    monkeypatch.setattr(market_svc.time, "time", lambda: now_epoch)
    yahoo_payloads = _mock_market_data(now_epoch)

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "api.binance.com" in url:
            assert request.url.params.get("symbols") == '["BTCUSDT","ETHUSDT"]'
            return httpx.Response(200, json=[
                {"symbol": "BTCUSDT", "lastPrice": "92450.50", "priceChange": "1820.25", "priceChangePercent": "2.01", "highPrice": "93100.00", "lowPrice": "90100.00", "closeTime": int(now_epoch * 1000)},
                {"symbol": "ETHUSDT", "lastPrice": "3420.10", "priceChange": "65.40", "priceChangePercent": "1.95", "highPrice": "3460.00", "lowPrice": "3340.00", "closeTime": int(now_epoch * 1000)},
            ])
        for code, body in yahoo_payloads.items():
            encoded = code.replace("^", "%5E")
            if f"/chart/{code}" in url or f"/chart/{encoded}" in url:
                return httpx.Response(200, json=body)
        return httpx.Response(404)

    _patch_market_and_calendar_clients(monkeypatch, handler)
    client = TestClient(main_mod.app)

    snap_resp = client.get("/v1/market/snapshot?refresh=true")
    assert snap_resp.status_code == 200
    snap = snap_resp.json()
    assert snap["status"] == "ok"
    assert snap["mood"] == "risk-on"
    assert snap["missingSymbols"] == []

    quotes_by_sym = {q["symbol"]: q for q in snap["quotes"]}
    required_syms = {
        "USD/INR", "DXY", "EUR/USD", "GBP/USD", "USD/JPY",
        "Gold", "Silver", "Brent", "Nifty 50", "Sensex", "VIX", "US 10Y",
        "BTC", "ETH",
    }
    assert required_syms.issubset(quotes_by_sym.keys())

    for sym in required_syms:
        q = quotes_by_sym[sym]
        for field in ("price", "change", "changePercent", "dayHigh", "dayLow", "asOf", "source", "marketState"):
            assert field in q and q[field] is not None

    assert quotes_by_sym["Nifty 50"]["marketState"] == "closed"
    assert quotes_by_sym["Sensex"]["marketState"] == "closed"
    assert quotes_by_sym["BTC"]["source"] == "Binance"
    assert quotes_by_sym["BTC"]["marketState"] == "open"
    assert quotes_by_sym["USD/INR"]["source"] == "Yahoo Finance"

    # Legacy /v1/market/quotes stays compatible with Flutter BriefingRepository (string price/changePercent)
    q_resp = client.get("/v1/market/quotes")
    assert q_resp.status_code == 200
    q_body = q_resp.json()
    assert q_body["status"] == "ok"
    first_m = q_body["markets"][0]
    assert isinstance(first_m["price"], str)
    assert isinstance(first_m["changePercent"], str)
    assert "marketState" in first_m and "dayHigh" in first_m


def test_brief_endpoint_uses_gemini_top3_events_footer_and_10min_cache(monkeypatch: pytest.MonkeyPatch):
    fake_clock = [1796600000.0]
    monkeypatch.setattr(market_svc.time, "time", lambda: fake_clock[0])
    monkeypatch.setattr(ec.time, "time", lambda: fake_clock[0])

    yahoo_payloads = _mock_market_data(fake_clock[0])
    ref_dt = datetime.fromtimestamp(fake_clock[0], tz=timezone.utc)

    def m_handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "api.binance.com" in url:
            return httpx.Response(200, json=[
                {"symbol": "BTCUSDT", "lastPrice": "92450.50", "priceChange": "1820.25", "priceChangePercent": "2.01", "highPrice": "93100.00", "lowPrice": "90100.00", "closeTime": int(fake_clock[0] * 1000)},
                {"symbol": "ETHUSDT", "lastPrice": "3420.10", "priceChange": "65.40", "priceChangePercent": "1.95", "highPrice": "3460.00", "lowPrice": "3340.00", "closeTime": int(fake_clock[0] * 1000)},
            ])
        for code, body in yahoo_payloads.items():
            encoded = code.replace("^", "%5E")
            if f"/chart/{code}" in url or f"/chart/{encoded}" in url:
                return httpx.Response(200, json=body)
        return httpx.Response(404)

    def cal_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=[
            {"title": "Past Event", "country": "USD", "date": (ref_dt - timedelta(hours=2)).strftime("%Y-%m-%dT%H:%M:%SZ"), "impact": "High"},
            {"title": "High Event 1", "country": "USD", "date": (ref_dt + timedelta(hours=2)).strftime("%Y-%m-%dT%H:%M:%SZ"), "impact": "High", "forecast": "2.7%", "previous": "2.6%"},
            {"title": "Low Event Ignored", "country": "EUR", "date": (ref_dt + timedelta(hours=3)).strftime("%Y-%m-%dT%H:%M:%SZ"), "impact": "Low"},
            {"title": "High Event 2", "country": "USD", "date": (ref_dt + timedelta(hours=4)).strftime("%Y-%m-%dT%H:%M:%SZ"), "impact": "High", "forecast": "4.50%", "previous": "4.75%"},
            {"title": "High Event 3", "country": "INR", "date": (ref_dt + timedelta(hours=6)).strftime("%Y-%m-%dT%H:%M:%SZ"), "impact": "High", "forecast": "6.50%", "previous": "6.50%"},
            {"title": "High Event 4 Should Truncate", "country": "GBP", "date": (ref_dt + timedelta(hours=8)).strftime("%Y-%m-%dT%H:%M:%SZ"), "impact": "High"},
        ])

    _patch_market_and_calendar_clients(monkeypatch, m_handler, cal_handler)

    captured_prompts: List[str] = []

    async def fake_gemini(prompt: str) -> str:
        captured_prompts.append(prompt)
        return (
            "1. Global market mood abhi risk-on hai kyunki VIX 14.20 par soft aur DXY 104.20 par weak hai.\n"
            "2. USD/INR 92.9600 par hai jabki Nifty 50 (25,698.90) aur Sensex (84,120.50) abhi closed hain.\n"
            "3. Commodities me Gold $3,783.30, Silver $32.15 aur Brent $74.50 par trade kar rahe hain.\n"
            "4. US 10Y yield 4.10% par cool hui hai aur crypto me BTC $92,450.50 (+2.01%) strong hai.\n"
            "5. Aage High Event 1, High Event 2 aur High Event 3 par nazar rahegi."
        )

    monkeypatch.setattr(market_svc, "_generate_hinglish_brief_via_gemini", fake_gemini)
    client = TestClient(main_mod.app)

    r1 = client.get("/v1/market/brief")
    assert r1.status_code == 200
    b1 = r1.json()
    assert b1["status"] == "ok"
    assert b1["cached"] is False
    assert b1["cacheTtlSeconds"] == 600
    assert len(b1["lines"]) == 5
    assert b1["footer"] == market_svc.BRIEF_FOOTER
    assert b1["brief"].endswith(market_svc.BRIEF_FOOTER)
    assert len(b1["eventsUsed"]) == 3
    assert [e["title"] for e in b1["eventsUsed"]] == ["High Event 1", "High Event 2", "High Event 3"]
    assert "High Event 4 Should Truncate" not in captured_prompts[0]
    assert "Low Event Ignored" not in captured_prompts[0]
    assert len(captured_prompts) == 1

    # Within 10 min (+300s): served from cache without calling Gemini again
    fake_clock[0] += 300.0
    r2 = client.get("/v1/market/brief")
    assert r2.status_code == 200
    assert r2.json()["cached"] is True
    assert len(captured_prompts) == 1

    # Past 10 min (+301s -> total +601s): refreshes via Gemini
    fake_clock[0] += 301.0
    r3 = client.get("/v1/market/brief")
    assert r3.status_code == 200
    assert r3.json()["cached"] is False
    assert len(captured_prompts) == 2


def test_brief_handles_missing_data_without_guessing_and_gemini_error(monkeypatch: pytest.MonkeyPatch):
    def fail_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(503)

    _patch_market_and_calendar_clients(monkeypatch, fail_handler, fail_handler)
    gemini_called = [False]

    async def should_not_call(prompt: str) -> str:
        gemini_called[0] = True
        return "should not run"

    monkeypatch.setattr(market_svc, "_generate_hinglish_brief_via_gemini", should_not_call)
    client = TestClient(main_mod.app)

    # All data missing -> honest 5-line Hinglish missing-data brief without calling Gemini or guessing prices
    r_missing = client.get("/v1/market/brief")
    assert r_missing.status_code == 200
    body = r_missing.json()
    assert gemini_called[0] is False
    assert len(body["lines"]) == 5
    assert "unavailable" in body["brief"].lower()
    assert body["brief"].endswith(market_svc.BRIEF_FOOTER)
    assert "quotes" in body["missingData"]
    assert "economic_calendar" in body["missingData"]

    # Partial data present + Gemini missing key -> returns 503 error cleanly (no guessed AI brief)
    now_epoch = 1796600000.0
    monkeypatch.setattr(market_svc.time, "time", lambda: now_epoch)
    yahoo_payloads = _mock_market_data(now_epoch)

    def ok_market(request: httpx.Request) -> httpx.Response:
        if "api.binance.com" in str(request.url):
            return httpx.Response(200, json=[
                {"symbol": "BTCUSDT", "lastPrice": "92450.50", "priceChange": "1820.25", "priceChangePercent": "2.01", "highPrice": "93100.00", "lowPrice": "90100.00", "closeTime": int(now_epoch * 1000)},
            ])
        for code, p in yahoo_payloads.items():
            encoded = code.replace("^", "%5E")
            if f"/chart/{code}" in str(request.url) or f"/chart/{encoded}" in str(request.url):
                return httpx.Response(200, json=p)
        return httpx.Response(404)

    async def real_fail_gemini(prompt: str) -> str:
        raise RuntimeError("GEMINI_API_KEY missing or invalid")

    _patch_market_and_calendar_clients(monkeypatch, ok_market, fail_handler)
    monkeypatch.setattr(market_svc, "_generate_hinglish_brief_via_gemini", real_fail_gemini)
    r_err = client.get("/v1/market/brief?refresh=true")
    assert r_err.status_code == 503
    err_body = r_err.json()
    assert err_body["status"] == "error"
    assert err_body["error"] == market_svc.BRIEF_ERROR_GEMINI_UNAVAILABLE
