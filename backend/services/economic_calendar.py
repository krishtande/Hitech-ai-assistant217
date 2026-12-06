import asyncio
import hashlib
import logging
import re
import time
from datetime import datetime, timedelta, timezone
from typing import Any, Callable, Dict, Iterable, List, Optional, Tuple
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

import httpx

from backend.config import get_settings

logger = logging.getLogger("hitech.calendar")

# Primary ForexFactory / FairEconomy weekly JSON feed.
# Verified live against nfs.faireconomy.media: ff_calendar_thisweek.json returns 200,
# whereas ff_calendar_nextweek.json / ff_calendar_next_week.json return 404 because
# FairEconomy only publishes the current week's static export (rate-limited at ~2 req / 5 min).
THIS_WEEK_FEED_URL = "https://nfs.faireconomy.media/ff_calendar_thisweek.json"
DEFAULT_FEED_TIMEOUT_SECONDS = 8.0
CACHE_TTL_SECONDS = 15 * 60       # 15 minutes
STALE_CACHE_TTL_SECONDS = 6 * 3600  # 6 hours
FRED_CACHE_TTL_SECONDS = 60 * 60  # 1 hour
FRED_OBSERVATIONS_URL = "https://api.stlouisfed.org/fred/series/observations"
CALENDAR_ERROR_UNAVAILABLE = "CALENDAR_UNAVAILABLE"

try:
    _IST_TZ = ZoneInfo("Asia/Kolkata")
except ZoneInfoNotFoundError:
    _IST_TZ = timezone(timedelta(hours=5, minutes=30), name="Asia/Kolkata")

_CURRENCY_ALIAS_MAP = {
    "ALL": "ALL",
    "USD": "USD",
    "US": "USD",
    "UNITED STATES": "USD",
    "EUR": "EUR",
    "EMU": "EUR",
    "EURO ZONE": "EUR",
    "EUROZONE": "EUR",
    "GBP": "GBP",
    "UK": "GBP",
    "UNITED KINGDOM": "GBP",
    "JPY": "JPY",
    "JP": "JPY",
    "JAPAN": "JPY",
    "INR": "INR",
    "IN": "INR",
    "INDIA": "INR",
    "AUD": "AUD",
    "AU": "AUD",
    "AUSTRALIA": "AUD",
    "CAD": "CAD",
    "CA": "CAD",
    "CANADA": "CAD",
    "CHF": "CHF",
    "CH": "CHF",
    "SWITZERLAND": "CHF",
    "NZD": "NZD",
    "NZ": "NZD",
    "NEW ZEALAND": "NZD",
    "CNY": "CNY",
    "CN": "CNY",
    "CHINA": "CNY",
}

_IMPACT_MAP = {
    "high": "High",
    "medium": "Medium",
    "low": "Low",
    "holiday": "Holiday",
    "non-economic": "Holiday",
}

# Mapping from key US release patterns (evaluated in order) to FRED series specs:
# (key, regex, series_id, units, formatter)
_FRED_US_SERIES_SPECS: List[
    Tuple[str, re.Pattern[str], str, str, Callable[[float], str]]
] = [
    (
        "Core CPI",
        re.compile(r"\bcore\s+cpi\b", re.IGNORECASE),
        "CPILFESL",
        "pc1",
        lambda v: f"{v:.2f}% YoY",
    ),
    (
        "CPI",
        re.compile(r"\bcpi\b|\bconsumer\s+price\s+index\b", re.IGNORECASE),
        "CPIAUCSL",
        "pc1",
        lambda v: f"{v:.2f}% YoY",
    ),
    (
        "NFP",
        re.compile(r"\bnon[-\s]?farm\b|\bpayrolls?\b", re.IGNORECASE),
        "PAYEMS",
        "chg",
        lambda v: f"{v:+.0f}K",
    ),
    (
        "Unemployment",
        re.compile(r"\bunemployment\s+rate\b", re.IGNORECASE),
        "UNRATE",
        "lin",
        lambda v: f"{v:.1f}%",
    ),
    (
        "GDP",
        re.compile(r"\bgdp\b|\bgross\s+domestic\s+product\b", re.IGNORECASE),
        "A191RL1Q225SBEA",
        "lin",
        lambda v: f"{v:.1f}% QoQ",
    ),
    (
        "Fed funds target",
        re.compile(
            r"\bfederal\s+funds\b|\bfed\s+funds\b|\bfomc\s+statement\b",
            re.IGNORECASE,
        ),
        "DFEDTARU",
        "lin",
        lambda v: f"{v:.2f}%",
    ),
]

