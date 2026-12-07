import asyncio
import json
import logging
import time
from typing import Any, AsyncIterator, Dict, List, Optional, Sequence, Tuple

from backend.config import get_settings
from backend.services.live_data.binance_provider import (
    fetch_binance_history,
    fetch_binance_quotes_batch,
)
from backend.services.live_data.cache_poller import (
    get_cached_history,
    get_fresh_cached_quote,
    get_stale_cached_quote,
    put_cached_history,
    put_cached_quote,
    register_watcher,
    run_deduped_fetch,
    unregister_watcher,
)
from backend.services.live_data.coingecko_provider import fetch_coingecko_quotes
from backend.services.live_data.finnhub_provider import fetch_finnhub_quote
from backend.services.live_data.models import (
    MAX_QUOTE_BATCH,
    TROY_OUNCE_IN_GRAMS,
    VALID_HISTORY_RANGES,
    SymbolSpec,
    format_as_of,
)
from backend.services.live_data.symbols import (
    SYMBOL_REGISTRY,
    resolve_static_symbol,
    resolve_symbol_async,
    search_local_symbols,
)
from backend.services.live_data.twelvedata_provider import (
    fetch_twelvedata_history,
    fetch_twelvedata_quote,
)
from backend.services.live_data.yahoo_provider import (
    fetch_yahoo_history,
    fetch_yahoo_quote,
    fetch_yahoo_quotes_batch,
    search_yahoo_tickers,
)
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.facade")


def compute_gold_inr_parity(quotes_by_symbol: Dict[str, Dict[str, Any]]) -> Optional[Dict[str, Any]]:
    """
    Compute international gold price in Indian Rupees for 10g & 1g:
    (XAUUSD USD/oz * USDINR) / 31.1035 * 10
    Explicitly flags that it is an international-parity estimate, NOT the jeweller or MCX rate.
    """
    gold = quotes_by_symbol.get("XAUUSD")
    fx = quotes_by_symbol.get("USDINR")
    if not gold or not fx:
        return None
    try:
        xau_price = float(gold["price"])
        fx_price = float(fx["price"])
    except (KeyError, TypeError, ValueError):
        return None
    if xau_price <= 0 or fx_price <= 0:
        return None

    per_gram = (xau_price * fx_price) / TROY_OUNCE_IN_GRAMS
    per_10g = per_gram * 10.0
    return {
        "inrPer10g": round(per_10g, 2),
        "inrPerGram": round(per_gram, 2),
        "displayInrPer10g": f"₹{per_10g:,.2f}",
        "displayInrPerGram": f"₹{per_gram:,.2f}",
        "xauUsd": xau_price,
        "usdInr": fx_price,
        "formula": "XAUUSD (USD/oz) * USDINR / 31.1035 * 10 (for 10g)",
        "asOf": gold.get("asOf"),
        "asOfIst": gold.get("asOfIst") or (gold.get("asOf") or {}).get("ist"),
        "sources": [gold.get("source"), fx.get("source")],
        "isEstimate": True,
        "note": (
            "International-parity estimate computed from XAUUSD and USDINR "
            "(not the jeweller or MCX rate, GST, or customs duty)."
        ),
    }


async def _fetch_crypto_specs_with_fallback(
    specs: List[SymbolSpec],
    *,
    now_epoch_override: Optional[float] = None,
) -> Dict[str, Dict[str, Any]]:
    if not specs:
        return {}
    results: Dict[str, Dict[str, Any]] = {}
    remaining = list(specs)

    # 1. Binance REST (primary api.binance.com -> automatic fallback to data-api.binance.vision on 451/403/timeout)
    binance_hits, _ = await fetch_binance_quotes_batch(remaining, now_epoch_override=now_epoch_override)
    results.update(binance_hits)
    remaining = [s for s in remaining if s.canonical not in results]

    # 2. CoinGecko fallback (COINGECKO_DEMO_KEY, 10,000/month cap, with attribution)
    if remaining:
        cg_hits = await fetch_coingecko_quotes(remaining)
        results.update(cg_hits)
        remaining = [s for s in remaining if s.canonical not in results]

    # 3. Yahoo Finance crypto fallback (BTC-USD, ETH-USD, ...)
    if remaining:
        y_hits = await fetch_yahoo_quotes_batch(remaining, now_epoch_override=now_epoch_override)
        results.update(y_hits)

    return results


