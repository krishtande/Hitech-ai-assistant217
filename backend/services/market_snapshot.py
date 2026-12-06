"""
Live market, forex, commodity (gold/crude), and economic calendar snapshot fetcher
used to inject real timestamped CONTEXT blocks into LLM prompts.
"""

import asyncio
import datetime
import logging
import re
import time
from typing import Any, Dict, List, Optional

import httpx

from backend.prompts.system import format_ist_timestamp

logger = logging.getLogger("hitech.market_snapshot")

_SNAPSHOT_CACHE: Optional[Dict[str, Any]] = None
_SNAPSHOT_TIME: float = 0.0
_SNAPSHOT_TTL_SECONDS: float = 60.0

_MARKET_MACRO_PATTERN = re.compile(
    r"\b("
    r"markets?|forex|fx|fomc|cpi|nfp|pce|ppi|gdp|"
    r"gold|xau|silver|xag|bitcoin|btc|ethereum|eth|crude|oil|wti|brent|"
    r"yields?|treasury|fed|federal\s+reserve|interest\s+rates?|repo\s+rate|rbi|"
    r"inflation|usdinr|usd/inr|eurusd|eur/usd|gbpusd|gbp/usd|dxy|"
    r"nifty|sensex|nasdaq|s&p|economic\s+calendar|rate\s+decision"
    r")\b",
    re.IGNORECASE,
)


def is_market_or_macro_query(text: str) -> bool:
    """Returns True if the query touches market, forex, gold, CPI, or FOMC topics."""
    if not text or "=== attached document context ===" in text.lower():
        return False
    return bool(_MARKET_MACRO_PATTERN.search(text))


async def _fetch_live_quotes_no_fake(client: httpx.AsyncClient) -> List[Dict[str, Any]]:
    """Fetches live spot crypto, equities, commodities, yields, and FX rates."""
    quotes: List[Dict[str, Any]] = []

    # 1. Binance Crypto Spot
    try:
        crypto_resp = await client.get(
            "https://api.binance.com/api/v3/ticker/24hr",
            params={"symbols": '["BTCUSDT","ETHUSDT"]'},
        )
        if crypto_resp.status_code == 200:
            cryptos = {item["symbol"]: item for item in crypto_resp.json()}
            for sym, label in [("BTCUSDT", "Bitcoin (BTC/USD)"), ("ETHUSDT", "Ethereum (ETH/USD)")]:
                if sym in cryptos:
                    item = cryptos[sym]
                    p = float(item.get("lastPrice", 0))
                    c = float(item.get("priceChangePercent", 0))
                    quotes.append({
                        "label": label,
                        "symbol": sym,
                        "price": f"${p:,.2f}",
                        "change": f"{c:+.2f}%",
                        "source": "Binance",
                    })
    except Exception as exc:
        logger.warning(f"[MarketSnapshot] Binance fetch failed: {exc}")

    # 2. Yahoo Finance equities, commodities, treasury yields, and FX pairs
    yahoo_specs = [
        ("Gold (XAU/USD)", "GC=F", "$", 2),
        ("Crude Oil (WTI)", "CL=F", "$", 2),
        ("NIFTY 50", "^NSEI", "", 2),
        ("BSE Sensex", "^BSESN", "", 2),
        ("S&P 500", "^GSPC", "", 2),
        ("Nasdaq 100 ETF", "QQQ", "$", 2),
        ("US 10Y Treasury Yield", "^TNX", "", 2),
        ("USD/INR", "USDINR=X", "₹", 4),
        ("EUR/USD", "EURUSD=X", "", 4),
        ("GBP/USD", "GBPUSD=X", "", 4),
        ("US Dollar Index (DXY)", "DX-Y.NYB", "", 2),
    ]

    responses = await asyncio.gather(
        *[
            client.get(f"https://query2.finance.yahoo.com/v8/finance/chart/{code}?interval=1d")
            for _, code, _, _ in yahoo_specs
        ],
        return_exceptions=True,
    )

    for (label, code, prefix, decimals), resp in zip(yahoo_specs, responses):
        if isinstance(resp, Exception) or getattr(resp, "status_code", 0) != 200:
            continue
        try:
            meta = resp.json()["chart"]["result"][0]["meta"]
            price = meta.get("regularMarketPrice")
            prev = meta.get("chartPreviousClose") or meta.get("previousClose")
            if price is None:
                continue
            chg_str = ""
            if prev and prev > 0:
                chg_pct = ((price - prev) / prev) * 100.0
                chg_str = f"{chg_pct:+.2f}%"
            if "Yield" in label:
                price_str = f"{price:.2f}%"
            else:
                price_str = f"{prefix}{price:,.{decimals}f}"
            quotes.append({
                "label": label,
                "symbol": code,
                "price": price_str,
                "change": chg_str or "N/A",
                "source": "Yahoo Finance",
            })
        except Exception:
            continue

    return quotes