_calendar_cache: Dict[str, Any] = {
    "events": None,
    "timestamp": 0.0,
    "fetched_at": None,
}
_fred_cache: Dict[str, Tuple[float, Dict[str, str]]] = {}
_fetch_lock: Optional[asyncio.Lock] = None


def _get_lock() -> asyncio.Lock:
    global _fetch_lock
    if _fetch_lock is None:
        _fetch_lock = asyncio.Lock()
    return _fetch_lock


def clear_calendar_cache() -> None:
    """Reset in-memory calendar and FRED caches (used primarily by tests)."""
    global _fetch_lock
    _calendar_cache["events"] = None
    _calendar_cache["timestamp"] = 0.0
    _calendar_cache["fetched_at"] = None
    _fred_cache.clear()
    _fetch_lock = None


def _clean_metric(raw: Any) -> Optional[str]:
    if raw is None:
        return None
    val = str(raw).strip()
    if not val or val in {"--", "null", "None", "N/A", "n/a"}:
        return None
    return val


def _normalize_currency(raw: Any) -> str:
    text = str(raw or "").strip().upper()
    if not text:
        return "USD"
    return _CURRENCY_ALIAS_MAP.get(text, text[:8])


def _normalize_impact(raw: Any) -> str:
    text = str(raw or "").strip().lower()
    return _IMPACT_MAP.get(text, "Low")


def _derive_category(title: str) -> str:
    upper = title.upper()
    if "FOMC" in upper or "FED FUNDS" in upper or "FEDERAL RESERVE" in upper:
        return "FOMC"
    if "CPI" in upper or "PCE" in upper or "PPI" in upper or "INFLATION" in upper:
        return "CPI"
    if "NON-FARM" in upper or "NONFARM" in upper or "PAYROLL" in upper or "UNEMPLOYMENT" in upper or "JOLTS" in upper:
        return "NFP"
    if "GDP" in upper:
        return "GDP"
    if any(k in upper for k in ("RATE", "MPC", "ECB", "BOE", "BOJ", "RBI", "RBA", "BOC", "SNB", "CENTRAL BANK")):
        return "CENTRAL BANK"
    return "MACRO"


def _compute_stable_id(title: str, country: str, date_raw: str) -> str:
    payload = f"{title.strip()}|{country.strip().upper()}|{date_raw.strip()}"
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()[:16]


def _parse_event_utc(date_raw: str) -> Optional[datetime]:
    raw = date_raw.strip()
    if not raw:
        return None
    if raw.endswith("Z"):
        raw = raw[:-1] + "+00:00"
    try:
        dt = datetime.fromisoformat(raw)
    except ValueError:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _compute_status_and_minutes(
    event_utc: datetime,
    actual: Optional[str],
    now_utc: datetime,
) -> Tuple[str, int]:
    delta_seconds = (event_utc - now_utc).total_seconds()
    minutes_to_event = int(round(delta_seconds / 60.0))

    if actual is not None:
        status = "released"
    elif delta_seconds > 0:
        status = "upcoming"
    elif delta_seconds >= -900:  # 15-minute live window once release timestamp starts
        status = "live"
    else:
        status = "released"

    return status, minutes_to_event


def _match_fred_series_key(event: Dict[str, Any]) -> Optional[Tuple[str, str, str, Callable[[float], str]]]:
    if str(event.get("currency", "")).upper() != "USD":
        return None
    title = str(event.get("title", ""))
    for _, pattern, series_id, units, formatter in _FRED_US_SERIES_SPECS:
        if pattern.search(title):
            return series_id, units, title, formatter
    return None


