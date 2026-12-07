import asyncio
from datetime import datetime, timezone
import json
import logging
import re
import time
from typing import Any, Dict, List, Literal, Optional, Tuple
import urllib.parse

from google import genai
from google.genai import types
import httpx

from backend.config import get_settings
from backend.services.economic_calendar import get_economic_calendar
from backend.services.gemini_models import get_gemini_discovery_state
from backend.services.live_data import (
    SYMBOL_REGISTRY,
    clear_live_data_caches,
    fetch_quotes as live_fetch_quotes,
)
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.market")

QUOTES_CACHE_TTL_SECONDS: float = 30.0
BRIEF_CACHE_TTL_SECONDS: int = 600  # 10 minutes
BRIEF_FOOTER = "AI summary from live data, not financial advice"
BRIEF_ERROR_GEMINI_UNAVAILABLE = "GEMINI_UNAVAILABLE"

# (display_symbol, binance_pair, name, note, decimals)
BINANCE_SPECS: List[Tuple[str, str, str, str, int]] = [
    ("BTC", "BTCUSDT", "Bitcoin Spot", "Binance 24h Spot Index", 2),
    ("ETH", "ETHUSDT", "Ethereum Spot", "Binance 24h Spot Index", 2),
]

# (display_symbol, yahoo_code, name, note, role, prefix, decimals)
YAHOO_SPECS: List[Tuple[str, str, str, str, str, str, int]] = [
    ("USD/INR", "INR=X", "US Dollar / Indian Rupee", "Global Spot FX", "fx", "₹", 4),
    ("DXY", "DX-Y.NYB", "US Dollar Index", "ICE US Dollar Index", "dxy", "", 2),
    ("EUR/USD", "EURUSD=X", "Euro / US Dollar", "Global Spot FX", "fx", "", 4),
    ("GBP/USD", "GBPUSD=X", "British Pound / US Dollar", "Global Spot FX", "fx", "", 4),
    ("USD/JPY", "JPY=X", "US Dollar / Japanese Yen", "Global Spot FX", "fx", "", 2),
    ("Gold", "GC=F", "COMEX Gold Futures", "Precious Metals Benchmark", "commodity", "$", 2),
    ("Silver", "SI=F", "COMEX Silver Futures", "Precious Metals Futures", "commodity", "$", 2),
    ("Brent", "BZ=F", "Brent Crude Oil Futures", "ICE Brent Energy Benchmark", "commodity", "$", 2),
    ("Nifty 50", "^NSEI", "NIFTY 50 Index", "National Stock Exchange India", "equity", "", 2),
    ("Sensex", "^BSESN", "BSE SENSEX Index", "Bombay Stock Exchange Benchmark", "equity", "", 2),
    ("S&P 500", "^GSPC", "US Large Cap Benchmark", "S&P 500 Official Index", "equity", "", 2),
    ("NASDAQ 100", "QQQ", "Technology Leader Index", "Invesco Nasdaq 100 ETF", "equity", "$", 2),
    ("VIX", "^VIX", "CBOE Volatility Index", "Equity Volatility Gauge", "vix", "", 2),
    ("US 10Y", "^TNX", "US 10-Year Treasury Yield", "Cboe 10-Year Treasury Yield", "yield", "", 2),
]

ALL_EXPECTED_SYMBOLS: List[str] = [s[0] for s in BINANCE_SPECS] + [s[0] for s in YAHOO_SPECS]

_ROLE_BY_TICKER: Dict[str, str] = {spec[1]: spec[4] for spec in YAHOO_SPECS}
_EQUITY_TICKERS = {"^NSEI", "^BSESN", "^GSPC", "QQQ"}

_quotes_cache: Dict[str, Any] = {
    "quotes": [],
    "missing_symbols": list(ALL_EXPECTED_SYMBOLS),
    "timestamp": 0.0,
    "as_of": None,
}
_brief_cache: Dict[str, Any] = {
    "payload": None,
    "timestamp": 0.0,
}


def clear_market_caches() -> None:
    """Clear in-memory market quote and AI brief caches (for tests)."""
    _quotes_cache["quotes"] = []
    _quotes_cache["missing_symbols"] = list(ALL_EXPECTED_SYMBOLS)
    _quotes_cache["timestamp"] = 0.0
    _quotes_cache["as_of"] = None
    _brief_cache["payload"] = None
    _brief_cache["timestamp"] = 0.0
    clear_live_data_caches()


