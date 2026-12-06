from datetime import datetime, timedelta, timezone
import json
from typing import Any, Dict, List

from fastapi.testclient import TestClient
import httpx
import pytest

import backend.config as config_mod
import backend.main as main_mod
import backend.services.economic_calendar as ec
from backend.services.limiter import reset_rate_limiters


def _make_sample_feed(ref_now: datetime) -> List[Dict[str, Any]]:
    # ref_now is UTC; include events across statuses, impacts, currencies, and US FRED series
    t_cpi = (ref_now + timedelta(days=2)).astimezone(timezone(timedelta(hours=-5)))
    t_future_90m = (ref_now + timedelta(minutes=90)).astimezone(timezone(timedelta(hours=-5)))
    t_live_5m = ref_now - timedelta(minutes=5)
    t_past_45m = ref_now - timedelta(minutes=45)
    t_future_3d = ref_now + timedelta(days=3)
    t_future_10d = ref_now + timedelta(days=10)

    return [
        {
            "title": "CPI y/y",
            "country": "USD",
            "date": t_cpi.isoformat(),
            "impact": "High",
            "forecast": "2.7%",
            "previous": "2.6%",
            "actual": "",
        },
        {
            "title": "Core CPI m/m",
            "country": "USD",
            "date": t_future_90m.isoformat(),
            "impact": "High",
            "forecast": "0.3%",
            "previous": "0.3%",
        },
        {
            "title": "Non-Farm Employment Change",
            "country": "USD",
            "date": t_live_5m.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "High",
            "forecast": "185K",
            "previous": "170K",
            "actual": "",
        },
        {
            "title": "Unemployment Rate",
            "country": "USD",
            "date": t_past_45m.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "High",
            "forecast": "4.1%",
            "previous": "4.1%",
            "actual": "",
        },
        {
            "title": "RBI Interest Rate Decision",
            "country": "INR",
            "date": t_future_3d.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "Medium",
            "forecast": "6.50%",
            "previous": "6.50%",
            "actual": "6.50%",
        },
        {
            "title": "Federal Funds Rate",
            "country": "USD",
            "date": t_future_3d.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "High",
            "forecast": "4.50%",
            "previous": "4.75%",
        },
        {
            "title": "Advance GDP q/q",
            "country": "USD",
            "date": t_future_10d.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "High",
            "forecast": "2.8%",
            "previous": "2.8%",
        },
        {
            "title": "Local Construction Orders",
            "country": "JPY",
            "date": t_future_3d.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "Low",
            "forecast": "1.2%",
            "previous": "0.8%",
        },
        {
            "title": "Bank Holiday",
            "country": "CHF",
            "date": t_future_3d.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "Holiday",
            "forecast": "",
            "previous": "",
        },
    ]


_ORIGINAL_ASYNC_CLIENT = httpx.AsyncClient


def _patch_async_client(monkeypatch: pytest.MonkeyPatch, handler):
    captured_timeouts: List[Any] = []

    class _MockAsyncClient(_ORIGINAL_ASYNC_CLIENT):
        def __init__(self, *args, **kwargs):
            captured_timeouts.append(kwargs.get("timeout"))
            kwargs["transport"] = httpx.MockTransport(handler)
            super().__init__(*args, **kwargs)

    monkeypatch.setattr(ec.httpx, "AsyncClient", _MockAsyncClient)
    return captured_timeouts


@pytest.fixture(autouse=True)
def _clean_calendar_state(monkeypatch: pytest.MonkeyPatch):
    monkeypatch.delenv("FRED_API_KEY", raising=False)
    monkeypatch.delenv("ECONOMIC_CALENDAR_NEXT_WEEK_URL", raising=False)
    ec.clear_calendar_cache()
    reset_rate_limiters()
    config_mod.reload_settings()
    yield
    ec.clear_calendar_cache()
    reset_rate_limiters()
    config_mod.reload_settings()


def test_no_curated_hardcoded_events_remain():
    assert not hasattr(ec, "_CURATED_MAJOR_EVENTS")