async def _fetch_non_crypto_specs_with_fallback(
    specs: List[SymbolSpec],
    *,
    now_epoch_override: Optional[float] = None,
) -> Dict[str, Dict[str, Any]]:
    if not specs:
        return {}
    results: Dict[str, Dict[str, Any]] = {}
    remaining = list(specs)

    # 1. Yahoo Chart endpoint first (no API key)
    y_hits = await fetch_yahoo_quotes_batch(remaining, now_epoch_override=now_epoch_override)
    results.update(y_hits)
    remaining = [s for s in remaining if s.canonical not in results]

    # 2. Twelve Data fallback (8 calls/min)
    if remaining and get_settings().get_sanitized_twelvedata_key():
        td_tasks = await asyncio.gather(
            *[fetch_twelvedata_quote(s) for s in remaining],
            return_exceptions=True,
        )
        for s, hit in zip(remaining, td_tasks):
            if isinstance(hit, dict):
                results[s.canonical] = hit
        remaining = [s for s in remaining if s.canonical not in results]

    # 3. Finnhub fallback for US stocks (60 calls/min)
    us_remaining = [s for s in remaining if s.category == "us_stock"]
    if us_remaining and get_settings().get_sanitized_finnhub_key():
        fh_tasks = await asyncio.gather(
            *[fetch_finnhub_quote(s) for s in us_remaining],
            return_exceptions=True,
        )
        for s, hit in zip(us_remaining, fh_tasks):
            if isinstance(hit, dict):
                results[s.canonical] = hit

    return results


async def fetch_quotes(
    symbols: Sequence[str],
    *,
    force_refresh: bool = False,
    resolve_unknown: bool = True,
    allow_stale_fallback: bool = True,
    llm_client: Any = None,
    now_epoch_override: Optional[float] = None,
) -> Dict[str, Any]:
    """
    Single shared live_data entry point returning normalized quotes for up to 20 symbols.
    Deduplicates upstream calls via shared cache + in-flight coalescing.
    """
    cleaned_inputs = [str(s).strip() for s in symbols if str(s).strip()]
    if not cleaned_inputs:
        raise ValueError("At least one symbol must be requested.")
    if len(cleaned_inputs) > MAX_QUOTE_BATCH:
        raise ValueError(f"At most {MAX_QUOTE_BATCH} symbols can be queried per request.")

    now_epoch = now_epoch_override if now_epoch_override is not None else time.time()
    resolved_specs: List[SymbolSpec] = []
    not_found: List[str] = []
    seen_canonical = set()

    for raw in cleaned_inputs:
        spec = resolve_static_symbol(raw)
        if spec is None and resolve_unknown:
            spec = await resolve_symbol_async(raw, llm_client=llm_client)
        if spec is None:
            not_found.append(raw)
            continue
        if spec.canonical not in seen_canonical:
            seen_canonical.add(spec.canonical)
            resolved_specs.append(spec)

    quotes_by_sym: Dict[str, Dict[str, Any]] = {}
    to_fetch: List[SymbolSpec] = []

    for spec in resolved_specs:
        if not force_refresh:
            cached = get_fresh_cached_quote(spec, now_epoch=now_epoch)
            if cached is not None:
                quotes_by_sym[spec.canonical] = cached
                continue
        to_fetch.append(spec)

    if to_fetch:
        crypto_needed = [s for s in to_fetch if s.category == "crypto"]
        other_needed = [s for s in to_fetch if s.category != "crypto"]

        async def _batch_fetch() -> Dict[str, Dict[str, Any]]:
            c_res, o_res = await asyncio.gather(
                _fetch_crypto_specs_with_fallback(crypto_needed, now_epoch_override=now_epoch_override),
                _fetch_non_crypto_specs_with_fallback(other_needed, now_epoch_override=now_epoch_override),
            )
            combined: Dict[str, Dict[str, Any]] = {}
            combined.update(c_res)
            combined.update(o_res)
            return combined

        batch_key = "batch:" + ",".join(sorted(s.canonical for s in to_fetch))
        fresh_raw = await run_deduped_fetch(batch_key, _batch_fetch)
        fetch_ts = now_epoch_override if now_epoch_override is not None else time.time()

        for spec in to_fetch:
            raw_q = fresh_raw.get(spec.canonical)
            if raw_q is not None:
                quotes_by_sym[spec.canonical] = put_cached_quote(spec, raw_q, now_epoch=fetch_ts)
            elif allow_stale_fallback:
                stale_q = get_stale_cached_quote(spec, now_epoch=fetch_ts)
                if stale_q is not None:
                    quotes_by_sym[spec.canonical] = stale_q

    ordered_quotes: List[Dict[str, Any]] = []
    unavailable: List[str] = []
    for spec in resolved_specs:
        q = quotes_by_sym.get(spec.canonical)
        if q is not None:
            ordered_quotes.append(q)
        else:
            unavailable.append(spec.canonical)

    any_stale = any(q.get("marketState") == "STALE" for q in ordered_quotes)
    payload: Dict[str, Any] = {
        "status": "ok" if (ordered_quotes or not unavailable) and not (not ordered_quotes and (not_found or unavailable)) else (
            "partial" if ordered_quotes else "error"
        ),
        "asOf": format_as_of(time.time()),
        "stale": any_stale,
        "quotes": ordered_quotes,
        "notFound": not_found,
        "unavailable": unavailable,
    }
    if "XAUUSD" in quotes_by_sym and "USDINR" in quotes_by_sym:
        parity = compute_gold_inr_parity(quotes_by_sym)
        if parity:
            payload["goldInrParity"] = parity
    return payload


