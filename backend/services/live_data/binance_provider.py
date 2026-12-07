import asyncio
import json
import logging
import time
from typing import Any, Callable, Dict, List, Optional, Tuple

import httpx
import websockets

from backend.services.live_data.models import (
    SymbolSpec,
    build_normalized_quote,
    format_as_of,
    to_float,
)
from backend.services.live_data.rate_limiter import PROVIDER_BUCKETS
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.binance")

BINANCE_PRIMARY_REST = "https://api.binance.com/api/v3/ticker/24hr"
BINANCE_DATA_REST = "https://data-api.binance.vision/api/v3/ticker/24hr"
BINANCE_PRIMARY_KLINES = "https://api.binance.com/api/v3/klines"
BINANCE_DATA_KLINES = "https://data-api.binance.vision/api/v3/klines"

BINANCE_PRIMARY_WS_BASE = "wss://stream.binance.com:9443/stream"
BINANCE_DATA_WS_BASE = "wss://data-stream.binance.vision/stream"

_REGION_BLOCK_STATUSES = {403, 451}

_RANGE_TO_KLINE = {
    "1d": ("5m", 144),
    "5d": ("1h", 120),
    "1mo": ("4h", 180),
    "3mo": ("1d", 90),
    "6mo": ("1d", 180),
    "1y": ("1w", 52),
}


def parse_binance_rest_item(
    spec: SymbolSpec,
    item: Dict[str, Any],
    *,
    now_epoch: float,
    source: str = "Binance",
) -> Optional[Dict[str, Any]]:
    price = to_float(item.get("lastPrice"))
    if price is None:
        return None
    change = to_float(item.get("priceChange"))
    change_pct = to_float(item.get("priceChangePercent"))
    day_high = to_float(item.get("highPrice"))
    day_low = to_float(item.get("lowPrice"))
    open_price = to_float(item.get("openPrice"))
    prev_close = to_float(item.get("prevClosePrice"))
    close_ms = to_float(item.get("closeTime"))
    tick_epoch = (close_ms / 1000.0) if (close_ms and close_ms > 1_000_000_000) else now_epoch

    state = "STALE" if (now_epoch - tick_epoch) > 60.0 else "LIVE"
    return build_normalized_quote(
        spec=spec,
        ticker=spec.binance_symbol or f"{spec.canonical}USDT",
        price=price,
        change=change,
        change_percent=change_pct,
        day_high=day_high,
        day_low=day_low,
        open_price=open_price,
        prev_close=prev_close,
        tick_epoch=tick_epoch,
        fetched_epoch=now_epoch,
        source=source,
        delayed_minutes=0,
        market_state=state,
    )


def parse_binance_ws_miniticker(
    spec: SymbolSpec,
    payload: Dict[str, Any],
    *,
    now_epoch: float,
    source: str = "Binance WebSocket",
) -> Optional[Dict[str, Any]]:
    """Parse Binance `<symbol>@miniTicker` event payload into canonical quote format."""
    data = payload.get("data") if isinstance(payload.get("data"), dict) else payload
    if not isinstance(data, dict):
        return None

    price = to_float(data.get("c"))
    if price is None:
        return None
    open_price = to_float(data.get("o"))
    day_high = to_float(data.get("h"))
    day_low = to_float(data.get("l"))
    event_ms = to_float(data.get("E"))
    tick_epoch = (event_ms / 1000.0) if (event_ms and event_ms > 1_000_000_000) else now_epoch

    change = (price - open_price) if (open_price is not None and open_price > 0) else 0.0
    change_pct = ((change / open_price) * 100.0) if (open_price is not None and open_price > 0) else 0.0
    state = "STALE" if (now_epoch - tick_epoch) > 60.0 else "LIVE"

    return build_normalized_quote(
        spec=spec,
        ticker=spec.binance_symbol or f"{spec.canonical}USDT",
        price=price,
        change=change,
        change_percent=change_pct,
        day_high=day_high,
        day_low=day_low,
        open_price=open_price,
        prev_close=open_price,
        tick_epoch=tick_epoch,
        fetched_epoch=now_epoch,
        source=source,
        delayed_minutes=0,
        market_state=state,
    )


async def fetch_binance_quotes_batch(
    specs: List[SymbolSpec],
    *,
    timeout_seconds: float = 5.0,
    now_epoch_override: Optional[float] = None,
) -> Tuple[Dict[str, Dict[str, Any]], bool]:
    """
    Fetch Binance 24hr REST ticker for 1+ crypto symbols.
    Tries primary api.binance.com first; on HTTP 451/403 (region block) or timeout/network error,
    falls back to Binance's data-only host data-api.binance.vision.
    Returns (quotes_by_canonical, should_stop_before_other_hosts=False).
    """
    eligible = [s for s in specs if s.binance_symbol]
    if not eligible:
        return {}, False

    now_epoch = now_epoch_override if now_epoch_override is not None else time.time()
    pair_to_spec = {s.binance_symbol.upper(): s for s in eligible if s.binance_symbol}
    symbols_param = json.dumps(list(pair_to_spec.keys()), separators=(",", ":"))

    hosts = (
        ("binance", BINANCE_PRIMARY_REST, "Binance"),
        ("binance_data", BINANCE_DATA_REST, "Binance Data"),
    )

    for bucket_key, endpoint, source_label in hosts:
        bucket = PROVIDER_BUCKETS[bucket_key]
        if not await bucket.acquire(1.0, max_wait_seconds=1.5):
            continue
        try:
            async with httpx.AsyncClient(timeout=timeout_seconds, follow_redirects=True) as client:
                if len(pair_to_spec) == 1:
                    single_pair = next(iter(pair_to_spec.keys()))
                    resp = await client.get(endpoint, params={"symbol": single_pair})
                else:
                    resp = await client.get(endpoint, params={"symbols": symbols_param})

            if resp.status_code in _REGION_BLOCK_STATUSES:
                logger.warning(
                    "[Binance] %s blocked (HTTP %s); failing over to next host.",
                    endpoint,
                    resp.status_code,
                )
                continue
            if resp.status_code != 200:
                logger.warning("[Binance] %s returned HTTP %s", endpoint, resp.status_code)
                continue

            raw = resp.json()
            items = raw if isinstance(raw, list) else ([raw] if isinstance(raw, dict) else [])
            out: Dict[str, Dict[str, Any]] = {}
            for item in items:
                if not isinstance(item, dict):
                    continue
                pair = str(item.get("symbol") or "").upper()
                spec = pair_to_spec.get(pair)
                if not spec:
                    continue
                parsed = parse_binance_rest_item(spec, item, now_epoch=now_epoch, source=source_label)
                if parsed is not None:
                    out[spec.canonical] = parsed
            if out:
                return out, True
        except Exception as exc:
            logger.warning("[Binance] %s failed: %s", endpoint, redact_secrets(str(exc)))
            continue

    return {}, False


