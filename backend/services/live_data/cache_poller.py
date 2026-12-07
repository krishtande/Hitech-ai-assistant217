import asyncio
import logging
import time
from typing import Any, Callable, Dict, List, Optional, Set, Tuple

from backend.config import get_settings
from backend.services.live_data.binance_provider import stream_binance_websocket_loop
from backend.services.live_data.models import SymbolSpec, public_quote_view
from backend.services.live_data.symbols import SYMBOL_REGISTRY
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.cache")

# Single shared cache across all users & endpoints: canonical_symbol -> raw internal quote dict
_QUOTE_CACHE: Dict[str, Dict[str, Any]] = {}
_HISTORY_CACHE: Dict[Tuple[str, str], Tuple[float, List[Dict[str, Any]]]] = {}
_IN_FLIGHT_LOCK = asyncio.Lock()
_IN_FLIGHT_FETCHES: Dict[str, asyncio.Task] = {}

# Active stream watchers & subscribers
_WATCHED_NON_CRYPTO_COUNTS: Dict[str, int] = {}
_SUBSCRIBERS: Dict[str, Set[asyncio.Queue]] = {}

_WS_STOP_EVENT: Optional[asyncio.Event] = None
_WS_TASK: Optional[asyncio.Task] = None
_POLLER_STOP_EVENT: Optional[asyncio.Event] = None
_POLLER_TASK: Optional[asyncio.Task] = None

_CRYPTO_SPECS: List[SymbolSpec] = [
    spec for spec in SYMBOL_REGISTRY.values() if spec.category == "crypto"
]


def clear_live_data_caches() -> None:
    """Clear shared quote & history caches and watchers (used in unit tests)."""
    _QUOTE_CACHE.clear()
    _HISTORY_CACHE.clear()
    _IN_FLIGHT_FETCHES.clear()
    _WATCHED_NON_CRYPTO_COUNTS.clear()
    _SUBSCRIBERS.clear()


def get_ttl_for_quote(spec: SymbolSpec, cached_entry: Optional[Dict[str, Any]] = None) -> float:
    settings = get_settings()
    if cached_entry and cached_entry.get("source") == "CoinGecko":
        # Protect CoinGecko's 10,000 calls/month budget with stricter caching
        return max(15.0, float(getattr(settings, "LIVE_DATA_MARKET_TTL_SECONDS", 15.0)))
    if spec.category == "crypto":
        return float(getattr(settings, "LIVE_DATA_CRYPTO_TTL_SECONDS", 5.0))
    return float(getattr(settings, "LIVE_DATA_MARKET_TTL_SECONDS", 15.0))


def stale_threshold_seconds() -> float:
    return float(getattr(get_settings(), "LIVE_DATA_STALE_AGE_SECONDS", 60.0))


def _signature(quote: Dict[str, Any]) -> Tuple[Any, Any, Any, Any]:
    return (
        quote.get("price"),
        quote.get("changePercent"),
        quote.get("marketState"),
        quote.get("source"),
    )


def notify_subscribers(symbol: str, quote_public: Dict[str, Any]) -> None:
    queues = list(_SUBSCRIBERS.get(symbol, ()))
    if not queues:
        return
    for q in queues:
        try:
            q.put_nowait(quote_public)
        except asyncio.QueueFull:
            pass


def put_cached_quote(spec: SymbolSpec, raw_quote: Dict[str, Any], *, now_epoch: Optional[float] = None) -> Dict[str, Any]:
    ts = now_epoch if now_epoch is not None else time.time()
    prev = _QUOTE_CACHE.get(spec.canonical)
    _QUOTE_CACHE[spec.canonical] = dict(raw_quote)
    public = public_quote_view(raw_quote, now_epoch=ts, stale_after_seconds=stale_threshold_seconds())
    if prev is None or _signature(prev) != _signature(public):
        notify_subscribers(spec.canonical, public)
    return public


def get_fresh_cached_quote(spec: SymbolSpec, *, now_epoch: float) -> Optional[Dict[str, Any]]:
    entry = _QUOTE_CACHE.get(spec.canonical)
    if not entry:
        return None
    ttl = get_ttl_for_quote(spec, entry)
    fetched_epoch = float(entry.get("_fetchedEpoch") or 0.0)
    if (now_epoch - fetched_epoch) <= ttl:
        return public_quote_view(entry, now_epoch=now_epoch, stale_after_seconds=stale_threshold_seconds())
    return None


def get_stale_cached_quote(spec: SymbolSpec, *, now_epoch: float) -> Optional[Dict[str, Any]]:
    entry = _QUOTE_CACHE.get(spec.canonical)
    if not entry:
        return None
    return public_quote_view(entry, now_epoch=now_epoch, stale_after_seconds=stale_threshold_seconds())


def set_cached_quote_epoch_for_test(symbol: str, *, fetched_epoch: float, tick_epoch: Optional[float] = None) -> None:
    """Helper used in tests to age a cached quote beyond 60s."""
    key = symbol.upper()
    entry = _QUOTE_CACHE.get(key)
    if entry:
        entry["_fetchedEpoch"] = fetched_epoch
        if tick_epoch is not None:
            entry["_tickEpoch"] = tick_epoch