async def _fetch_live_calendar_no_fake(client: httpx.AsyncClient) -> List[Dict[str, Any]]:
    """Fetches live weekly macro economic calendar events without static fake entries."""
    events: List[Dict[str, Any]] = []
    try:
        resp = await client.get("https://nfs.faireconomy.media/ff_calendar_thisweek.json")
        if resp.status_code != 200:
            return []
        for item in resp.json():
            title = (item.get("title") or "").strip()
            impact = (item.get("impact") or "").strip()
            date_str = (item.get("date") or "").strip()
            country = (item.get("country") or "").strip()
            if not title or not date_str:
                continue
            is_key = impact in ("High", "Medium") or any(
                k in title.lower()
                for k in ("fomc", "cpi", "fed", "gdp", "payroll", "nfp", "rate", "inflation", "pce")
            )
            if not is_key:
                continue
            time_display = date_str
            try:
                dt = datetime.datetime.fromisoformat(date_str)
                time_display = dt.strftime("%Y-%m-%d %I:%M %p %Z").strip()
            except Exception:
                pass
            events.append({
                "country": country or "GLOBAL",
                "title": title,
                "impact": impact or "Unknown",
                "when": time_display,
                "forecast": item.get("forecast") or "N/A",
                "previous": item.get("previous") or "N/A",
            })
    except Exception as exc:
        logger.warning(f"[MarketSnapshot] Economic calendar fetch failed: {exc}")
    return events[:8]


async def fetch_market_snapshot(force_refresh: bool = False) -> Dict[str, Any]:
    """
    Fetches live market quotes and economic calendar events with a timestamp.
    Returns empty lists on failure instead of fabricated numbers.
    """
    global _SNAPSHOT_CACHE, _SNAPSHOT_TIME
    now = time.time()
    if (
        not force_refresh
        and _SNAPSHOT_CACHE is not None
        and (now - _SNAPSHOT_TIME < _SNAPSHOT_TTL_SECONDS)
    ):
        return _SNAPSHOT_CACHE

    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
        "Accept": "application/json, text/plain, */*",
    }

    quotes: List[Dict[str, Any]] = []
    events: List[Dict[str, Any]] = []
    async with httpx.AsyncClient(timeout=4.5, headers=headers) as client:
        quotes, events = await asyncio.gather(
            _fetch_live_quotes_no_fake(client),
            _fetch_live_calendar_no_fake(client),
        )

    snapshot = {
        "fetched_at_ist": format_ist_timestamp(),
        "fetched_at_unix": now,
        "quotes": quotes,
        "events": events,
    }
    if quotes or events:
        _SNAPSHOT_CACHE = snapshot
        _SNAPSHOT_TIME = now
    return snapshot


async def build_market_context_block(
    query: str,
    *,
    force_refresh: bool = False,
) -> Optional[str]:
    """
    If `query` relates to markets/forex/gold/CPI/FOMC, fetches live data and
    formats a timestamped CONTEXT block for injection into the LLM prompt.
    """
    if not is_market_or_macro_query(query):
        return None

    try:
        snapshot = await asyncio.wait_for(
            fetch_market_snapshot(force_refresh=force_refresh),
            timeout=5.5,
        )
    except Exception as exc:
        logger.warning(f"[MarketSnapshot] Snapshot timed out or failed: {exc}")
        snapshot = {
            "fetched_at_ist": format_ist_timestamp(),
            "quotes": [],
            "events": [],
        }

    ts = snapshot.get("fetched_at_ist") or format_ist_timestamp()
    quotes = snapshot.get("quotes") or []
    events = snapshot.get("events") or []

    lines = [
        f"CONTEXT [Live Market & Macro Snapshot — Fetched: {ts}]",
    ]

    if quotes:
        lines.append("Live Quotes:")
        for q in quotes:
            lines.append(
                f"- {q['label']} ({q['symbol']}): {q['price']} (24h/1d: {q['change']}) [Source: {q['source']}]"
            )
    else:
        lines.append("Live Quotes: Currently unavailable (upstream feed unreachable or timed out).")

    if events:
        lines.append("Upcoming Economic / Forex Calendar (This Week):")
        for ev in events:
            lines.append(
                f"- [{ev['impact']}] {ev['country']} · {ev['title']} — {ev['when']} "
                f"(Forecast: {ev['forecast']}, Previous: {ev['previous']})"
            )
    else:
        lines.append("Economic Calendar Feed: No live weekly events retrieved right now.")

    lines.append(
        "Instruction for using this CONTEXT: Answer the user's actual question directly. "
        "Cite only numbers/dates present in the CONTEXT above (with the snapshot timestamp) when discussing live rates/events; "
        "if a live price or event date requested by the user is missing or unavailable above, state clearly that live data is currently unavailable instead of guessing."
    )
    return "\n".join(lines)
