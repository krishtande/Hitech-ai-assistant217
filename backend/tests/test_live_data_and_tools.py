import asyncio
import json
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient
from google.genai import types
import httpx
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.models import ChatMessageSchema
from backend.prompts.system import build_system_prompt
from backend.providers.gemini import GeminiProvider
from backend.services.auth import create_device_token
from backend.services.gemini_models import reset_gemini_model_discovery, verify_gemini_models
from backend.services.limiter import reset_rate_limiters
from backend.services.live_data import (
    COINGECKO_MONTHLY_QUOTA,
    SYMBOL_REGISTRY,
    TROY_OUNCE_IN_GRAMS,
    clear_live_data_caches,
    clear_symbol_resolution_cache,
    compute_gold_inr_parity,
    execute_market_tool,
    fetch_quotes,
    reset_rate_limiters_and_quotas,
    resolve_static_symbol,
    resolve_symbol_async,
    set_cached_quote_epoch_for_test,
    startup_probe,
)
from backend.services.live_data.cache_poller import (
    get_active_watched_symbols,
    register_watcher,
    unregister_watcher,
)
from backend.services.query_router import classify_query, classify_query_regex

_ORIG_ASYNC_CLIENT = httpx.AsyncClient


@pytest.fixture(autouse=True)
def _clean_live_data_env(monkeypatch: pytest.MonkeyPatch):
    for key in (
        "GEMINI_API_KEY",
        "COINGECKO_DEMO_KEY",
        "TWELVEDATA_KEY",
        "FINNHUB_KEY",
        "FRED_API_KEY",
        "LLM_PROVIDER",
    ):
        monkeypatch.delenv(key, raising=False)
    monkeypatch.setitem(config_mod.Settings.model_config, "env_file", None)
    clear_live_data_caches()
    clear_symbol_resolution_cache()
    reset_rate_limiters_and_quotas()
    reset_rate_limiters()
    reset_gemini_model_discovery()
    config_mod.reload_settings()
    yield
    monkeypatch.undo()
    clear_live_data_caches()
    clear_symbol_resolution_cache()
    reset_rate_limiters_and_quotas()
    reset_rate_limiters()
    reset_gemini_model_discovery()
    config_mod.reload_settings()


def _patch_httpx(monkeypatch: pytest.MonkeyPatch, handler):
    class _MockAsyncClient(_ORIG_ASYNC_CLIENT):
        def __init__(self, *args, **kwargs):
            kwargs["transport"] = httpx.MockTransport(handler)
            super().__init__(*args, **kwargs)

    monkeypatch.setattr(httpx, "AsyncClient", _MockAsyncClient)


def _yahoo_chart_payload(sym: str, price: float, prev: float, now_epoch: float, *, market_state: str = "REGULAR", delayed_by: int = 0):
    return {
        "chart": {
            "result": [
                {
                    "meta": {
                        "symbol": sym,
                        "regularMarketPrice": price,
                        "chartPreviousClose": prev,
                        "regularMarketDayHigh": price * 1.01,
                        "regularMarketDayLow": price * 0.99,
                        "regularMarketOpen": prev,
                        "regularMarketTime": now_epoch - 10,
                        "marketState": market_state,
                        "exchangeDataDelayedBy": delayed_by,
                    },
                    "timestamp": [int(now_epoch - 600), int(now_epoch - 300), int(now_epoch)],
                    "indicators": {
                        "quote": [
                            {
                                "open": [prev, price * 0.995, price * 0.998],
                                "high": [price, price * 1.005, price * 1.01],
                                "low": [prev * 0.99, price * 0.99, price * 0.992],
                                "close": [prev, price * 0.999, price],
                                "volume": [1000, 1200, 1500],
                            }
                        ]
                    },
                }
            ]
        }
    }