def get_cached_history(symbol: str, range_str: str, *, now_epoch: float, ttl: float = 60.0) -> Optional[List[Dict[str, Any]]]:
    rec = _HISTORY_CACHE.get((symbol.upper(), range_str))
    if not rec:
        return None
    ts, points = rec
    if (now_epoch - ts) <= ttl:
        return [dict(p) for p in points]
    return None


def put_cached_history(symbol: str, range_str: str, points: List[Dict[str, Any]], *, now_epoch: Optional[float] = None) -> None:
    _HISTORY_CACHE[(symbol.upper(), range_str)] = (
        now_epoch if now_epoch is not None else time.time(),
        [dict(p) for p in points],
    )


def register_watcher(symbols: List[SymbolSpec]) -> asyncio.Queue:
    queue: asyncio.Queue = asyncio.Queue(maxsize=64)
    for spec in symbols:
        _SUBSCRIBERS.setdefault(spec.canonical, set()).add(queue)
        if spec.category != "crypto":
            _WATCHED_NON_CRYPTO_COUNTS[spec.canonical] = _WATCHED_NON_CRYPTO_COUNTS.get(spec.canonical, 0) + 1
    return queue


def unregister_watcher(symbols: List[SymbolSpec], queue: asyncio.Queue) -> None:
    for spec in symbols:
        qset = _SUBSCRIBERS.get(spec.canonical)
        if qset and queue in qset:
            qset.discard(queue)
            if not qset:
                _SUBSCRIBERS.pop(spec.canonical, None)
        if spec.category != "crypto" and spec.canonical in _WATCHED_NON_CRYPTO_COUNTS:
            nxt = _WATCHED_NON_CRYPTO_COUNTS[spec.canonical] - 1
            if nxt <= 0:
                _WATCHED_NON_CRYPTO_COUNTS.pop(spec.canonical, None)
            else:
                _WATCHED_NON_CRYPTO_COUNTS[spec.canonical] = nxt


def get_active_watched_symbols() -> List[str]:
    return [sym for sym, cnt in _WATCHED_NON_CRYPTO_COUNTS.items() if cnt > 0]


async def run_deduped_fetch(key: str, coro_factory: Callable[[], Any]) -> Any:
    """Coalesce concurrent upstream fetches for identical batch/symbol keys."""
    async with _IN_FLIGHT_LOCK:
        task = _IN_FLIGHT_FETCHES.get(key)
        if task is None or task.done():
            task = asyncio.create_task(coro_factory())
            _IN_FLIGHT_FETCHES[key] = task

    try:
        return await task
    finally:
        async with _IN_FLIGHT_LOCK:
            if _IN_FLIGHT_FETCHES.get(key) is task and task.done():
                _IN_FLIGHT_FETCHES.pop(key, None)


def _on_ws_quote(raw_quote: Dict[str, Any]) -> None:
    sym = str(raw_quote.get("symbol") or "").upper()
    spec = SYMBOL_REGISTRY.get(sym)
    if spec is None:
        return
    put_cached_quote(spec, raw_quote, now_epoch=time.time())


async def _watcher_poller_loop(stop_event: asyncio.Event) -> None:
    from backend.services.live_data.facade import fetch_quotes

    while not stop_event.is_set():
        interval = float(getattr(get_settings(), "LIVE_DATA_POLLER_INTERVAL_SECONDS", 12.0))
        interval = max(10.0, min(15.0, interval))
        try:
            await asyncio.wait_for(stop_event.wait(), timeout=interval)
            break
        except asyncio.TimeoutError:
            pass

        watched = get_active_watched_symbols()
        if not watched:
            continue
        try:
            await fetch_quotes(watched, force_refresh=True, resolve_unknown=False)
        except asyncio.CancelledError:
            raise
        except Exception as exc:
            logger.warning("[WatcherPoller] Refresh error: %s", redact_secrets(str(exc)))


async def start_live_data_background_services() -> None:
    """Start continuous Binance WebSocket stream for crypto + active-watcher poller."""
    global _WS_STOP_EVENT, _WS_TASK, _POLLER_STOP_EVENT, _POLLER_TASK

    if _WS_TASK is None or _WS_TASK.done():
        _WS_STOP_EVENT = asyncio.Event()
        _WS_TASK = asyncio.create_task(
            stream_binance_websocket_loop(_CRYPTO_SPECS, _on_ws_quote, _WS_STOP_EVENT)
        )

    if _POLLER_TASK is None or _POLLER_TASK.done():
        _POLLER_STOP_EVENT = asyncio.Event()
        _POLLER_TASK = asyncio.create_task(_watcher_poller_loop(_POLLER_STOP_EVENT))


async def stop_live_data_background_services() -> None:
    """Stop background live data WebSocket & watcher poller cleanly on shutdown."""
    global _WS_STOP_EVENT, _WS_TASK, _POLLER_STOP_EVENT, _POLLER_TASK

    for ev in (_WS_STOP_EVENT, _POLLER_STOP_EVENT):
        if ev is not None:
            ev.set()

    for task in (_WS_TASK, _POLLER_TASK):
        if task is not None and not task.done():
            task.cancel()
            try:
                await task
            except (asyncio.CancelledError, Exception):
                pass

    _WS_STOP_EVENT = None
    _WS_TASK = None
    _POLLER_STOP_EVENT = None
    _POLLER_TASK = None
