import asyncio
import logging
import time
from typing import Any, Dict, List, Optional
import urllib.parse

import httpx

from backend.services.live_data.models import (
    MarketState,
    SymbolSpec,
    build_normalized_quote,
    format_as_of,
    to_float,
)
from backend.services.live_data.rate_limiter import PROVIDER_BUCKETS
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.yahoo")

YAHOO_CHART_BASE = "https://query2.finance.yahoo.com/v8/finance/chart"
YAHOO_SEARCH_URL = "https://query2.finance.yahoo.com/v1/finance/search"

_YAHOO_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    ),
    "Accept": "application/json, text/plain, */*",
}

_RANGE_CONFIG = {
    "1d": ("1d", "5m"),
    "5d": ("5d", "15m"),
    "1mo": ("1mo", "1d"),
    "3mo": ("3mo", "1d"),
    "6mo": ("6mo", "1d"),
    "1y": ("1y", "1wk"),
}


def resolve_yahoo_market_state(
    meta: Dict[str, Any],
    now_epoch: float,
    *,
    category: str = "other",
) -> tuple[MarketState, int]:
    """Normalize Yahoo chart metadata into (LIVE | DELAYED | CLOSED | STALE, delayedMinutes)."""
    delayed_raw = to_float(meta.get("exchangeDataDelayedBy"))
    delayed_minutes = max(0, int(delayed_raw)) if delayed_raw is not None else 0

    raw_state = str(meta.get("marketState") or "").strip().upper()
    reg_time = to_float(meta.get("regularMarketTime"))
    tick_age = (now_epoch - reg_time) if reg_time is not None else 0.0

    if raw_state in {"CLOSED", "POSTPOST", "PREPRE", "HALT", "HALTED"}:
        return "CLOSED", delayed_minutes

    if raw_state in {"PRE", "POST"}:
        if tick_age > 3600.0:
            return "CLOSED", delayed_minutes
        return ("DELAYED" if (delayed_minutes > 0 or tick_age > 60.0) else "LIVE"), delayed_minutes

    if raw_state == "REGULAR":
        if delayed_minutes > 0:
            return "DELAYED", delayed_minutes
        if reg_time is not None and tick_age > 60.0:
            # Never label a tick >60s old as LIVE.
            return "STALE", delayed_minutes
        return "LIVE", 0

    # Derive from trading period bounds when marketState is omitted
    periods = meta.get("currentTradingPeriod") or {}
    is_hourly_stale = reg_time is not None and tick_age > 3600.0
    for key in ("regular", "pre", "post"):
        win = periods.get(key) or {}
        start = to_float(win.get("start"))
        end = to_float(win.get("end"))
        if start is not None and end is not None and start < end and start <= now_epoch < end:
            if is_hourly_stale:
                return "CLOSED", delayed_minutes
            if delayed_minutes > 0:
                return "DELAYED", delayed_minutes
            if reg_time is not None and tick_age > 60.0:
                return "STALE", delayed_minutes
            return "LIVE", 0

    if category == "crypto" and reg_time is not None and tick_age <= 60.0:
        return ("DELAYED" if delayed_minutes > 0 else "LIVE"), delayed_minutes

    return "CLOSED", delayed_minutes


def parse_yahoo_chart(
    spec: SymbolSpec,
    code: str,
    payload: Any,
    *,
    now_epoch: float,
) -> Optional[Dict[str, Any]]:
    if not isinstance(payload, dict):
        return None
    results = (payload.get("chart") or {}).get("result") or []
    if not results or not isinstance(results[0], dict):
        return None

    result0 = results[0]
    meta = result0.get("meta") or {}
    price = to_float(meta.get("regularMarketPrice"))
    if price is None:
        return None

    prev = to_float(meta.get("chartPreviousClose"))
    if prev is None or prev <= 0:
        prev = to_float(meta.get("previousClose"))

    if prev is not None and prev > 0:
        change = price - prev
        change_pct = (change / prev) * 100.0
    else:
        change = to_float(meta.get("regularMarketChange"))
        change_pct = to_float(meta.get("regularMarketChangePercent"))

    day_high = to_float(meta.get("regularMarketDayHigh"))
    day_low = to_float(meta.get("regularMarketDayLow"))
    open_price = to_float(meta.get("regularMarketOpen"))

    quote_ind = ((result0.get("indicators") or {}).get("quote") or [{}])[0] or {}
    if day_high is None:
        highs = [to_float(h) for h in (quote_ind.get("high") or [])]
        valid_h = [h for h in highs if h is not None]
        if valid_h:
            day_high = max(valid_h)
    if day_low is None:
        lows = [to_float(l) for l in (quote_ind.get("low") or [])]
        valid_l = [l for l in lows if l is not None]
        if valid_l:
            day_low = min(valid_l)
    if open_price is None:
        opens = [to_float(o) for o in (quote_ind.get("open") or [])]
        valid_o = [o for o in opens if o is not None]
        if valid_o:
            open_price = valid_o[0]

    reg_time = to_float(meta.get("regularMarketTime"))
    tick_epoch = reg_time if reg_time is not None else now_epoch
    market_state, delayed_minutes = resolve_yahoo_market_state(
        meta,
        now_epoch,
        category=spec.category,
    )

    return build_normalized_quote(
        spec=spec,
        ticker=code,
        price=price,
        change=change,
        change_percent=change_pct,
        day_high=day_high,
        day_low=day_low,
        open_price=open_price,
        prev_close=prev,
        tick_epoch=tick_epoch,
        fetched_epoch=now_epoch,
        source="Yahoo Finance",
        delayed_minutes=delayed_minutes,
        market_state=market_state,
    )