def test_symbol_registry_completeness_and_multilingual_aliases():
    required_canonicals = {
        "BTC", "ETH", "BNB", "SOL", "XRP", "DOGE",
        "USDINR", "EURUSD", "GBPUSD", "USDJPY", "AUDUSD", "USDCAD", "EURINR",
        "XAUUSD", "XAGUSD", "WTI", "BRENT", "NATGAS",
        "NIFTY50", "SENSEX", "BANKNIFTY", "SP500", "NASDAQ100", "DOW", "FTSE", "NIKKEI", "DAX",
        "DXY", "VIX", "US10Y",
        "RELIANCE", "TCS", "INFY", "HDFCBANK", "ICICIBANK", "SBIN",
        "AAPL", "MSFT", "NVDA", "TSLA", "GOOGL", "AMZN",
    }
    assert required_canonicals.issubset(SYMBOL_REGISTRY.keys())

    assert resolve_static_symbol("sone ka rate").canonical == "XAUUSD"
    assert resolve_static_symbol("सोने का भाव").canonical == "XAUUSD"
    assert resolve_static_symbol("chandi ka bhav").canonical == "XAGUSD"
    assert resolve_static_symbol("dollar rupee").canonical == "USDINR"
    assert resolve_static_symbol("nifty 50").canonical == "NIFTY50"
    assert resolve_static_symbol("nifty").canonical == "NIFTY50"
    assert resolve_static_symbol("crude oil").canonical == "WTI"
    assert resolve_static_symbol("bitcoin").canonical == "BTC"
    assert resolve_static_symbol("reliance").canonical == "RELIANCE"
    assert resolve_static_symbol("unknownxyz999") is None


@pytest.mark.asyncio
async def test_unknown_symbol_resolution_yahoo_search_and_llm_disambiguation(monkeypatch: pytest.MonkeyPatch):
    def search_handler(request: httpx.Request) -> httpx.Response:
        q = request.url.params.get("q", "")
        if "zomato" in q.lower():
            return httpx.Response(200, json={
                "quotes": [
                    {"symbol": "ETERNAL.NS", "shortname": "Eternal Ltd", "quoteType": "EQUITY", "exchange": "NSI"},
                    {"symbol": "ZOMATO.BO", "shortname": "Zomato BSE", "quoteType": "EQUITY", "exchange": "BOM"},
                ]
            })
        return httpx.Response(200, json={"quotes": []})

    _patch_httpx(monkeypatch, search_handler)
    mock_client = MagicMock()
    mock_client.models.generate_content.return_value = SimpleNamespace(text='{"symbol": "ETERNAL.NS"}')

    spec = await resolve_symbol_async("zomato", llm_client=mock_client)
    assert spec is not None
    assert spec.yahoo_symbol == "ETERNAL.NS"
    assert spec.category == "indian_stock"
    mock_client.models.generate_content.assert_called_once()

    # Truly unknown symbol returns None cleanly
    missing = await resolve_symbol_async("zzzznotreal999", llm_client=mock_client)
    assert missing is None


