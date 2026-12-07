import logging
import time
from typing import Any, Dict, Optional

import httpx

from backend.config import get_settings
from backend.services.live_data.models import SymbolSpec, build_normalized_quote, to_float
from backend.services.live_data.rate_limiter import PROVIDER_BUCKETS
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.finnhub")

FINNHUB_QUOTE_URL = "https://finnhub.io/api/v1/quote"


async def fetch_finnhub_quote(
    spec: SymbolSpec,
    *,
    timeout_seconds: float = 5.0,
) -> Optional[Dict[str, Any]]:
    """Finnhub real-time US equities quote fallback (`FINNHUB_KEY`, 60 calls/min)."""
    if spec.category != "us_stock" or not spec.finnhub_symbol:
        return None

    settings = get_settings()
    api_key = settings.get_sanitized_finnhub_key()
    if not api_key:
        return None

    bucket = PROVIDER_BUCKETS["finnhub"]
    if not await bucket.try_acquire(1.0):
        logger.warning("[Finnhub] 60 calls/min limit reached; skipping %s.", spec.canonical)
        return None

    now_epoch = time.time()
    try:
        async with httpx.AsyncClient(timeout=timeout_seconds, follow_redirects=True) as client:
            resp = await client.get(
                FINNHUB_QUOTE_URL,
                params={"symbol": spec.finnhub_symbol, "token": api_key},
            )
        if resp.status_code != 200:
            return None
        data = resp.json()
        if not isinstance(data, dict):
            return None

        price = to_float(data.get("c"))
        if price is None or price <= 0:
            return None

        change = to_float(data.get("d"))
        pct = to_float(data.get("dp"))
        high = to_float(data.get("h"))
        low = to_float(data.get("l"))
        open_p = to_float(data.get("o"))
        prev_p = to_float(data.get("pc"))
        ts_val = to_float(data.get("t"))
        tick_epoch = ts_val if (ts_val and ts_val > 1_000_000_000) else now_epoch

        state = "STALE" if (now_epoch - tick_epoch) > 60.0 else "LIVE"
        return build_normalized_quote(
            spec=spec,
            ticker=spec.finnhub_symbol,
            price=price,
            change=change,
            change_percent=pct,
            day_high=high,
            day_low=low,
            open_price=open_p,
            prev_close=prev_p,
            tick_epoch=tick_epoch,
            fetched_epoch=now_epoch,
            source="Finnhub",
            delayed_minutes=0,
            market_state=state,
        )
    except Exception as exc:
        logger.warning("[Finnhub] Quote failed for %s: %s", spec.canonical, redact_secrets(str(exc)))
        return None
