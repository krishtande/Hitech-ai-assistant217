from datetime import datetime
import logging
import time
from typing import Any, Dict, List, Optional

import httpx

from backend.config import get_settings
from backend.services.live_data.models import SymbolSpec, build_normalized_quote, to_float
from backend.services.live_data.rate_limiter import COINGECKO_MONTHLY_QUOTA, PROVIDER_BUCKETS
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.coingecko")

COINGECKO_MARKETS_URL = "https://api.coingecko.com/api/v3/coins/markets"
COINGECKO_ATTRIBUTION = "Data provided by CoinGecko"


def _parse_iso_epoch(raw: Optional[str], fallback: float) -> float:
    if not raw:
        return fallback
    try:
        return datetime.fromisoformat(raw.replace("Z", "+00:00")).timestamp()
    except Exception:
        return fallback


async def fetch_coingecko_quotes(
    specs: List[SymbolSpec],
    *,
    timeout_seconds: float = 6.0,
) -> Dict[str, Dict[str, Any]]:
    """
    Fallback crypto provider using CoinGecko Demo API (`COINGECKO_DEMO_KEY` optional).
    Respects rate bucket and hard 10,000 calls/month quota, attaching attribution.
    """
    eligible = [s for s in specs if s.coingecko_id]
    if not eligible:
        return {}

    if not COINGECKO_MONTHLY_QUOTA.can_consume(1):
        logger.warning("[CoinGecko] Monthly 10,000 call cap reached; skipping call.")
        return {}

    bucket = PROVIDER_BUCKETS["coingecko"]
    if not await bucket.acquire(1.0, max_wait_seconds=1.5):
        return {}

    settings = get_settings()
    demo_key = settings.get_sanitized_coingecko_key()
    headers = {"Accept": "application/json"}
    if demo_key:
        headers["x-cg-demo-api-key"] = demo_key

    id_to_spec = {s.coingecko_id: s for s in eligible if s.coingecko_id}
    params = {
        "vs_currency": "usd",
        "ids": ",".join(id_to_spec.keys()),
        "price_change_percentage": "24h",
    }

    now_epoch = time.time()
    try:
        COINGECKO_MONTHLY_QUOTA.consume(1)
        async with httpx.AsyncClient(timeout=timeout_seconds, headers=headers, follow_redirects=True) as client:
            resp = await client.get(COINGECKO_MARKETS_URL, params=params)
        if resp.status_code != 200:
            logger.warning("[CoinGecko] HTTP %s returned.", resp.status_code)
            return {}

        rows = resp.json()
        if not isinstance(rows, list):
            return {}

        out: Dict[str, Dict[str, Any]] = {}
        for row in rows:
            if not isinstance(row, dict):
                continue
            cg_id = str(row.get("id") or "")
            spec = id_to_spec.get(cg_id)
            if not spec:
                continue
            price = to_float(row.get("current_price"))
            if price is None:
                continue
            change_24h = to_float(row.get("price_change_24h"))
            pct_24h = to_float(row.get("price_change_percentage_24h"))
            high_24h = to_float(row.get("high_24h"))
            low_24h = to_float(row.get("low_24h"))
            tick_epoch = _parse_iso_epoch(row.get("last_updated"), now_epoch)
            state = "STALE" if (now_epoch - tick_epoch) > 60.0 else "LIVE"

            out[spec.canonical] = build_normalized_quote(
                spec=spec,
                ticker=cg_id,
                price=price,
                change=change_24h,
                change_percent=pct_24h,
                day_high=high_24h,
                day_low=low_24h,
                open_price=None,
                prev_close=(price - change_24h) if change_24h is not None else None,
                tick_epoch=tick_epoch,
                fetched_epoch=now_epoch,
                source="CoinGecko",
                delayed_minutes=0,
                market_state=state,
                attribution=COINGECKO_ATTRIBUTION,
            )
        return out
    except Exception as exc:
        logger.warning("[CoinGecko] Request failed: %s", redact_secrets(str(exc)))
        return {}