def test_parse_event_ist_conversion_and_stable_id():
    ref_now = datetime(2026, 12, 9, 12, 0, 0, tzinfo=timezone.utc)
    raw = {
        "title": "CPI y/y",
        "country": "USD",
        "date": "2026-12-09T08:30:00-05:00",
        "impact": "High",
        "forecast": "2.7%",
        "previous": "2.6%",
        "actual": "",
    }
    parsed_1 = ec.parse_feed_event(raw, now_utc=ref_now)
    parsed_2 = ec.parse_feed_event(dict(raw), now_utc=ref_now)

    assert parsed_1 is not None
    assert parsed_2 is not None
    assert parsed_1["id"] == parsed_2["id"]
    assert parsed_1["currency"] == "USD"
    assert parsed_1["impact"] == "High"
    assert parsed_1["utcDatetime"] == "2026-12-09T13:30:00Z"
    # EST (-05:00) 08:30 AM = 13:30 UTC = 19:00 IST (+05:30)
    assert parsed_1["istDatetime"] == "2026-12-09T19:00:00+05:30"
    assert parsed_1["actual"] is None
    assert parsed_1["status"] == "upcoming"
    assert parsed_1["minutesToEvent"] == 90

    changed = ec.parse_feed_event({**raw, "country": "CAD"}, now_utc=ref_now)
    assert changed is not None and changed["id"] != parsed_1["id"]


def test_status_transitions_upcoming_live_released():
    ref_now = datetime(2026, 12, 9, 12, 0, 0, tzinfo=timezone.utc)

    upcoming = ec.parse_feed_event(
        {
            "title": "Upcoming Release",
            "country": "USD",
            "date": (ref_now + timedelta(minutes=30)).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "Medium",
        },
        now_utc=ref_now,
    )
    assert upcoming["status"] == "upcoming"
    assert upcoming["minutesToEvent"] == 30

    live = ec.parse_feed_event(
        {
            "title": "Live Window Release",
            "country": "USD",
            "date": (ref_now - timedelta(minutes=5)).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "High",
            "actual": "",
        },
        now_utc=ref_now,
    )
    assert live["status"] == "live"
    assert live["minutesToEvent"] == -5

    released_by_time = ec.parse_feed_event(
        {
            "title": "Past Window Release",
            "country": "USD",
            "date": (ref_now - timedelta(minutes=30)).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "Low",
        },
        now_utc=ref_now,
    )
    assert released_by_time["status"] == "released"
    assert released_by_time["minutesToEvent"] == -30

    released_with_actual = ec.parse_feed_event(
        {
            "title": "Early Actual Release",
            "country": "EUR",
            "date": (ref_now - timedelta(minutes=1)).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "impact": "High",
            "actual": "2.3%",
        },
        now_utc=ref_now,
    )
    assert released_with_actual["status"] == "released"
    assert released_with_actual["actual"] == "2.3%"


@pytest.mark.asyncio
async def test_retry_once_8s_timeout_and_no_substring_filtering(monkeypatch: pytest.MonkeyPatch):
    ref_now = datetime(2026, 12, 7, 10, 0, 0, tzinfo=timezone.utc)
    feed_calls = 0

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal feed_calls
        if str(request.url) == ec.THIS_WEEK_FEED_URL:
            feed_calls += 1
            if feed_calls == 1:
                raise httpx.ReadTimeout("Simulated 8s feed timeout", request=request)
            return httpx.Response(200, json=_make_sample_feed(ref_now))
        return httpx.Response(404)

    timeouts = _patch_async_client(monkeypatch, handler)
    result = await ec.get_economic_calendar(force_refresh=True, now_utc=ref_now)

    assert feed_calls == 2  # initial try + 1 retry
    assert timeouts[0] == 8.0
    assert result["status"] == "ok"
    assert result["stale"] is False
    assert result["error"] is None
    assert len(result["events"]) == 9  # Low & Holiday & JPY/CHF/INR all kept (no substring filter)