def parse_feed_event(
    item: Dict[str, Any],
    now_utc: Optional[datetime] = None,
) -> Optional[Dict[str, Any]]:
    """Parse a single FairEconomy/ForexFactory event dictionary into canonical schema."""
    if not isinstance(item, dict):
        return None

    title = str(item.get("title") or "").strip()
    date_raw = str(item.get("date") or "").strip()
    country_raw = str(item.get("currency") or item.get("country") or "").strip()
    if not title or not date_raw:
        return None

    event_utc = _parse_event_utc(date_raw)
    if event_utc is None:
        return None

    ref_now = (now_utc or datetime.now(timezone.utc)).astimezone(timezone.utc)
    actual = _clean_metric(item.get("actual"))
    status, minutes_to_event = _compute_status_and_minutes(event_utc, actual, ref_now)
    ist_dt = event_utc.astimezone(_IST_TZ)

    return {
        "id": _compute_stable_id(title, country_raw, date_raw),
        "title": title,
        "currency": _normalize_currency(country_raw),
        "impact": _normalize_impact(item.get("impact")),
        "utcDatetime": event_utc.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "istDatetime": ist_dt.isoformat(),
        "forecast": _clean_metric(item.get("forecast")),
        "previous": _clean_metric(item.get("previous")),
        "actual": actual,
        "status": status,
        "minutesToEvent": minutes_to_event,
        "category": _derive_category(title),
        "latestReleased": item.get("latestReleased"),
    }


def _refresh_dynamic_fields(
    events: List[Dict[str, Any]],
    now_utc: datetime,
) -> List[Dict[str, Any]]:
    refreshed: List[Dict[str, Any]] = []
    for ev in events:
        event_utc = _parse_event_utc(str(ev.get("utcDatetime", "")))
        copy = dict(ev)
        if event_utc is not None:
            status, minutes_to_event = _compute_status_and_minutes(
                event_utc,
                copy.get("actual"),
                now_utc,
            )
            copy["status"] = status
            copy["minutesToEvent"] = minutes_to_event
        refreshed.append(copy)
    return refreshed


async def _fetch_json_with_retry(
    client: httpx.AsyncClient,
    url: str,
    *,
    allow_404: bool = False,
) -> Optional[List[Dict[str, Any]]]:
    """GET JSON list from URL, retrying once on transient failures or rate-limits."""
    headers = {
        "User-Agent": "HiTech-Sovereign-Calendar/1.0 (+https://github.com)",
        "Accept": "application/json",
    }
    last_exc: Optional[Exception] = None

    for attempt in range(2):
        try:
            resp = await client.get(url, headers=headers)
            if allow_404 and resp.status_code == 404:
                logger.info("Optional calendar feed %s returned 404; skipping.", url)
                return []
            if resp.status_code != 200:
                raise RuntimeError(f"HTTP {resp.status_code} from {url}")
            data = resp.json()
            if not isinstance(data, list):
                raise ValueError(f"Expected JSON array from {url}")
            return [row for row in data if isinstance(row, dict)]
        except Exception as exc:
            last_exc = exc
            if attempt == 0:
                logger.warning("Calendar feed fetch attempt 1 failed (%s): %s; retrying once.", url, exc)
                await asyncio.sleep(0.25)

    assert last_exc is not None
    raise last_exc


def _get_configured_feed_urls() -> List[Tuple[str, bool]]:
    """Return list of (url, allow_404) feed sources."""
    settings = get_settings()
    urls: List[Tuple[str, bool]] = [(THIS_WEEK_FEED_URL, False)]
    next_week_url = (settings.ECONOMIC_CALENDAR_NEXT_WEEK_URL or "").strip()
    if next_week_url and next_week_url != THIS_WEEK_FEED_URL:
        urls.append((next_week_url, True))
    return urls


async def _fetch_fred_latest(
    client: httpx.AsyncClient,
    series_id: str,
    units: str,
    formatter: Callable[[float], str],
    api_key: str,
    now_epoch: float,
) -> Optional[Dict[str, str]]:
    cache_key = f"{series_id}:{units}"
    cached = _fred_cache.get(cache_key)
    if cached and (now_epoch - cached[0]) < FRED_CACHE_TTL_SECONDS:
        return dict(cached[1])

    params = {
        "series_id": series_id,
        "api_key": api_key,
        "file_type": "json",
        "sort_order": "desc",
        "limit": 5,
        "units": units,
    }
    try:
        resp = await client.get(FRED_OBSERVATIONS_URL, params=params)
        if resp.status_code != 200:
            logger.debug("FRED %s returned HTTP %s", series_id, resp.status_code)
            return None
        payload = resp.json()
        observations = payload.get("observations") or []
        for obs in observations:
            raw_val = str(obs.get("value", "")).strip()
            period = str(obs.get("date", "")).strip()
            if not raw_val or raw_val == "." or not period:
                continue
            try:
                num = float(raw_val)
            except ValueError:
                continue
            latest = {"value": formatter(num), "period": period}
            _fred_cache[cache_key] = (now_epoch, latest)
            return dict(latest)
    except Exception as exc:
        logger.debug("FRED fetch failed for %s: %s", series_id, exc)
    return None


