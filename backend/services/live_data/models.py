from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Literal, Optional
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

try:
    IST_TZ = ZoneInfo("Asia/Kolkata")
except ZoneInfoNotFoundError:
    IST_TZ = timezone(timedelta(hours=5, minutes=30), name="IST")

MarketState = Literal["LIVE", "DELAYED", "CLOSED", "STALE"]
AssetCategory = Literal[
    "crypto",
    "forex",
    "commodity",
    "index",
    "macro",
    "indian_stock",
    "us_stock",
    "other",
]

VALID_HISTORY_RANGES = ("1d", "5d", "1mo", "3mo", "6mo", "1y")
MAX_QUOTE_BATCH = 20
TROY_OUNCE_IN_GRAMS = 31.1035


def to_float(value: Any) -> Optional[float]:
    if value is None:
        return None
    if isinstance(value, bool):
        return None
    try:
        num = float(value)
        if num != num:  # NaN
            return None
        return num
    except (TypeError, ValueError):
        return None


def format_utc_iso(epoch: float) -> str:
    return datetime.fromtimestamp(epoch, tz=timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def format_ist_str(epoch: float) -> str:
    dt = datetime.fromtimestamp(epoch, tz=timezone.utc).astimezone(IST_TZ)
    return dt.strftime("%Y-%m-%d %I:%M:%S %p IST")


def format_as_of(epoch: float) -> Dict[str, str]:
    return {
        "utc": format_utc_iso(epoch),
        "ist": format_ist_str(epoch),
    }


def format_display_price(price: float, *, prefix: str = "", decimals: int = 2, is_yield: bool = False) -> str:
    if is_yield:
        return f"{price:.2f}%"
    return f"{prefix}{price:,.{decimals}f}"


@dataclass(frozen=True)
class SymbolSpec:
    canonical: str
    name: str
    category: AssetCategory
    decimals: int = 2
    prefix: str = "$"
    is_yield: bool = False
    binance_symbol: Optional[str] = None
    coingecko_id: Optional[str] = None
    yahoo_symbol: Optional[str] = None
    yahoo_alt_symbols: tuple[str, ...] = ()
    twelvedata_symbol: Optional[str] = None
    finnhub_symbol: Optional[str] = None
    snapshot_symbol: Optional[str] = None
    note: str = ""
    dynamic: bool = False


def build_normalized_quote(
    *,
    spec: SymbolSpec,
    ticker: str,
    price: float,
    change: Optional[float],
    change_percent: Optional[float],
    day_high: Optional[float],
    day_low: Optional[float],
    open_price: Optional[float],
    prev_close: Optional[float],
    tick_epoch: float,
    fetched_epoch: float,
    source: str,
    delayed_minutes: int,
    market_state: MarketState,
    attribution: Optional[str] = None,
) -> Dict[str, Any]:
    """Build the single normalized quote dictionary returned by all live_data providers."""
    decimals = spec.decimals
    resolved_prev = prev_close
    if resolved_prev is None and change is not None:
        resolved_prev = price - change

    if change is None:
        if resolved_prev is not None and resolved_prev > 0:
            change_val = price - resolved_prev
        else:
            change_val = 0.0
    else:
        change_val = float(change)

    if change_percent is None:
        if resolved_prev is not None and resolved_prev > 0:
            pct_val = (change_val / resolved_prev) * 100.0
        else:
            pct_val = 0.0
    else:
        pct_val = float(change_percent)

    as_of_epoch = tick_epoch if tick_epoch > 0 else fetched_epoch
    as_of_map = format_as_of(as_of_epoch)

    payload: Dict[str, Any] = {
        "symbol": spec.canonical,
        "ticker": ticker,
        "name": spec.name,
        "category": spec.category,
        "price": round(float(price), max(decimals, 4) if decimals >= 4 else decimals),
        "displayPrice": format_display_price(
            float(price),
            prefix=spec.prefix,
            decimals=decimals,
            is_yield=spec.is_yield,
        ),
        "change": round(change_val, max(decimals, 2)),
        "changePercent": round(pct_val, 2),
        "dayHigh": round(float(day_high), decimals) if day_high is not None else None,
        "dayLow": round(float(day_low), decimals) if day_low is not None else None,
        "open": round(float(open_price), decimals) if open_price is not None else None,
        "prevClose": round(float(resolved_prev), decimals) if resolved_prev is not None else None,
        "asOf": as_of_map,
        "asOfUtc": as_of_map["utc"],
        "asOfIst": as_of_map["ist"],
        "source": source,
        "delayedMinutes": max(0, int(delayed_minutes)),
        "marketState": market_state,
        "_tickEpoch": float(as_of_epoch),
        "_fetchedEpoch": float(fetched_epoch),
        "_note": spec.note,
        "_prefix": spec.prefix,
        "_decimals": decimals,
        "_isYield": spec.is_yield,
    }
    if attribution:
        payload["attribution"] = attribution
    return payload


def public_quote_view(quote: Dict[str, Any], *, now_epoch: float, stale_after_seconds: float = 60.0) -> Dict[str, Any]:
    """
    Strip internal bookkeeping keys and enforce strict >60s staleness guard:
    never present a quote older than `stale_after_seconds` as LIVE.
    """
    out = {k: v for k, v in quote.items() if not k.startswith("_")}
    fetched_epoch = float(quote.get("_fetchedEpoch") or now_epoch)
    tick_epoch = float(quote.get("_tickEpoch") or fetched_epoch)

    cache_age = max(0.0, now_epoch - fetched_epoch)
    tick_age = max(0.0, now_epoch - tick_epoch)
    current_state = str(out.get("marketState") or "LIVE").upper()

    if cache_age > stale_after_seconds:
        out["marketState"] = "STALE"
    elif current_state == "LIVE" and tick_age > stale_after_seconds:
        out["marketState"] = "STALE"

    return out