async def fetch_binance_history(
    spec: SymbolSpec,
    range_str: str = "1d",
    *,
    timeout_seconds: float = 6.0,
) -> List[Dict[str, Any]]:
    if not spec.binance_symbol:
        return []
    interval, limit = _RANGE_TO_KLINE.get(range_str, ("5m", 144))

    for bucket_key, endpoint in (("binance", BINANCE_PRIMARY_KLINES), ("binance_data", BINANCE_DATA_KLINES)):
        bucket = PROVIDER_BUCKETS[bucket_key]
        if not await bucket.acquire(1.0, max_wait_seconds=1.0):
            continue
        try:
            async with httpx.AsyncClient(timeout=timeout_seconds, follow_redirects=True) as client:
                resp = await client.get(
                    endpoint,
                    params={"symbol": spec.binance_symbol, "interval": interval, "limit": limit},
                )
            if resp.status_code in _REGION_BLOCK_STATUSES or resp.status_code != 200:
                continue
            rows = resp.json()
            if not isinstance(rows, list):
                continue
            points: List[Dict[str, Any]] = []
            for row in rows:
                if not isinstance(row, list) or len(row) < 6:
                    continue
                ts_sec = float(row[0]) / 1000.0
                as_of = format_as_of(ts_sec)
                points.append({
                    "timestamp": int(ts_sec),
                    "utc": as_of["utc"],
                    "ist": as_of["ist"],
                    "open": float(row[1]),
                    "high": float(row[2]),
                    "low": float(row[3]),
                    "close": float(row[4]),
                    "volume": float(row[5]),
                })
            if points:
                return points
        except Exception as exc:
            logger.warning("[Binance] History %s failed: %s", endpoint, redact_secrets(str(exc)))
            continue
    return []


async def stream_binance_websocket_loop(
    specs: List[SymbolSpec],
    on_quote: Callable[[Dict[str, Any]], Any],
    stop_event: asyncio.Event,
) -> None:
    """
    Continuously streams Binance `<pair>@miniTicker` WebSocket updates for crypto symbols,
    falling back between stream.binance.com and data-stream.binance.vision on failures/451.
    """
    by_pair = {
        s.binance_symbol.upper(): s
        for s in specs
        if s.binance_symbol
    }
    if not by_pair:
        return

    streams = "/".join(f"{pair.lower()}@miniTicker" for pair in by_pair)
    ws_hosts = (
        (f"{BINANCE_PRIMARY_WS_BASE}?streams={streams}", "Binance WebSocket"),
        (f"{BINANCE_DATA_WS_BASE}?streams={streams}", "Binance WebSocket (Data)"),
    )

    host_idx = 0
    backoff = 2.0

    while not stop_event.is_set():
        ws_url, source_label = ws_hosts[host_idx % len(ws_hosts)]
        try:
            async with websockets.connect(
                ws_url,
                open_timeout=8.0,
                ping_interval=20.0,
                ping_timeout=20.0,
                close_timeout=5.0,
            ) as ws:
                logger.info("[BinanceWS] Connected to %s", source_label)
                backoff = 2.0
                while not stop_event.is_set():
                    try:
                        raw_msg = await asyncio.wait_for(ws.recv(), timeout=15.0)
                    except asyncio.TimeoutError:
                        continue
                    try:
                        payload = json.loads(raw_msg)
                        data = payload.get("data") if isinstance(payload.get("data"), dict) else payload
                        pair = str((data or {}).get("s") or "").upper()
                        spec = by_pair.get(pair)
                        if not spec:
                            continue
                        quote = parse_binance_ws_miniticker(
                            spec,
                            payload,
                            now_epoch=time.time(),
                            source=source_label,
                        )
                        if quote is not None:
                            res = on_quote(quote)
                            if asyncio.iscoroutine(res):
                                await res
                    except Exception:
                        continue
        except asyncio.CancelledError:
            raise
        except Exception as exc:
            logger.warning(
                "[BinanceWS] %s disconnected: %s; trying next host in %.1fs",
                source_label,
                redact_secrets(str(exc)),
                backoff,
            )
            host_idx += 1
            try:
                await asyncio.wait_for(stop_event.wait(), timeout=backoff)
            except asyncio.TimeoutError:
                pass
            backoff = min(30.0, backoff * 1.5)