async def _enrich_with_fred(
    client: httpx.AsyncClient,
    events: List[Dict[str, Any]],
    api_key: Optional[str],
    now_epoch: float,
) -> None:
    if not api_key or not events:
        return

    needed: Dict[str, Tuple[str, str, Callable[[float], str]]] = {}
    matched_indices: List[Tuple[int, str, str]] = []

    for idx, ev in enumerate(events):
        spec = _match_fred_series_key(ev)
        if spec is None:
            continue
        series_id, units, _, formatter = spec
        needed[f"{series_id}:{units}"] = (series_id, units, formatter)
        matched_indices.append((idx, series_id, units))

    if not needed:
        return

    tasks = []
    keys = list(needed.keys())
    for key in keys:
        series_id, units, formatter = needed[key]
        tasks.append(_fetch_fred_latest(client, series_id, units, formatter, api_key, now_epoch))

    results = await asyncio.gather(*tasks, return_exceptions=True)
    series_map: Dict[str, Optional[Dict[str, str]]] = {}
    for key, res in zip(keys, results):
        series_map[key] = res if isinstance(res, dict) else None

    for idx, series_id, units in matched_indices:
        latest = series_map.get(f"{series_id}:{units}")
        if latest is not None:
            events[idx]["latestReleased"] = dict(latest)


def filter_calendar_events(
    events: Iterable[Dict[str, Any]],
    *,
    impact: Optional[str] = None,
    currency: Optional[str] = None,
    days: Optional[int] = None,
    now_utc: Optional[datetime] = None,
) -> List[Dict[str, Any]]:
    """Apply optional API-level impact, currency, and day-horizon filters."""
    impact_set = {
        part.strip().lower()
        for part in (impact or "").split(",")
        if part.strip()
    }
    currency_set = {
        part.strip().upper()
        for part in (currency or "").split(",")
        if part.strip()
    }

    ref_now = (now_utc or datetime.now(timezone.utc)).astimezone(timezone.utc)
    start_cutoff: Optional[datetime] = None
    end_cutoff: Optional[datetime] = None
    if days is not None:
        clamped_days = max(0, int(days))
        start_cutoff = ref_now.replace(hour=0, minute=0, second=0, microsecond=0)
        end_cutoff = (
            start_cutoff + timedelta(days=1)
            if clamped_days == 0
            else ref_now + timedelta(days=clamped_days)
        )

    filtered: List[Dict[str, Any]] = []
    for ev in events:
        if impact_set and str(ev.get("impact", "")).lower() not in impact_set:
            continue
        if currency_set and str(ev.get("currency", "")).upper() not in currency_set:
            continue
        if start_cutoff is not None and end_cutoff is not None:
            ev_utc = _parse_event_utc(str(ev.get("utcDatetime", "")))
            if ev_utc is None or ev_utc < start_cutoff or ev_utc > end_cutoff:
                continue
        filtered.append(ev)

    return filtered