@pytest.mark.asyncio
async def test_15min_fresh_cache_6hr_stale_cache_and_expired_error(monkeypatch: pytest.MonkeyPatch):
    ref_now = datetime(2026, 12, 7, 10, 0, 0, tzinfo=timezone.utc)
    fake_clock = [1000.0]
    feed_should_fail = [False]
    http_calls = [0]

    monkeypatch.setattr(ec.time, "time", lambda: fake_clock[0])

    def handler(request: httpx.Request) -> httpx.Response:
        http_calls[0] += 1
        if feed_should_fail[0]:
            return httpx.Response(503, text="Upstream Down")
        return httpx.Response(200, json=_make_sample_feed(ref_now))

    _patch_async_client(monkeypatch, handler)

    # 1. Initial live fetch at t=1000
    res_live = await ec.get_economic_calendar(now_utc=ref_now)
    assert res_live["status"] == "ok"
    assert res_live["stale"] is False
    assert res_live["fetchedAt"] == "2026-12-07T10:00:00Z"
    assert len(res_live["events"]) == 9
    assert http_calls[0] == 1

    # 2. Within 15 min (t=1600 = +600s): served from fresh cache, dynamic minutesToEvent updated
    fake_clock[0] = 1600.0
    later_now = ref_now + timedelta(minutes=10)
    res_fresh = await ec.get_economic_calendar(now_utc=later_now)
    assert res_fresh["status"] == "ok"
    assert res_fresh["stale"] is False
    assert http_calls[0] == 1  # No network hit inside 15m TTL
    live_item = next(e for e in res_fresh["events"] if e["title"] == "Non-Farm Employment Change")
    assert live_item["minutesToEvent"] == -15  # -5m - 10m = -15m (boundary of live window)

    # 3. Past 15 min (t=2000 = +1000s) & feed down -> serves stale cache (up to 6 hours)
    fake_clock[0] = 2000.0
    feed_should_fail[0] = True
    res_stale = await ec.get_economic_calendar(now_utc=later_now)
    assert res_stale["status"] == "ok"
    assert res_stale["stale"] is True
    assert res_stale["fetchedAt"] == "2026-12-07T10:00:00Z"
    assert res_stale["error"] is None
    assert len(res_stale["events"]) == 9
    assert http_calls[0] == 3  # 1 try + 1 retry on feed down

    # 4. Past 6 hours (t=1000 + 21601 = 22601) & feed down -> empty list + CALENDAR_UNAVAILABLE
    fake_clock[0] = 22601.0
    res_expired = await ec.get_economic_calendar(now_utc=later_now)
    assert res_expired["status"] == "error"
    assert res_expired["events"] == []
    assert res_expired["stale"] is False
    assert res_expired["fetchedAt"] is None
    assert res_expired["error"] == ec.CALENDAR_ERROR_UNAVAILABLE


@pytest.mark.asyncio
async def test_cold_failure_never_fabricates(monkeypatch: pytest.MonkeyPatch):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(500, text="Server Error")

    _patch_async_client(monkeypatch, handler)
    res = await ec.get_economic_calendar(force_refresh=True)
    assert res == {
        "status": "error",
        "events": [],
        "stale": False,
        "fetchedAt": None,
        "error": ec.CALENDAR_ERROR_UNAVAILABLE,
    }