async def fetch_single_quote(symbol_or_query: str, *, force_refresh: bool = False) -> Dict[str, Any]:
    res = await fetch_quotes([symbol_or_query], force_refresh=force_refresh)
    if res["quotes"]:
        return {"found": True, "quote": res["quotes"][0], "goldInrParity": res.get("goldInrParity")}
    if res["notFound"]:
        return {"found": False, "error": "SYMBOL_NOT_FOUND", "symbol": symbol_or_query}
    return {"found": False, "error": "LIVE_PRICE_UNAVAILABLE", "message": "live price abhi nahi mil paya", "symbol": symbol_or_query}


async def search_symbols(query: str, *, limit: int = 12) -> List[Dict[str, str]]:
    """Search registered aliases/symbols first, then enrich from Yahoo finance search."""
    cleaned = (query or "").strip()
    if not cleaned:
        return []
    local_hits = search_local_symbols(cleaned, limit=limit)
    seen = {item.get("yahooSymbol") or item["symbol"] for item in local_hits}
    seen_sym = {item["symbol"] for item in local_hits}

    yahoo_hits = await search_yahoo_tickers(cleaned, quotes_count=limit)
    merged = list(local_hits)
    for yh in yahoo_hits:
        sym = str(yh.get("symbol") or "").strip().upper()
        if not sym or sym in seen or sym in seen_sym:
            continue
        seen.add(sym)
        merged.append({
            "symbol": sym,
            "name": str(yh.get("shortname") or yh.get("longname") or sym),
            "category": str(yh.get("quoteType") or "EQUITY").lower(),
            "yahooSymbol": sym,
            "exchange": str(yh.get("exchange") or ""),
            "source": "yahoo_search",
        })
        if len(merged) >= limit:
            break
    return merged[:limit]


async def fetch_price_history(symbol_or_query: str, range_str: str = "1d") -> Dict[str, Any]:
    norm_range = (range_str or "1d").strip().lower()
    if norm_range not in VALID_HISTORY_RANGES:
        raise ValueError(f"Unsupported range '{range_str}'. Allowed: {', '.join(VALID_HISTORY_RANGES)}")

    spec = resolve_static_symbol(symbol_or_query) or await resolve_symbol_async(symbol_or_query)
    if spec is None:
        return {
            "status": "error",
            "error": "SYMBOL_NOT_FOUND",
            "symbol": symbol_or_query,
            "range": norm_range,
            "points": [],
        }

    now_epoch = time.time()
    cached = get_cached_history(spec.canonical, norm_range, now_epoch=now_epoch, ttl=60.0)
    if cached is not None:
        return {
            "status": "ok",
            "symbol": spec.canonical,
            "name": spec.name,
            "range": norm_range,
            "source": "cache",
            "points": cached,
        }

    points: List[Dict[str, Any]] = []
    source = ""
    if spec.category == "crypto" and spec.binance_symbol:
        points = await fetch_binance_history(spec, norm_range)
        if points:
            source = "Binance"

    if not points:
        points = await fetch_yahoo_history(spec, norm_range)
        if points:
            source = "Yahoo Finance"

    if not points and get_settings().get_sanitized_twelvedata_key():
        points = await fetch_twelvedata_history(spec, norm_range)
        if points:
            source = "Twelve Data"

    if points:
        put_cached_history(spec.canonical, norm_range, points, now_epoch=now_epoch)

    return {
        "status": "ok" if points else "error",
        "symbol": spec.canonical,
        "name": spec.name,
        "range": norm_range,
        "source": source or None,
        "error": None if points else "HISTORY_UNAVAILABLE",
        "points": points,
    }