async def get_economic_calendar(
    force_refresh: bool = False,
    *,
    impact: Optional[str] = None,
    currency: Optional[str] = None,
    days: Optional[int] = None,
    now_utc: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Fetch, cache, and optionally filter live ForexFactory economic calendar events."""
    settings = get_settings()
    fresh_ttl = float(getattr(settings, "ECONOMIC_CALENDAR_CACHE_TTL_SECONDS", CACHE_TTL_SECONDS))
    stale_ttl = float(getattr(settings, "ECONOMIC_CALENDAR_STALE_TTL_SECONDS", STALE_CACHE_TTL_SECONDS))
    timeout_seconds = float(getattr(settings, "ECONOMIC_CALENDAR_TIMEOUT_SECONDS", DEFAULT_FEED_TIMEOUT_SECONDS))

    now_epoch = time.time()
    ref_now = (now_utc or datetime.fromtimestamp(now_epoch, tz=timezone.utc)).astimezone(timezone.utc)

    # Fast path: fresh in-memory cache
    cached_events = _calendar_cache["events"]
    cache_age = now_epoch - float(_calendar_cache["timestamp"])
    if not force_refresh and cached_events is not None and cache_age < fresh_ttl:
        fresh_list = _refresh_dynamic_fields(cached_events, ref_now)
        filtered = filter_calendar_events(
            fresh_list,
            impact=impact,
            currency=currency,
            days=days,
            now_utc=ref_now,
        )
        return {
            "status": "ok",
            "events": filtered,
            "stale": False,
            "fetchedAt": _calendar_cache["fetched_at"],
            "error": None,
        }

    lock = _get_lock()
    async with lock:
        # Double-check after acquiring lock in case another coroutine just refreshed
        now_epoch = time.time()
        ref_now = (now_utc or datetime.fromtimestamp(now_epoch, tz=timezone.utc)).astimezone(timezone.utc)
        cached_events = _calendar_cache["events"]
        cache_age = now_epoch - float(_calendar_cache["timestamp"])
        if not force_refresh and cached_events is not None and cache_age < fresh_ttl:
            fresh_list = _refresh_dynamic_fields(cached_events, ref_now)
            filtered = filter_calendar_events(
                fresh_list,
                impact=impact,
                currency=currency,
                days=days,
                now_utc=ref_now,
            )
            return {
                "status": "ok",
                "events": filtered,
                "stale": False,
                "fetchedAt": _calendar_cache["fetched_at"],
                "error": None,
            }

        try:
            feed_urls = _get_configured_feed_urls()
            async with httpx.AsyncClient(timeout=timeout_seconds, follow_redirects=True) as client:
                raw_rows: List[Dict[str, Any]] = []
                for idx, (url, allow_404) in enumerate(feed_urls):
                    rows = await _fetch_json_with_retry(client, url, allow_404=allow_404)
                    if rows:
                        raw_rows.extend(rows)
                    elif idx == 0 and not raw_rows:
                        # Empty list on primary feed is still valid JSON, keep going cleanly
                        pass

                deduped: Dict[str, Dict[str, Any]] = {}
                for row in raw_rows:
                    parsed = parse_feed_event(row, now_utc=ref_now)
                    if parsed is None:
                        continue
                    eid = parsed["id"]
                    existing = deduped.get(eid)
                    if existing is None or (existing.get("actual") is None and parsed.get("actual") is not None):
                        deduped[eid] = parsed

                sorted_events = sorted(
                    deduped.values(),
                    key=lambda item: (item["utcDatetime"], item["currency"], item["title"]),
                )

                fred_key = settings.get_sanitized_fred_key() if hasattr(settings, "get_sanitized_fred_key") else None
                await _enrich_with_fred(client, sorted_events, fred_key, now_epoch)

            fetched_at_iso = ref_now.strftime("%Y-%m-%dT%H:%M:%SZ")
            _calendar_cache["events"] = [dict(e) for e in sorted_events]
            _calendar_cache["timestamp"] = now_epoch
            _calendar_cache["fetched_at"] = fetched_at_iso

            filtered = filter_calendar_events(
                sorted_events,
                impact=impact,
                currency=currency,
                days=days,
                now_utc=ref_now,
            )
            return {
                "status": "ok",
                "events": filtered,
                "stale": False,
                "fetchedAt": fetched_at_iso,
                "error": None,
            }

        except Exception as exc:
            logger.warning("Economic calendar feed unavailable: %s", exc)
            cached_events = _calendar_cache["events"]
            cache_age = now_epoch - float(_calendar_cache["timestamp"])
            if cached_events is not None and cache_age <= stale_ttl:
                stale_list = _refresh_dynamic_fields(cached_events, ref_now)
                filtered = filter_calendar_events(
                    stale_list,
                    impact=impact,
                    currency=currency,
                    days=days,
                    now_utc=ref_now,
                )
                return {
                    "status": "ok",
                    "events": filtered,
                    "stale": True,
                    "fetchedAt": _calendar_cache["fetched_at"],
                    "error": None,
                }

            return {
                "status": "error",
                "events": [],
                "stale": False,
                "fetchedAt": None,
                "error": CALENDAR_ERROR_UNAVAILABLE,
            }


async def fetch_economic_calendar(force_refresh: bool = False) -> List[Dict[str, Any]]:
    """Backwards-compatible wrapper returning event rows (empty list on unavailability)."""
    result = await get_economic_calendar(force_refresh=force_refresh)
    return list(result.get("events") or [])