async def fetch_yahoo_quote(
    spec: SymbolSpec,
    *,
    client: Optional[httpx.AsyncClient] = None,
    timeout_seconds: float = 6.0,
    now_epoch_override: Optional[float] = None,
) -> Optional[Dict[str, Any]]:
    candidates: List[str] = []
    if spec.yahoo_symbol:
        candidates.append(spec.yahoo_symbol)
    for alt in spec.yahoo_alt_symbols:
        if alt and alt not in candidates:
            candidates.append(alt)
    if not candidates:
        return None

    now_epoch = now_epoch_override if now_epoch_override is not None else time.time()
    owns_client = client is None
    if owns_client:
        client = httpx.AsyncClient(timeout=timeout_seconds, headers=_YAHOO_HEADERS, follow_redirects=True)

    try:
        for code in candidates:
            if not await PROVIDER_BUCKETS["yahoo"].acquire(1.0, max_wait_seconds=1.5):
                break
            url = f"{YAHOO_CHART_BASE}/{urllib.parse.quote(code, safe='=-.^')}?interval=1d"
            try:
                resp = await client.get(url)
                if resp.status_code != 200:
                    continue
                parsed = parse_yahoo_chart(spec, code, resp.json(), now_epoch=now_epoch)
                if parsed is not None:
                    return parsed
            except Exception as exc:
                logger.warning("[Yahoo] Chart failed for %s (%s): %s", spec.canonical, code, redact_secrets(str(exc)))
                continue
        return None
    finally:
        if owns_client:
            await client.aclose()


async def fetch_yahoo_quotes_batch(
    specs: List[SymbolSpec],
    *,
    timeout_seconds: float = 8.0,
    now_epoch_override: Optional[float] = None,
) -> Dict[str, Dict[str, Any]]:
    if not specs:
        return {}
    async with httpx.AsyncClient(timeout=timeout_seconds, headers=_YAHOO_HEADERS, follow_redirects=True) as client:
        results = await asyncio.gather(
            *[
                fetch_yahoo_quote(
                    spec,
                    client=client,
                    timeout_seconds=timeout_seconds,
                    now_epoch_override=now_epoch_override,
                )
                for spec in specs
            ],
            return_exceptions=True,
        )
    out: Dict[str, Dict[str, Any]] = {}
    for spec, res in zip(specs, results):
        if isinstance(res, dict):
            out[spec.canonical] = res
    return out


async def fetch_yahoo_history(
    spec: SymbolSpec,
    range_str: str = "1d",
    *,
    timeout_seconds: float = 6.0,
) -> List[Dict[str, Any]]:
    code = spec.yahoo_symbol or (spec.yahoo_alt_symbols[0] if spec.yahoo_alt_symbols else None)
    if not code:
        return []
    yahoo_range, interval = _RANGE_CONFIG.get(range_str, ("1d", "5m"))
    if not await PROVIDER_BUCKETS["yahoo"].acquire(1.0, max_wait_seconds=1.5):
        return []

    url = f"{YAHOO_CHART_BASE}/{urllib.parse.quote(code, safe='=-.^')}"
    try:
        async with httpx.AsyncClient(timeout=timeout_seconds, headers=_YAHOO_HEADERS, follow_redirects=True) as client:
            resp = await client.get(url, params={"range": yahoo_range, "interval": interval})
        if resp.status_code != 200:
            return []
        body = resp.json()
        results = (body.get("chart") or {}).get("result") or []
        if not results:
            return []
        res0 = results[0]
        timestamps = res0.get("timestamp") or []
        quote_ind = ((res0.get("indicators") or {}).get("quote") or [{}])[0] or {}
        opens = quote_ind.get("open") or []
        highs = quote_ind.get("high") or []
        lows = quote_ind.get("low") or []
        closes = quote_ind.get("close") or []
        volumes = quote_ind.get("volume") or []

        points: List[Dict[str, Any]] = []
        for idx, ts in enumerate(timestamps):
            close_v = to_float(closes[idx]) if idx < len(closes) else None
            if ts is None or close_v is None:
                continue
            ts_sec = float(ts)
            as_of = format_as_of(ts_sec)
            points.append({
                "timestamp": int(ts_sec),
                "utc": as_of["utc"],
                "ist": as_of["ist"],
                "open": to_float(opens[idx]) if idx < len(opens) else close_v,
                "high": to_float(highs[idx]) if idx < len(highs) else close_v,
                "low": to_float(lows[idx]) if idx < len(lows) else close_v,
                "close": close_v,
                "volume": to_float(volumes[idx]) if idx < len(volumes) else None,
            })
        return points
    except Exception as exc:
        logger.warning("[Yahoo] History failed for %s: %s", code, redact_secrets(str(exc)))
        return []


async def search_yahoo_tickers(query: str, *, quotes_count: int = 8, timeout_seconds: float = 5.0) -> List[Dict[str, Any]]:
    cleaned = (query or "").strip()
    if not cleaned:
        return []
    if not await PROVIDER_BUCKETS["yahoo"].acquire(1.0, max_wait_seconds=1.5):
        return []

    try:
        async with httpx.AsyncClient(timeout=timeout_seconds, headers=_YAHOO_HEADERS, follow_redirects=True) as client:
            resp = await client.get(
                YAHOO_SEARCH_URL,
                params={"q": cleaned, "quotesCount": quotes_count, "newsCount": 0},
            )
        if resp.status_code != 200:
            return []
        data = resp.json()
        raw_quotes = data.get("quotes") if isinstance(data, dict) else []
        if not isinstance(raw_quotes, list):
            return []
        return [q for q in raw_quotes if isinstance(q, dict) and q.get("symbol")]
    except Exception as exc:
        logger.warning("[Yahoo] Search failed for '%s': %s", cleaned, redact_secrets(str(exc)))
        return []