async def stream_price_deltas(
    symbols: Sequence[str],
    *,
    poll_interval_seconds: float = 5.0,
) -> AsyncIterator[str]:
    """
    SSE event generator pushing initial quotes followed ONLY by changed prices
    (`price`, `changePercent`, or `marketState` changes) while connected.
    """
    cleaned = [str(s).strip() for s in symbols if str(s).strip()]
    if not cleaned:
        raise ValueError("At least one symbol is required.")
    if len(cleaned) > MAX_QUOTE_BATCH:
        raise ValueError(f"At most {MAX_QUOTE_BATCH} symbols can be streamed.")

    specs: List[SymbolSpec] = []
    not_found: List[str] = []
    seen = set()
    for raw in cleaned:
        spec = await resolve_symbol_async(raw)
        if spec is None:
            not_found.append(raw)
            continue
        if spec.canonical not in seen:
            seen.add(spec.canonical)
            specs.append(spec)

    if not_found:
        yield f"event: not_found\ndata: {json.dumps({'symbols': not_found})}\n\n"
    if not specs:
        return

    queue = register_watcher(specs)
    last_sent: Dict[str, Tuple[Any, Any, Any]] = {}

    try:
        initial = await fetch_quotes([s.canonical for s in specs], resolve_unknown=False)
        for q in initial.get("quotes") or []:
            sig = (q.get("price"), q.get("changePercent"), q.get("marketState"))
            last_sent[q["symbol"]] = sig
            yield f"event: quote\ndata: {json.dumps(q)}\n\n"

        while True:
            try:
                q = await asyncio.wait_for(queue.get(), timeout=max(2.0, poll_interval_seconds))
                sig = (q.get("price"), q.get("changePercent"), q.get("marketState"))
                if last_sent.get(q["symbol"]) != sig:
                    last_sent[q["symbol"]] = sig
                    yield f"event: quote\ndata: {json.dumps(q)}\n\n"
            except asyncio.TimeoutError:
                refreshed = await fetch_quotes([s.canonical for s in specs], resolve_unknown=False)
                emitted = False
                for q in refreshed.get("quotes") or []:
                    sig = (q.get("price"), q.get("changePercent"), q.get("marketState"))
                    if last_sent.get(q["symbol"]) != sig:
                        last_sent[q["symbol"]] = sig
                        emitted = True
                        yield f"event: quote\ndata: {json.dumps(q)}\n\n"
                if not emitted:
                    yield ": keepalive\n\n"
    finally:
        unregister_watcher(specs, queue)


async def startup_probe() -> Dict[str, str]:
    """
    Execute one bounded verification probe per provider & symbol group at server startup
    and log which upstream sources succeeded. Never raises or blocks boot.
    """
    settings = get_settings()
    probes: List[Tuple[str, Any]] = [
        ("crypto:binance(BTC)", fetch_binance_quotes_batch([SYMBOL_REGISTRY["BTC"]], timeout_seconds=3.0)),
        ("forex:yahoo(USDINR)", fetch_yahoo_quote(SYMBOL_REGISTRY["USDINR"], timeout_seconds=3.0)),
        ("commodity:yahoo(XAUUSD)", fetch_yahoo_quote(SYMBOL_REGISTRY["XAUUSD"], timeout_seconds=3.0)),
        ("index:yahoo(NIFTY50)", fetch_yahoo_quote(SYMBOL_REGISTRY["NIFTY50"], timeout_seconds=3.0)),
        ("us_stock:yahoo(AAPL)", fetch_yahoo_quote(SYMBOL_REGISTRY["AAPL"], timeout_seconds=3.0)),
    ]
    if settings.get_sanitized_coingecko_key():
        probes.append(("crypto:coingecko(BTC)", fetch_coingecko_quotes([SYMBOL_REGISTRY["BTC"]], timeout_seconds=3.0)))
    if settings.get_sanitized_twelvedata_key():
        probes.append(("forex:twelvedata(USDINR)", fetch_twelvedata_quote(SYMBOL_REGISTRY["USDINR"], timeout_seconds=3.0)))
    if settings.get_sanitized_finnhub_key():
        probes.append(("us_stock:finnhub(AAPL)", fetch_finnhub_quote(SYMBOL_REGISTRY["AAPL"], timeout_seconds=3.0)))

    results = await asyncio.gather(*(coro for _, coro in probes), return_exceptions=True)
    summary: Dict[str, str] = {}
    for (label, _), res in zip(probes, results):
        ok = False
        if isinstance(res, tuple) and len(res) >= 1 and isinstance(res[0], dict) and bool(res[0]):
            ok = True
        elif isinstance(res, dict) and bool(res):
            ok = True
        summary[label] = "ok" if ok else "unavailable"

    logger.info("[LiveDataStartup] Provider health check: %s", json.dumps(summary))
    return summary