def _to_float(val: Any) -> Optional[float]:
    if val is None:
        return None
    try:
        return float(val)
    except (TypeError, ValueError):
        return None


def _iso_from_epoch(epoch: Optional[float], fallback_epoch: float) -> str:
    ts = epoch if epoch is not None else fallback_epoch
    return datetime.fromtimestamp(ts, tz=timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _format_display_price(price: float, role: str, prefix: str, decimals: int) -> str:
    if role == "yield":
        return f"{price:.2f}%"
    return f"{prefix}{price:,.{decimals}f}"


def _resolve_yahoo_market_state(meta: Dict[str, Any], now_epoch: float) -> str:
    """Determine normalized market state ('open'|'closed'|'pre'|'post') without trusting stale templates."""
    raw_state = str(meta.get("marketState") or "").strip().upper()
    if raw_state in {"CLOSED", "POSTPOST", "PREPRE", "HALT", "HALTED"}:
        return "closed"
    if raw_state == "PRE":
        return "pre"
    if raw_state == "POST":
        return "post"
    if raw_state == "REGULAR":
        return "open"

    periods = meta.get("currentTradingPeriod") or {}
    reg_time = _to_float(meta.get("regularMarketTime"))
    is_stale = reg_time is not None and (now_epoch - reg_time) > 3600.0

    for key, label in (("regular", "open"), ("pre", "pre"), ("post", "post")):
        win = periods.get(key) or {}
        start = _to_float(win.get("start"))
        end = _to_float(win.get("end"))
        if start is not None and end is not None and start < end and start <= now_epoch < end:
            return "closed" if is_stale else label

    return "closed"


def _parse_binance_payload(payload: Any, now_epoch: float) -> List[Dict[str, Any]]:
    if not isinstance(payload, list):
        return []
    by_symbol = {
        str(item.get("symbol", "")).upper(): item
        for item in payload
        if isinstance(item, dict)
    }

    parsed: List[Dict[str, Any]] = []
    for display_sym, pair, name, note, decimals in BINANCE_SPECS:
        item = by_symbol.get(pair)
        if not item:
            continue
        price = _to_float(item.get("lastPrice"))
        if price is None:
            continue
        change = _to_float(item.get("priceChange"))
        change_pct = _to_float(item.get("priceChangePercent"))
        day_high = _to_float(item.get("highPrice"))
        day_low = _to_float(item.get("lowPrice"))
        close_ms = _to_float(item.get("closeTime"))
        as_of = _iso_from_epoch(close_ms / 1000.0 if close_ms else None, now_epoch)

        parsed.append({
            "symbol": display_sym,
            "ticker": pair,
            "name": name,
            "note": note,
            "role": "crypto",
            "price": round(price, decimals),
            "displayPrice": _format_display_price(price, "crypto", "$", decimals),
            "change": round(change or 0.0, decimals),
            "changePercent": round(change_pct or 0.0, 2),
            "dayHigh": round(day_high, decimals) if day_high is not None else None,
            "dayLow": round(day_low, decimals) if day_low is not None else None,
            "asOf": as_of,
            "source": "Binance",
            "marketState": "open",
        })
    return parsed


def _parse_yahoo_chart_payload(
    spec: Tuple[str, str, str, str, str, str, int],
    payload: Any,
    now_epoch: float,
) -> Optional[Dict[str, Any]]:
    display_sym, code, name, note, role, prefix, decimals = spec
    if not isinstance(payload, dict):
        return None
    chart_results = (payload.get("chart") or {}).get("result") or []
    if not chart_results or not isinstance(chart_results[0], dict):
        return None

    result0 = chart_results[0]
    meta = result0.get("meta") or {}
    price = _to_float(meta.get("regularMarketPrice"))
    if price is None:
        return None

    prev = _to_float(meta.get("chartPreviousClose"))
    if prev is None or prev <= 0:
        prev = _to_float(meta.get("previousClose"))

    if prev is not None and prev > 0:
        change = price - prev
        change_pct = (change / prev) * 100.0
    else:
        change = _to_float(meta.get("regularMarketChange")) or 0.0
        change_pct = _to_float(meta.get("regularMarketChangePercent")) or 0.0

    day_high = _to_float(meta.get("regularMarketDayHigh"))
    day_low = _to_float(meta.get("regularMarketDayLow"))
    if day_high is None or day_low is None:
        quote_ind = ((result0.get("indicators") or {}).get("quote") or [{}])[0] or {}
        highs = [h for h in (quote_ind.get("high") or []) if _to_float(h) is not None]
        lows = [l for l in (quote_ind.get("low") or []) if _to_float(l) is not None]
        if day_high is None and highs:
            day_high = float(max(highs))
        if day_low is None and lows:
            day_low = float(min(lows))

    reg_time = _to_float(meta.get("regularMarketTime"))
    as_of = _iso_from_epoch(reg_time, now_epoch)
    market_state = _resolve_yahoo_market_state(meta, now_epoch)

    return {
        "symbol": display_sym,
        "ticker": code,
        "name": name,
        "note": note,
        "role": role,
        "price": round(price, decimals),
        "displayPrice": _format_display_price(price, role, prefix, decimals),
        "change": round(change, max(decimals, 2)),
        "changePercent": round(change_pct, 2),
        "dayHigh": round(day_high, decimals) if day_high is not None else None,
        "dayLow": round(day_low, decimals) if day_low is not None else None,
        "asOf": as_of,
        "source": "Yahoo Finance",
        "marketState": market_state,
    }


def compute_market_mood(
    quotes: List[Dict[str, Any]],
) -> Tuple[Literal["risk-on", "risk-off", "mixed"], List[str]]:
    """
    Deterministically compute market mood ('risk-on', 'risk-off', 'mixed')
    from VIX, DXY, equities, and US 10Y yields, returning human-readable reasons.
    """
    by_ticker = {str(q.get("ticker", "")): q for q in quotes}
    score = 0
    reasons: List[str] = []
    available_pillars = 0

    # 1. VIX
    vix = by_ticker.get("^VIX")
    if vix is not None:
        available_pillars += 1
        vp = float(vix["price"])
        vc = float(vix["changePercent"])
        if vp >= 25.0 or (vp >= 20.0 and vc >= 5.0) or vc >= 8.0:
            score -= 2
            reasons.append(f"VIX elevated at {vp:.2f} ({vc:+.2f}%), signaling heightened fear")
        elif vp > 20.0 or vc >= 3.0:
            score -= 1
            reasons.append(f"VIX firming at {vp:.2f} ({vc:+.2f}%), showing caution")
        elif vp <= 15.0 or (vp < 20.0 and vc <= -3.0):
            score += 2
            reasons.append(f"VIX low at {vp:.2f} ({vc:+.2f}%), supporting risk appetite")
        elif vp < 18.0 and vc < 0.0:
            score += 1
            reasons.append(f"VIX easing at {vp:.2f} ({vc:+.2f}%)")
        else:
            reasons.append(f"VIX neutral near {vp:.2f} ({vc:+.2f}%)")
    else:
        reasons.append("VIX quote unavailable")

    # 2. DXY
    dxy = by_ticker.get("DX-Y.NYB")
    if dxy is not None:
        available_pillars += 1
        dp = float(dxy["price"])
        dc = float(dxy["changePercent"])
        if dc >= 0.40:
            score -= 1
            reasons.append(f"DXY strengthening ({dc:+.2f}% at {dp:.2f}), tightening global liquidity")
        elif dc <= -0.40:
            score += 1
            reasons.append(f"DXY softening ({dc:+.2f}% at {dp:.2f}), easing financial conditions")
        else:
            reasons.append(f"DXY steady near {dp:.2f} ({dc:+.2f}%)")
    else:
        reasons.append("DXY quote unavailable")

    # 3. Equities (Nifty 50, Sensex, S&P 500, NASDAQ 100)
    equities = [q for t, q in by_ticker.items() if t in _EQUITY_TICKERS]
    if equities:
        available_pillars += 1
        avg_eq = sum(float(q["changePercent"]) for q in equities) / len(equities)
        names = "/".join(q["symbol"] for q in equities[:2])
        if avg_eq >= 0.50:
            score += 2
            reasons.append(f"Equities rallying ({names} avg {avg_eq:+.2f}%)")
        elif avg_eq >= 0.15:
            score += 1
            reasons.append(f"Equities trading higher ({names} avg {avg_eq:+.2f}%)")
        elif avg_eq <= -0.50:
            score -= 2
            reasons.append(f"Equities selling off ({names} avg {avg_eq:+.2f}%)")
        elif avg_eq <= -0.15:
            score -= 1
            reasons.append(f"Equities softer ({names} avg {avg_eq:+.2f}%)")
        else:
            reasons.append(f"Equities flat/mixed ({names} avg {avg_eq:+.2f}%)")
    else:
        reasons.append("Equity index quotes unavailable")

    # 4. US 10Y Treasury Yield
    tnx = by_ticker.get("^TNX")
    if tnx is not None:
        available_pillars += 1
        yp = float(tnx["price"])
        yc = float(tnx["change"])
        ypct = float(tnx["changePercent"])
        if ypct >= 1.50 or yc >= 0.06:
            score -= 1
            reasons.append(f"US 10Y yield jumping to {yp:.2f}% ({ypct:+.2f}%), pressuring valuations")
        elif ypct <= -1.50 or yc <= -0.06:
            score += 1
            reasons.append(f"US 10Y yield easing to {yp:.2f}% ({ypct:+.2f}%), supporting risk assets")
        else:
            reasons.append(f"US 10Y yield steady near {yp:.2f}% ({ypct:+.2f}%)")
    else:
        reasons.append("US 10Y yield unavailable")

    if available_pillars < 2:
        reasons.append("Insufficient live macro pillars for directional risk regime")
        return "mixed", reasons

    if score >= 2:
        mood: Literal["risk-on", "risk-off", "mixed"] = "risk-on"
    elif score <= -2:
        mood = "risk-off"
    else:
        mood = "mixed"

    return mood, reasons


_SNAPSHOT_CANONICAL_ORDER: List[str] = [
    "BTC",
    "ETH",
    "USDINR",
    "DXY",
    "EURUSD",
    "GBPUSD",
    "USDJPY",
    "XAUUSD",
    "XAGUSD",
    "BRENT",
    "NIFTY50",
    "SENSEX",
    "SP500",
    "NASDAQ100",
    "VIX",
    "US10Y",
]

_SNAPSHOT_DISPLAY_BY_CANONICAL: Dict[str, str] = {
    "BTC": "BTC",
    "ETH": "ETH",
    "USDINR": "USD/INR",
    "DXY": "DXY",
    "EURUSD": "EUR/USD",
    "GBPUSD": "GBP/USD",
    "USDJPY": "USD/JPY",
    "XAUUSD": "Gold",
    "XAGUSD": "Silver",
    "BRENT": "Brent",
    "NIFTY50": "Nifty 50",
    "SENSEX": "Sensex",
    "SP500": "S&P 500",
    "NASDAQ100": "NASDAQ 100",
    "VIX": "VIX",
    "US10Y": "US 10Y",
}


def _to_snapshot_quote(q: Dict[str, Any]) -> Dict[str, Any]:
    canonical = str(q.get("symbol") or "").upper()
    spec = SYMBOL_REGISTRY.get(canonical)
    display_sym = _SNAPSHOT_DISPLAY_BY_CANONICAL.get(canonical, canonical)
    src = str(q.get("source") or "")
    if src.startswith("Binance"):
        src = "Binance"
    raw_state = str(q.get("marketState") or "LIVE").upper()
    market_state = "closed" if raw_state == "CLOSED" else "open"
    as_of_utc = q.get("asOfUtc") or (q.get("asOf") or {}).get("utc") or ""
    role = "crypto" if (spec and spec.category == "crypto") else (
        "yield" if (spec and spec.is_yield) else (
            "fx" if (spec and spec.category == "forex") else (
                "equity" if (spec and spec.category == "index") else (
                    spec.category if spec else "other"
                )
            )
        )
    )
    if canonical == "DXY":
        role = "dxy"
    elif canonical == "VIX":
        role = "vix"

    return {
        "symbol": display_sym,
        "ticker": q.get("ticker") or canonical,
        "name": q.get("name") or display_sym,
        "note": (spec.note if spec else "") or "",
        "role": role,
        "price": q["price"],
        "displayPrice": q.get("displayPrice") or str(q["price"]),
        "change": q["change"],
        "changePercent": q["changePercent"],
        "dayHigh": q.get("dayHigh"),
        "dayLow": q.get("dayLow"),
        "asOf": as_of_utc,
        "source": src,
        "marketState": market_state,
    }


async def _fetch_all_quotes_uncached(now_epoch: float) -> Tuple[List[Dict[str, Any]], List[str]]:
    res = await live_fetch_quotes(
        _SNAPSHOT_CANONICAL_ORDER,
        force_refresh=True,
        resolve_unknown=False,
        allow_stale_fallback=False,
        now_epoch_override=now_epoch,
    )
    quotes = [_to_snapshot_quote(q) for q in (res.get("quotes") or [])]
    present = {q["symbol"] for q in quotes}
    missing = [sym for sym in ALL_EXPECTED_SYMBOLS if sym not in present]
    return quotes, missing


async def get_market_snapshot(force_refresh: bool = False) -> Dict[str, Any]:
    """Return live normalized quotes across FX, commodities, indices, VIX, yields, crypto plus mood."""
    now_epoch = time.time()
    cached_quotes = _quotes_cache["quotes"]
    if not force_refresh and cached_quotes and (now_epoch - float(_quotes_cache["timestamp"])) < QUOTES_CACHE_TTL_SECONDS:
        mood, reasons = compute_market_mood(cached_quotes)
        return {
            "status": "ok",
            "timestamp": now_epoch,
            "asOf": _quotes_cache["as_of"] or _iso_from_epoch(now_epoch, now_epoch),
            "quotes": [dict(q) for q in cached_quotes],
            "missingSymbols": list(_quotes_cache["missing_symbols"]),
            "mood": mood,
            "reasons": reasons,
        }

    quotes, missing = await _fetch_all_quotes_uncached(now_epoch)
    as_of_iso = _iso_from_epoch(now_epoch, now_epoch)

    if quotes:
        _quotes_cache["quotes"] = [dict(q) for q in quotes]
        _quotes_cache["missing_symbols"] = list(missing)
        _quotes_cache["timestamp"] = now_epoch
        _quotes_cache["as_of"] = as_of_iso
        mood, reasons = compute_market_mood(quotes)
        return {
            "status": "ok",
            "timestamp": now_epoch,
            "asOf": as_of_iso,
            "quotes": quotes,
            "missingSymbols": missing,
            "mood": mood,
            "reasons": reasons,
        }

    if cached_quotes:
        mood, reasons = compute_market_mood(cached_quotes)
        return {
            "status": "ok",
            "timestamp": now_epoch,
            "asOf": _quotes_cache["as_of"] or as_of_iso,
            "quotes": [dict(q) for q in cached_quotes],
            "missingSymbols": list(_quotes_cache["missing_symbols"]),
            "mood": mood,
            "reasons": reasons,
        }

    mood, reasons = compute_market_mood([])
    return {
        "status": "error",
        "timestamp": now_epoch,
        "asOf": as_of_iso,
        "quotes": [],
        "missingSymbols": list(ALL_EXPECTED_SYMBOLS),
        "mood": mood,
        "reasons": reasons,
    }


async def fetch_live_market_quotes(force_refresh: bool = False) -> List[Dict[str, Any]]:
    """Backwards-compatible quote list for GET /v1/market/quotes & BriefingRepository."""
    snapshot = await get_market_snapshot(force_refresh=force_refresh)
    formatted: List[Dict[str, Any]] = []
    for q in snapshot.get("quotes") or []:
        role = q.get("role", "")
        chg_pct = float(q.get("changePercent", 0.0))
        is_pos = (chg_pct <= 0.0) if role == "yield" else (chg_pct >= 0.0)
        state_suffix = " (Closed)" if q.get("marketState") == "closed" else ""
        formatted.append({
            "symbol": "GOLD (XAU)" if q["symbol"] == "Gold" else ("US 10Y YIELD" if q["symbol"] == "US 10Y" else ("BITCOIN" if q["symbol"] == "BTC" else ("ETHEREUM" if q["symbol"] == "ETH" else q["symbol"].upper()))),
            "ticker": q["ticker"],
            "name": q["name"],
            "price": q["displayPrice"],
            "change": q["change"],
            "changePercent": f"{chg_pct:+.2f}%",
            "numericPrice": q["price"],
            "numericChangePercent": chg_pct,
            "dayHigh": q["dayHigh"],
            "dayLow": q["dayLow"],
            "asOf": q["asOf"],
            "source": q["source"],
            "marketState": q["marketState"],
            "isPositive": is_pos,
            "note": f"{q['note']}{state_suffix}",
        })
    return formatted


def _pick_next_three_high_impact_events(cal_payload: Dict[str, Any]) -> Tuple[List[Dict[str, Any]], Optional[str]]:
    if cal_payload.get("status") == "error" or cal_payload.get("error"):
        return [], "economic_calendar"
    events = cal_payload.get("events") or []
    upcoming_or_live = [
        ev
        for ev in events
        if str(ev.get("impact", "")).lower() == "high"
        and (ev.get("status") in {"upcoming", "live"} or int(ev.get("minutesToEvent", -999)) >= -15)
    ]
    upcoming_or_live.sort(key=lambda e: str(e.get("utcDatetime", "")))
    if not upcoming_or_live:
        return [], "no_upcoming_high_impact_events"
    return upcoming_or_live[:3], None


async def _generate_hinglish_brief_via_gemini(prompt: str) -> str:
    """Invoke Gemini model cleanly to draft the grounded 5-line Hinglish market brief."""
    settings = get_settings()
    api_key = settings.get_sanitized_gemini_key()
    if not api_key:
        raise RuntimeError("GEMINI_API_KEY missing or invalid")

    discovery = get_gemini_discovery_state()
    model_id = (
        discovery.active_chat_model
        or (settings.CHAT_MODEL_FALLBACKS[0] if settings.CHAT_MODEL_FALLBACKS else settings.CHAT_MODEL)
    )
    if discovery.discovery_succeeded and model_id not in discovery.raw_models and settings.TITLE_MODEL in discovery.raw_models:
        model_id = settings.TITLE_MODEL

    client = genai.Client(api_key=api_key)

    def _call() -> str:
        resp = client.models.generate_content(
            model=model_id,
            contents=prompt,
            config=types.GenerateContentConfig(
                temperature=0.2,
                max_output_tokens=360,
            ),
        )
        return (getattr(resp, "text", None) or "").strip()

    return await asyncio.to_thread(_call)


def _normalize_five_lines(raw_text: str) -> List[str]:
    text = re.sub(r"```[a-zA-Z]*\n?|```", "", raw_text or "").strip()
    raw_lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
    cleaned: List[str] = []
    for ln in raw_lines:
        if "not financial advice" in ln.lower():
            continue
        stripped = re.sub(r"^(?:\d+[.)]\s*|[-*•]\s*)", "", ln).strip()
        if stripped:
            cleaned.append(stripped)

    if len(cleaned) > 5:
        cleaned = cleaned[:5]
    elif 0 < len(cleaned) < 5:
        while len(cleaned) < 5:
            cleaned.append("Iske alawa koi additional verified live figure current snapshot me available nahi hai.")
    return cleaned


async def get_market_brief(force_refresh: bool = False) -> Dict[str, Any]:
    """Generate and cache (10 min) a 5-line Hinglish AI brief grounded ONLY in snapshot + next 3 high-impact events."""
    now_epoch = time.time()
    cached_payload = _brief_cache["payload"]
    if (
        not force_refresh
        and cached_payload is not None
        and (now_epoch - float(_brief_cache["timestamp"])) < BRIEF_CACHE_TTL_SECONDS
    ):
        result = dict(cached_payload)
        result["cached"] = True
        return result

    snapshot, cal_payload = await asyncio.gather(
        get_market_snapshot(force_refresh=force_refresh),
        get_economic_calendar(force_refresh=force_refresh, impact="high"),
    )

    quotes = snapshot.get("quotes") or []
    missing_symbols = list(snapshot.get("missingSymbols") or [])
    events_used, cal_missing_flag = _pick_next_three_high_impact_events(cal_payload)

    missing_data: List[str] = []
    if not quotes:
        missing_data.append("quotes")
    elif missing_symbols:
        missing_data.extend(f"quote:{sym}" for sym in missing_symbols)
    if cal_missing_flag:
        missing_data.append(cal_missing_flag)

    as_of_iso = snapshot.get("asOf") or _iso_from_epoch(now_epoch, now_epoch)
    mood = snapshot.get("mood", "mixed")

    # If both live quotes and high-impact events are completely missing, refuse to guess numbers.
    if not quotes and not events_used:
        fallback_lines = [
            f"Market Brief ({as_of_iso}): Live market quotes abhi unavailable hain, koi number guess nahi kiya ja raha.",
            f"Market Mood currently '{mood}' hai kyunki VIX, DXY, equities aur yields ka live data missing hai.",
            "USD/INR, Gold, Silver, Brent, Crypto aur major indices ke rates upstream feed se nahi mil paaye.",
            "Upcoming high-impact economic calendar events bhi abhi unavailable hain.",
            "Kripya kuch der baad refresh karein taaki verified live numbers par summary ban sake.",
        ]
        return {
            "status": "ok",
            "timestamp": now_epoch,
            "asOf": as_of_iso,
            "cached": False,
            "cacheTtlSeconds": BRIEF_CACHE_TTL_SECONDS,
            "mood": mood,
            "lines": fallback_lines,
            "footer": BRIEF_FOOTER,
            "brief": "\n".join(fallback_lines) + f"\n\n{BRIEF_FOOTER}",
            "eventsUsed": [],
            "missingData": missing_data,
            "error": None,
        }

    compact_snapshot = {
        "asOf": as_of_iso,
        "mood": mood,
        "moodReasons": snapshot.get("reasons") or [],
        "quotes": [
            {
                "symbol": q["symbol"],
                "price": q["displayPrice"],
                "changePercent": f"{float(q['changePercent']):+.2f}%",
                "dayRange": f"{q['dayLow']} - {q['dayHigh']}" if q.get("dayLow") is not None and q.get("dayHigh") is not None else "unavailable",
                "marketState": q["marketState"],
                "source": q["source"],
            }
            for q in quotes
        ],
        "missingSymbols": missing_symbols,
    }
    compact_events = [
        {
            "title": ev.get("title"),
            "currency": ev.get("currency"),
            "istDatetime": ev.get("istDatetime"),
            "forecast": ev.get("forecast"),
            "previous": ev.get("previous"),
            "status": ev.get("status"),
        }
        for ev in events_used
    ]

    prompt = (
        "You are a disciplined macro markets analyst. Write a market brief using ONLY the verified JSON data below.\n"
        "STRICT RULES:\n"
        "1. Language: Natural Hinglish (Roman-script Hindi mixed with English financial terms).\n"
        "2. Length: EXACTLY 5 concise single-sentence lines (numbered 1 to 5).\n"
        "3. Facts & Numbers: Cite ONLY numbers, rates, percentages, marketState (e.g. closed/open), and event details present in SNAPSHOT and HIGH_IMPACT_EVENTS. NEVER invent or guess missing numbers.\n"
        "4. Missing Data: If any quotes, missingSymbols, or calendar events are empty/missing/unavailable, clearly say in Hinglish that that data is unavailable right now.\n"
        "5. Do NOT add any greeting, markdown code block, or footer disclaimer (footer is added separately).\n\n"
        f"SNAPSHOT:\n{json.dumps(compact_snapshot, ensure_ascii=False)}\n\n"
        f"HIGH_IMPACT_EVENTS (next up to 3):\n"
        f"{json.dumps(compact_events, ensure_ascii=False) if compact_events else 'UNAVAILABLE / NONE UPCOMING'}\n"
    )

    try:
        raw_text = await _generate_hinglish_brief_via_gemini(prompt)
        lines = _normalize_five_lines(raw_text)
        if not lines:
            raise ValueError("Empty Gemini brief response")
    except Exception as exc:
        logger.warning("Gemini market brief unavailable: %s", redact_secrets(str(exc)))
        return {
            "status": "error",
            "timestamp": now_epoch,
            "asOf": as_of_iso,
            "cached": False,
            "cacheTtlSeconds": BRIEF_CACHE_TTL_SECONDS,
            "mood": mood,
            "lines": [],
            "footer": BRIEF_FOOTER,
            "brief": "",
            "eventsUsed": events_used,
            "missingData": missing_data,
            "error": BRIEF_ERROR_GEMINI_UNAVAILABLE,
        }

    full_brief = "\n".join(lines) + f"\n\n{BRIEF_FOOTER}"
    payload = {
        "status": "ok",
        "timestamp": now_epoch,
        "asOf": as_of_iso,
        "cached": False,
        "cacheTtlSeconds": BRIEF_CACHE_TTL_SECONDS,
        "mood": mood,
        "lines": lines,
        "footer": BRIEF_FOOTER,
        "brief": full_brief,
        "eventsUsed": events_used,
        "missingData": missing_data,
        "error": None,
    }
    _brief_cache["payload"] = dict(payload)
    _brief_cache["timestamp"] = now_epoch
    return payload