@pytest.mark.asyncio
async def test_crypto_provider_fallback_binance_451_to_data_host_then_coingecko_then_yahoo(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796650000.0
    monkeypatch.setenv("COINGECKO_DEMO_KEY", "cg-demo-secret-key")
    config_mod.reload_settings()

    scenario = {"mode": "data_host"}
    seen_cg_headers = {}

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "api.binance.com" in url:
            return httpx.Response(451, json={"code": 0, "msg": "Restricted location"})
        if "data-api.binance.vision" in url:
            if scenario["mode"] == "data_host":
                return httpx.Response(200, json={
                    "symbol": "BTCUSDT", "lastPrice": "94100.50", "priceChange": "1100.50",
                    "priceChangePercent": "1.18", "highPrice": "94500.00", "lowPrice": "92800.00",
                    "openPrice": "93000.00", "prevClosePrice": "93000.00",
                    "closeTime": int(now_epoch * 1000),
                })
            return httpx.Response(503)
        if "api.coingecko.com" in url:
            seen_cg_headers.update(dict(request.headers))
            if scenario["mode"] == "coingecko":
                return httpx.Response(200, json=[{
                    "id": "bitcoin",
                    "current_price": 94250.0,
                    "price_change_24h": 1250.0,
                    "price_change_percentage_24h": 1.34,
                    "high_24h": 94600.0,
                    "low_24h": 92900.0,
                }])
            return httpx.Response(429)
        if "query2.finance.yahoo.com" in url and "BTC-USD" in url:
            return httpx.Response(200, json=_yahoo_chart_payload("BTC-USD", 94300.0, 93100.0, now_epoch))
        return httpx.Response(404)

    _patch_httpx(monkeypatch, handler)

    # 1. api.binance.com returns 451 -> data-api.binance.vision succeeds
    r1 = await fetch_quotes(["BTC"], now_epoch_override=now_epoch)
    assert r1["quotes"][0]["source"] == "Binance Data"
    assert r1["quotes"][0]["price"] == 94100.5

    # 2. Both Binance hosts fail -> CoinGecko succeeds with demo key header & attribution
    clear_live_data_caches()
    scenario["mode"] = "coingecko"
    r2 = await fetch_quotes(["BTC"], force_refresh=True, now_epoch_override=now_epoch)
    assert r2["quotes"][0]["source"] == "CoinGecko"
    assert r2["quotes"][0]["attribution"] == "Data provided by CoinGecko"
    assert seen_cg_headers.get("x-cg-demo-api-key") == "cg-demo-secret-key"
    assert COINGECKO_MONTHLY_QUOTA.usage()["used"] == 1

    # 3. Binance & CoinGecko fail -> Yahoo BTC-USD answers
    clear_live_data_caches()
    scenario["mode"] = "yahoo"
    r3 = await fetch_quotes(["BTC"], force_refresh=True, now_epoch_override=now_epoch)
    assert r3["quotes"][0]["source"] == "Yahoo Finance"
    assert r3["quotes"][0]["price"] == 94300.0


@pytest.mark.asyncio
async def test_non_crypto_fallback_yahoo_to_twelvedata_to_finnhub(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796650000.0
    monkeypatch.setenv("TWELVEDATA_KEY", "td-test-key")
    monkeypatch.setenv("FINNHUB_KEY", "fh-test-key")
    config_mod.reload_settings()

    mode = {"td_fail": False}

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "query2.finance.yahoo.com" in url:
            return httpx.Response(503)
        if "api.twelvedata.com" in url:
            if mode["td_fail"]:
                return httpx.Response(429)
            return httpx.Response(200, json={
                "symbol": "AAPL", "close": "242.50", "change": "3.10", "percent_change": "1.29",
                "high": "243.00", "low": "239.00", "open": "239.50", "previous_close": "239.40",
                "timestamp": int(now_epoch - 5), "is_market_open": True,
            })
        if "finnhub.io" in url:
            return httpx.Response(200, json={
                "c": 243.10, "d": 3.70, "dp": 1.55, "h": 244.00, "l": 239.00,
                "o": 239.50, "pc": 239.40, "t": int(now_epoch - 5),
            })
        return httpx.Response(404)

    _patch_httpx(monkeypatch, handler)

    # Yahoo fails -> Twelve Data answers
    r_td = await fetch_quotes(["AAPL"], now_epoch_override=now_epoch)
    assert r_td["quotes"][0]["source"] == "Twelve Data"
    assert r_td["quotes"][0]["price"] == 242.5

    # Twelve Data fails -> Finnhub answers for US stock
    clear_live_data_caches()
    mode["td_fail"] = True
    r_fh = await fetch_quotes(["AAPL"], force_refresh=True, now_epoch_override=now_epoch)
    assert r_fh["quotes"][0]["source"] == "Finnhub"
    assert r_fh["quotes"][0]["price"] == 243.1


@pytest.mark.asyncio
async def test_shared_cache_dedup_and_60s_stale_flag(monkeypatch: pytest.MonkeyPatch):
    t0 = 1796650000.0
    call_counter = {"binance": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        if "api.binance.com" in str(request.url):
            call_counter["binance"] += 1
            if call_counter["binance"] == 1:
                return httpx.Response(200, json={
                    "symbol": "BTCUSDT", "lastPrice": "95000.00", "priceChange": "1000.00",
                    "priceChangePercent": "1.06", "highPrice": "95500.00", "lowPrice": "93800.00",
                    "closeTime": int(t0 * 1000),
                })
            return httpx.Response(503)
        return httpx.Response(503)

    _patch_httpx(monkeypatch, handler)

    # 10 concurrent users cost only ONE upstream Binance call
    batch_results = await asyncio.gather(
        *[fetch_quotes(["BTC"], now_epoch_override=t0) for _ in range(10)]
    )
    assert call_counter["binance"] == 1
    assert all(res["quotes"][0]["marketState"] == "LIVE" for res in batch_results)

    # Advance > 60s and upstream fails -> cache is served flagged STALE (never LIVE)
    set_cached_quote_epoch_for_test("BTC", fetched_epoch=t0 - 75.0, tick_epoch=t0 - 75.0)
    stale_res = await fetch_quotes(["BTC"], force_refresh=True, now_epoch_override=t0)
    assert stale_res["stale"] is True
    assert stale_res["quotes"][0]["marketState"] == "STALE"
    assert stale_res["quotes"][0]["price"] == 95000.0


@pytest.mark.asyncio
async def test_gold_in_rupees_international_parity_computation(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796650000.0

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "GC=F" in url:
            return httpx.Response(200, json=_yahoo_chart_payload("GC=F", 2700.0, 2680.0, now_epoch))
        if "INR=X" in url:
            return httpx.Response(200, json=_yahoo_chart_payload("INR=X", 85.0, 84.9, now_epoch))
        return httpx.Response(404)

    _patch_httpx(monkeypatch, handler)
    tool_res = await execute_market_tool("get_live_price", {"symbols": ["sone ka rate"]})
    assert tool_res["ok"] is True
    parity = tool_res["goldInrParity"]
    expected_10g = round((2700.0 * 85.0 / TROY_OUNCE_IN_GRAMS) * 10.0, 2)
    assert parity["inrPer10g"] == expected_10g
    assert "international-parity estimate" in parity["note"].lower()
    assert "jeweller or mcx" in parity["note"].lower()

    direct_parity = compute_gold_inr_parity({
        "XAUUSD": {"price": 2700.0, "source": "Yahoo Finance", "asOf": {"ist": "now"}},
        "USDINR": {"price": 85.0, "source": "Yahoo Finance"},
    })
    assert direct_parity["inrPer10g"] == expected_10g


@pytest.mark.asyncio
async def test_chat_tool_calling_bitcoin_price_and_no_google_search_mix(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796650000.0

    def market_handler(request: httpx.Request) -> httpx.Response:
        if "api.binance.com" in str(request.url):
            return httpx.Response(200, json={
                "symbol": "BTCUSDT", "lastPrice": "96420.50", "priceChange": "2140.50",
                "priceChangePercent": "2.27", "highPrice": "96800.00", "lowPrice": "94100.00",
                "openPrice": "94280.00", "prevClosePrice": "94280.00",
                "closeTime": int(now_epoch * 1000),
            })
        return httpx.Response(404)

    _patch_httpx(monkeypatch, market_handler)

    # Check prompt & router classification for 'bitcoin ki price abhi kya chal raha hai'
    assert "live price abhi nahi mil paya" in build_system_prompt().lower()
    assert classify_query_regex("bitcoin ki price abhi kya chal raha hai") == "MARKET"

    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
        SimpleNamespace(name="models/gemini-3.5-flash-lite", supported_actions=["generateContent"]),
    ]

    recorded_configs = []
    tool_calls_received = []

    def fake_generate_content(*, model, contents, config):
        # First call with TITLE_MODEL JSON classifier
        if getattr(config, "response_mime_type", None) == "application/json":
            return SimpleNamespace(text='{"category": "MARKET", "reason": "asks for live bitcoin price"}')

        recorded_configs.append(config)
        # Round 1 of chat: Gemini requests get_live_price(["BTC"])
        if len(recorded_configs) == 1:
            return SimpleNamespace(
                function_calls=[SimpleNamespace(name="get_live_price", args={"symbols": ["BTC"]})],
                text=None,
            )

        # Round 2 of chat: inspect tool response fed back & produce final reply
        last_turn = contents[-1]
        for part in getattr(last_turn, "parts", []) or []:
            fr = getattr(part, "function_response", None)
            if fr is not None:
                tool_calls_received.append((fr.name, fr.response))
        btc_q = tool_calls_received[0][1]["quotes"][0]
        return SimpleNamespace(
            function_calls=None,
            text=(
                f"Bitcoin (BTC) ki live price {btc_q['displayPrice']} hai "
                f"(24h change: {btc_q['changePercent']:+.2f}%, as of {btc_q['asOfIst']}, source: {btc_q['source']})."
            ),
        )

    mock_client.models.generate_content.side_effect = fake_generate_content
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-ToolTest")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-ToolTest", client=mock_client)
    provider.settings = settings

    chunks = []
    async for ch in provider.stream_chat(
        [ChatMessageSchema(id="1", role="user", text="bitcoin ki price abhi kya chal raha hai")]
    ):
        chunks.append(ch)

    reply = "".join(chunks)
    assert "$96,420.50" in reply
    assert "Binance" in reply
    assert "IST" in reply
    assert tool_calls_received[0][0] == "get_live_price"
    assert tool_calls_received[0][1]["quotes"][0]["symbol"] == "BTC"

    # Google Search grounding must NEVER be combined with market function tools
    tools_passed = recorded_configs[0].tools
    assert tools_passed is not None
    assert all(getattr(t, "google_search", None) is None for t in tools_passed)
    assert any(getattr(t, "function_declarations", None) for t in tools_passed)


@pytest.mark.asyncio
async def test_tool_failure_returns_live_price_abhi_nahi_mil_paya(monkeypatch: pytest.MonkeyPatch):
    def fail_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(503)

    _patch_httpx(monkeypatch, fail_handler)

    mock_client = MagicMock()
    mock_client.models.list.return_value = [
        SimpleNamespace(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
    ]

    def fake_generate_content(*, model, contents, config):
        if getattr(config, "response_mime_type", None) == "application/json":
            return SimpleNamespace(text='{"category": "MARKET", "reason": "live price"}')
        has_tool_turn = any(getattr(c, "role", None) == "tool" for c in contents if not isinstance(c, dict))
        if not has_tool_turn:
            return SimpleNamespace(
                function_calls=[SimpleNamespace(name="get_live_price", args={"symbols": ["BTC"]})],
                text=None,
            )
        # Inspect tool failure payload
        tool_resp = contents[-1].parts[0].function_response.response
        assert tool_resp["ok"] is False
        assert "live price abhi nahi mil paya" in tool_resp["message"]
        return SimpleNamespace(
            function_calls=None,
            text="Maaf kijiye, BTC ka live price abhi nahi mil paya. Kripya thodi der baad dobara check karein.",
        )

    mock_client.models.generate_content.side_effect = fake_generate_content
    settings = config_mod.Settings(_env_file=None, GEMINI_API_KEY="AIzaSyD-ToolFail")
    await verify_gemini_models(settings=settings, client=mock_client, force=True)

    provider = GeminiProvider(api_key="AIzaSyD-ToolFail", client=mock_client)
    provider.settings = settings
    chunks = [
        ch
        async for ch in provider.stream_chat(
            [ChatMessageSchema(id="1", role="user", text="bitcoin ki price abhi kya chal raha hai")]
        )
    ]
    reply = "".join(chunks)
    assert "live price abhi nahi mil paya" in reply.lower()
    assert "$" not in reply  # Never invented a price


def test_api_quote_search_history_and_stream_endpoints(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796650000.0

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "api.binance.com" in url and "/ticker/24hr" in url:
            return httpx.Response(200, json={
                "symbol": "BTCUSDT", "lastPrice": "95111.00", "priceChange": "500.00",
                "priceChangePercent": "0.53", "highPrice": "95500.00", "lowPrice": "94200.00",
                "closeTime": int(now_epoch * 1000),
            })
        if "api.binance.com" in url and "/klines" in url:
            return httpx.Response(200, json=[
                [int((now_epoch - 300) * 1000), "94900", "95100", "94850", "95000", "12.5"],
                [int(now_epoch * 1000), "95000", "95200", "94950", "95111", "15.1"],
            ])
        if "/v1/finance/search" in url:
            q_param = (request.url.params.get("q") or "").lower()
            if "reliance" in q_param:
                return httpx.Response(200, json={
                    "quotes": [
                        {"symbol": "RELIANCE.NS", "shortname": "Reliance Industries", "quoteType": "EQUITY", "exchange": "NSI"},
                    ]
                })
            return httpx.Response(200, json={"quotes": []})
        if "INR=X" in url:
            return httpx.Response(200, json=_yahoo_chart_payload("INR=X", 84.95, 84.80, now_epoch))
        if "%5ENSEI" in url or "^NSEI" in url:
            return httpx.Response(200, json=_yahoo_chart_payload("^NSEI", 25810.0, 25700.0, now_epoch))
        return httpx.Response(404)

    _patch_httpx(monkeypatch, handler)
    client = TestClient(main_mod.app)

    # 1. GET /v1/market/quote
    r_quote = client.get("/v1/market/quote?symbols=BTC,USDINR,NIFTY50,ZZZZUNKNOWN")
    assert r_quote.status_code == 200
    qd = r_quote.json()
    syms = {q["symbol"]: q for q in qd["quotes"]}
    assert {"BTC", "USDINR", "NIFTY50"}.issubset(syms.keys())
    assert "ZZZZUNKNOWN" in qd["notFound"]
    assert "utc" in syms["BTC"]["asOf"] and "ist" in syms["BTC"]["asOf"]

    # > 20 symbols rejected cleanly
    too_many = ",".join(["BTC"] * 21)
    assert client.get(f"/v1/market/quote?symbols={too_many}").status_code == 400

    # 2. GET /v1/market/search
    r_search = client.get("/v1/market/search?q=reliance")
    assert r_search.status_code == 200
    assert any(item["symbol"] == "RELIANCE" for item in r_search.json()["results"])

    # 3. GET /v1/market/history
    r_hist = client.get("/v1/market/history?symbol=BTC&range=1d")
    assert r_hist.status_code == 200
    assert len(r_hist.json()["points"]) == 2
    assert client.get("/v1/market/history?symbol=UNKNOWN999&range=1d").status_code == 404


@pytest.mark.asyncio
async def test_startup_probe_and_watcher_registration(monkeypatch: pytest.MonkeyPatch):
    now_epoch = 1796650000.0

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if "api.binance.com" in url:
            return httpx.Response(200, json={
                "symbol": "BTCUSDT", "lastPrice": "95000.00", "priceChange": "100.00",
                "priceChangePercent": "0.11", "closeTime": int(now_epoch * 1000),
            })
        if "query2.finance.yahoo.com" in url:
            return httpx.Response(200, json=_yahoo_chart_payload("X", 100.0, 99.0, now_epoch))
        return httpx.Response(404)

    _patch_httpx(monkeypatch, handler)
    summary = await startup_probe()
    assert summary["crypto:binance(BTC)"] == "ok"
    assert summary["forex:yahoo(USDINR)"] == "ok"
    assert summary["commodity:yahoo(XAUUSD)"] == "ok"

    # Watcher tracking: non-crypto symbols tracked only while watchers > 0
    q = register_watcher([SYMBOL_REGISTRY["USDINR"], SYMBOL_REGISTRY["BTC"]])
    assert get_active_watched_symbols() == ["USDINR"]
    unregister_watcher([SYMBOL_REGISTRY["USDINR"], SYMBOL_REGISTRY["BTC"]], q)
    assert get_active_watched_symbols() == []


@pytest.mark.asyncio
async def test_stream_price_deltas_pushes_only_changed_prices(monkeypatch: pytest.MonkeyPatch):
    import time as _time
    from backend.services.live_data import stream_price_deltas
    from backend.services.live_data.cache_poller import put_cached_quote
    from backend.services.live_data.models import build_normalized_quote

    now_epoch = _time.time()

    def handler(request: httpx.Request) -> httpx.Response:
        if "api.binance.com" in str(request.url):
            return httpx.Response(200, json={
                "symbol": "BTCUSDT", "lastPrice": "95000.00", "priceChange": "100.00",
                "priceChangePercent": "0.11", "closeTime": int(now_epoch * 1000),
            })
        return httpx.Response(404)

    _patch_httpx(monkeypatch, handler)
    gen = stream_price_deltas(["BTC"], poll_interval_seconds=2.0)

    first_ev = await anext(gen)
    assert "event: quote" in first_ev
    assert '"price": 95000.0' in first_ev

    # Inject duplicate unchanged tick -> subscriber queue stays silent; changed price emits event
    btc_spec = SYMBOL_REGISTRY["BTC"]
    same_q = build_normalized_quote(
        spec=btc_spec, ticker="BTCUSDT", price=95000.0, change=100.0, change_percent=0.11,
        day_high=None, day_low=None, open_price=None, prev_close=94900.0,
        tick_epoch=now_epoch, fetched_epoch=now_epoch, source="Binance WebSocket",
        delayed_minutes=0, market_state="LIVE",
    )
    put_cached_quote(btc_spec, same_q, now_epoch=now_epoch)

    changed_q = build_normalized_quote(
        spec=btc_spec, ticker="BTCUSDT", price=95250.0, change=350.0, change_percent=0.37,
        day_high=None, day_low=None, open_price=None, prev_close=94900.0,
        tick_epoch=now_epoch, fetched_epoch=now_epoch, source="Binance WebSocket",
        delayed_minutes=0, market_state="LIVE",
    )
    put_cached_quote(btc_spec, changed_q, now_epoch=now_epoch)

    next_ev = await asyncio.wait_for(anext(gen), timeout=2.0)
    assert "95250.0" in next_ev
    await gen.aclose()