@pytest.mark.asyncio
async def test_fred_actuals_attached_with_key_and_skipped_without(monkeypatch: pytest.MonkeyPatch):
    ref_now = datetime(2026, 12, 7, 10, 0, 0, tzinfo=timezone.utc)
    fred_calls: List[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        url = str(request.url)
        if url.startswith(ec.THIS_WEEK_FEED_URL):
            return httpx.Response(200, json=_make_sample_feed(ref_now))
        if url.startswith(ec.FRED_OBSERVATIONS_URL):
            sid = request.url.params.get("series_id", "")
            fred_calls.append(sid)
            mapping = {
                "CPIAUCSL": [{"date": "2026-10-01", "value": "2.62"}],
                "CPILFESL": [{"date": "2026-10-01", "value": "3.28"}],
                "PAYEMS": [{"date": "2026-11-01", "value": "."}, {"date": "2026-10-01", "value": "172"}],
                "UNRATE": [{"date": "2026-11-01", "value": "4.1"}],
                "A191RL1Q225SBEA": [{"date": "2026-07-01", "value": "2.8"}],
                "DFEDTARU": [{"date": "2026-11-07", "value": "4.75"}],
            }
            return httpx.Response(200, json={"observations": mapping.get(sid, [])})
        return httpx.Response(404)

    _patch_async_client(monkeypatch, handler)

    # Without key -> silently skip FRED
    res_no_key = await ec.get_economic_calendar(force_refresh=True, now_utc=ref_now)
    assert fred_calls == []
    cpi_ev = next(e for e in res_no_key["events"] if e["title"] == "CPI y/y")
    assert cpi_ev["latestReleased"] is None

    # With FRED_API_KEY -> attach latestReleased for US releases only
    monkeypatch.setenv("FRED_API_KEY", "test_fred_key_valid_123")
    config_mod.reload_settings()
    res_with_key = await ec.get_economic_calendar(force_refresh=True, now_utc=ref_now)

    assert set(fred_calls) == {"CPIAUCSL", "CPILFESL", "PAYEMS", "UNRATE", "A191RL1Q225SBEA", "DFEDTARU"}
    events_by_title = {e["title"]: e for e in res_with_key["events"]}
    assert events_by_title["CPI y/y"]["latestReleased"] == {"value": "2.62% YoY", "period": "2026-10-01"}
    assert events_by_title["Core CPI m/m"]["latestReleased"] == {"value": "3.28% YoY", "period": "2026-10-01"}
    assert events_by_title["Non-Farm Employment Change"]["latestReleased"] == {"value": "+172K", "period": "2026-10-01"}
    assert events_by_title["Unemployment Rate"]["latestReleased"] == {"value": "4.1%", "period": "2026-11-01"}
    assert events_by_title["Advance GDP q/q"]["latestReleased"] == {"value": "2.8% QoQ", "period": "2026-07-01"}
    assert events_by_title["Federal Funds Rate"]["latestReleased"] == {"value": "4.75%", "period": "2026-11-07"}
    assert events_by_title["RBI Interest Rate Decision"]["latestReleased"] is None


@pytest.mark.asyncio
async def test_optional_next_week_merge_and_404_resilience(monkeypatch: pytest.MonkeyPatch):
    ref_now = datetime(2026, 12, 7, 10, 0, 0, tzinfo=timezone.utc)
    next_url = "https://nfs.faireconomy.media/ff_calendar_nextweek.json"
    monkeypatch.setenv("ECONOMIC_CALENDAR_NEXT_WEEK_URL", next_url)
    config_mod.reload_settings()

    def handler_404(request: httpx.Request) -> httpx.Response:
        if str(request.url) == ec.THIS_WEEK_FEED_URL:
            return httpx.Response(200, json=_make_sample_feed(ref_now)[:2])
        return httpx.Response(404)

    _patch_async_client(monkeypatch, handler_404)
    res_404 = await ec.get_economic_calendar(force_refresh=True, now_utc=ref_now)
    assert res_404["status"] == "ok"
    assert len(res_404["events"]) == 2

    def handler_merged(request: httpx.Request) -> httpx.Response:
        if str(request.url) == ec.THIS_WEEK_FEED_URL:
            return httpx.Response(200, json=_make_sample_feed(ref_now)[:2])
        if str(request.url) == next_url:
            return httpx.Response(
                200,
                json=[
                    {
                        "title": "Next Week ECB Decision",
                        "country": "EUR",
                        "date": (ref_now + timedelta(days=6)).strftime("%Y-%m-%dT%H:%M:%SZ"),
                        "impact": "High",
                    }
                ],
            )
        return httpx.Response(404)

    _patch_async_client(monkeypatch, handler_merged)
    res_merged = await ec.get_economic_calendar(force_refresh=True, now_utc=ref_now)
    assert len(res_merged["events"]) == 3
    assert any(e["title"] == "Next Week ECB Decision" for e in res_merged["events"])


def test_api_endpoint_filters_and_unavailable_contract(monkeypatch: pytest.MonkeyPatch):
    ref_now = datetime.now(timezone.utc)

    def handler_ok(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=_make_sample_feed(ref_now))

    _patch_async_client(monkeypatch, handler_ok)
    client = TestClient(main_mod.app)

    resp = client.get("/v1/market/economic-calendar?impact=high,medium&currency=USD,INR&days=7")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["stale"] is False
    assert body["error"] is None
    assert isinstance(body["fetchedAt"], str)

    titles = {e["title"] for e in body["events"]}
    # USD/INR High/Medium within 7 days kept; 10-day GDP, Low JPY, Holiday CHF excluded
    assert "CPI y/y" in titles
    assert "Non-Farm Employment Change" in titles
    assert "Unemployment Rate" in titles
    assert "RBI Interest Rate Decision" in titles
    assert "Federal Funds Rate" in titles
    assert "Advance GDP q/q" not in titles
    assert "Local Construction Orders" not in titles
    assert "Bank Holiday" not in titles

    # When feed fails & cache cleared, API returns empty list + error code cleanly
    ec.clear_calendar_cache()

    def handler_fail(request: httpx.Request) -> httpx.Response:
        return httpx.Response(503)

    _patch_async_client(monkeypatch, handler_fail)
    resp_err = client.get("/v1/market/economic-calendar?refresh=true")
    assert resp_err.status_code == 200
    err_body = resp_err.json()
    assert err_body["status"] == "error"
    assert err_body["events"] == []
    assert err_body["error"] == ec.CALENDAR_ERROR_UNAVAILABLE
