import logging
import time
from typing import Any, Dict, List, Optional

import httpx

from backend.config import get_settings
from backend.services.live_data.models import SymbolSpec, build_normalized_quote, format_as_of, to_float
from backend.services.live_data.rate_limiter import PROVIDER_BUCKETS
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.twelvedata")

TWELVEDATA_QUOTE_URL = "https://api.twelvedata.com/quote"
TWELVEDATA_TIMESERIES_URL = "https://api.twelvedata.com/time_series"

_RANGE_TO_INTERVAL = {
    "1d": ("5min", 96),
    "5d": ("1h", 90),
    "1mo": ("1day", 30),
    "3mo": ("1day", 90),
    "6mo": ("1day", 180),
    "1y": ("1week", 52),
}


async def fetch_twelvedata_quote(
    spec: SymbolSpec,
    *,
    timeout_seconds: float = 6.0,
) -> Optional[Dict[str, Any]]:
    settings = get_settings()
    api_key = settings.get_sanitized_twelvedata_key()
    td_symbol = spec.twelvedata_symbol or spec.yahoo_symbol
    if not api_key or not td_symbol:
        return None

    bucket = PROVIDER_BUCKETS["twelvedata"]
    if not await bucket.try_acquire(1.0):
        logger.warning("[TwelveData] 8 calls/min limit reached; skipping %s.", spec.canonical)
        return None

    now_epoch = time.time()
    try:
        async with httpx.AsyncClient(timeout=timeout_seconds, follow_redirects=True) as client:
            resp = await client.get(
                TWELVEDATA_QUOTE_URL,
                params={"symbol": td_symbol, "apikey": api_key},
            )
        if resp.status_code != 200:
            return None
        data = resp.json()
        if not isinstance(data, dict) or data.get("status") == "error" or data.get("code"):
            return None

        price = to_float(data.get("close")) or to_float(data.get("price"))
        if price is None:
            return None

        change = to_float(data.get("change"))
        pct = to_float(data.get("percent_change"))
        high = to_float(data.get("high"))
        low = to_float(data.get("low"))
        open_p = to_float(data.get("open"))
        prev_p = to_float(data.get("previous_close"))
        ts_val = to_float(data.get("timestamp"))
        tick_epoch = ts_val if (ts_val and ts_val > 1_000_000_000) else now_epoch

        is_open = data.get("is_market_open")
        if is_open is False:
            state = "CLOSED"
        elif (now_epoch - tick_epoch) > 60.0:
            state = "STALE"
        else:
            state = "LIVE"

        return build_normalized_quote(
            spec=spec,
            ticker=td_symbol,
            price=price,
            change=change,
            change_percent=pct,
            day_high=high,
            day_low=low,
            open_price=open_p,
            prev_close=prev_p,
            tick_epoch=tick_epoch,
            fetched_epoch=now_epoch,
            source="Twelve Data",
            delayed_minutes=0,
            market_state=state,
        )
    except Exception as exc:
        logger.warning("[TwelveData] Quote failed for %s: %s", spec.canonical, redact_secrets(str(exc)))
        return None


async def fetch_twelvedata_history(
    spec: SymbolSpec,
    range_str: str = "1d",
    *,
    timeout_seconds: float = 6.0,
) -> List[Dict[str, Any]]:
    settings = get_settings()
    api_key = settings.get_sanitized_twelvedata_key()
    td_symbol = spec.twelvedata_symbol or spec.yahoo_symbol
    if not api_key or not td_symbol:
        return []
    if not await PROVIDER_BUCKETS["twelvedata"].try_acquire(1.0):
        return []

    interval, outputsize = _RANGE_TO_INTERVAL.get(range_str, ("5min", 96))
    try:
        async with httpx.AsyncClient(timeout=timeout_seconds, follow_redirects=True) as client:
            resp = await client.get(
                TWELVEDATA_TIMESERIES_URL,
                params={"symbol": td_symbol, "interval": interval, "outputsize": outputsize, "apikey": api_key},
            )
        if resp.status_code != 200:
            return []
        data = resp.json()
        values = data.get("values") if isinstance(data, dict) else None
        if not isinstance(values, list):
            return []

        from datetime import datetime, timezone
        points: List[Dict[str, Any]] = []
        for row in reversed(values):
            close_v = to_float(row.get("close"))
            dt_str = str(row.get("datetime") or "").strip()
            if close_v is None or not dt_str:
                continue
            try:
                ts_sec = datetime.fromisoformat(dt_str).replace(tzinfo=timezone.utc).timestamp()
            except Exception:
                continue
            as_of = format_as_of(ts_sec)
            points.append({
                "timestamp": int(ts_sec),
                "utc": as_of["utc"],
                "ist": as_of["ist"],
                "open": to_float(row.get("open")) or close_v,
                "high": to_float(row.get("high")) or close_v,
                "low": to_float(row.get("low")) or close_v,
                "close": close_v,
                "volume": to_float(row.get("volume")),
            })
        return points
    except Exception as exc:
        logger.warning("[TwelveData] History failed for %s: %s", spec.canonical, redact_secrets(str(exc)))
        return []
