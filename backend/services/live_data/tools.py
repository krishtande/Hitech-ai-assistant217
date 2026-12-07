import json
import logging
from typing import Any, Dict, List

from google.genai import types

from backend.services.economic_calendar import get_economic_calendar
from backend.services.live_data.facade import (
    compute_gold_inr_parity,
    fetch_price_history,
    fetch_quotes,
)
from backend.services.live_data.symbols import resolve_static_symbol
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.tools")

_DECLARATIONS = [
    types.FunctionDeclaration(
        name="get_live_price",
        description=(
            "Fetch live price, 24h/1d change, day high/low, 'asOf' timestamp in UTC & IST, "
            "source, delayedMinutes, and marketState (LIVE | DELAYED | CLOSED | STALE) for one or more symbols "
            "(supports canonical IDs like BTC, ETH, USDINR, XAUUSD, NIFTY50, RELIANCE, AAPL, plus aliases like "
            "gold/sona, silver/chandi, dollar rupee, crude oil). Also computes international-parity INR/10g "
            "estimate when XAUUSD & USDINR are queried."
        ),
        parameters=types.Schema(
            type=types.Type.OBJECT,
            properties={
                "symbols": types.Schema(
                    type=types.Type.ARRAY,
                    items=types.Schema(type=types.Type.STRING),
                    description="List of ticker symbols, asset names, or Hinglish/Hindi aliases (e.g. ['BTC'], ['XAUUSD', 'USDINR']).",
                ),
            },
            required=["symbols"],
        ),
    ),
    types.FunctionDeclaration(
        name="get_price_history",
        description="Fetch intraday or multi-day historical OHLCV points for a market symbol.",
        parameters=types.Schema(
            type=types.Type.OBJECT,
            properties={
                "symbol": types.Schema(
                    type=types.Type.STRING,
                    description="Symbol or alias (e.g. 'BTC', 'NIFTY50', 'AAPL', 'USDINR').",
                ),
                "range": types.Schema(
                    type=types.Type.STRING,
                    description="Timeframe: '1d', '5d', '1mo', '3mo', '6mo', or '1y'. Defaults to '1d'.",
                ),
            },
            required=["symbol"],
        ),
    ),
    types.FunctionDeclaration(
        name="get_market_snapshot",
        description=(
            "Fetch broad live snapshot across FX (USDINR, DXY, EURUSD, GBPUSD, USDJPY), Commodities (Gold, Silver, Brent), "
            "Equities (Nifty 50, Sensex, S&P 500, NASDAQ 100), Crypto (BTC, ETH), VIX, US 10Y yield, plus risk-on/risk-off mood."
        ),
        parameters=types.Schema(
            type=types.Type.OBJECT,
            properties={},
        ),
    ),
    types.FunctionDeclaration(
        name="get_economic_events",
        description="Fetch upcoming/released macro economic calendar events (CPI, NFP, FOMC, RBI, GDP) in IST and UTC.",
        parameters=types.Schema(
            type=types.Type.OBJECT,
            properties={
                "days": types.Schema(
                    type=types.Type.INTEGER,
                    description="Number of days ahead starting today (default 7).",
                ),
                "impact": types.Schema(
                    type=types.Type.STRING,
                    description="Comma-separated impact filter: 'high', 'medium', 'low', 'holiday' (default 'high,medium').",
                ),
            },
        ),
    ),
]

MARKET_TOOLS = types.Tool(function_declarations=_DECLARATIONS)


async def execute_market_tool(name: str, args: Dict[str, Any]) -> Dict[str, Any]:
    """Execute one declared Gemini market tool and return JSON-serializable structured data."""
    fn = (name or "").strip()
    raw_args = args or {}

    try:
        if fn == "get_live_price":
            raw_syms = raw_args.get("symbols")
            if isinstance(raw_syms, str):
                sym_list = [s.strip() for s in raw_syms.split(",") if s.strip()]
            elif isinstance(raw_syms, list):
                sym_list = [str(s).strip() for s in raw_syms if str(s).strip()]
            else:
                sym_list = []

            if not sym_list:
                return {"ok": False, "error": "EMPTY_SYMBOLS", "message": "No symbols provided."}

            # Ensure gold queries automatically also retrieve USDINR so INR parity estimate is always ready
            expanded: List[str] = list(sym_list)
            has_gold = any((resolve_static_symbol(s) and resolve_static_symbol(s).canonical == "XAUUSD") for s in sym_list)
            has_usdinr = any((resolve_static_symbol(s) and resolve_static_symbol(s).canonical == "USDINR") for s in sym_list)
            if has_gold and not has_usdinr and len(expanded) < 20:
                expanded.append("USDINR")

            res = await fetch_quotes(expanded)
            quotes = res.get("quotes") or []
            not_found = res.get("notFound") or []
            unavailable = res.get("unavailable") or []

            by_sym = {q["symbol"]: q for q in quotes}
            gold_parity = compute_gold_inr_parity(by_sym) if ("XAUUSD" in by_sym and "USDINR" in by_sym) else None

            if not quotes:
                if not_found and not unavailable:
                    return {
                        "ok": False,
                        "error": "SYMBOL_NOT_FOUND",
                        "notFound": not_found,
                        "message": f"Symbol not found: {', '.join(not_found)}",
                    }
                return {
                    "ok": False,
                    "error": "LIVE_PRICE_UNAVAILABLE",
                    "notFound": not_found,
                    "unavailable": unavailable,
                    "message": "live price abhi nahi mil paya",
                }

            out: Dict[str, Any] = {
                "ok": True,
                "stale": bool(res.get("stale")),
                "quotes": quotes,
                "notFound": not_found,
                "unavailable": unavailable,
            }
            if gold_parity:
                out["goldInrParity"] = gold_parity
            return out

        if fn == "get_price_history":
            sym = str(raw_args.get("symbol") or "").strip()
            rng = str(raw_args.get("range") or "1d").strip()
            res = await fetch_price_history(sym, rng)
            if res.get("status") != "ok":
                return {
                    "ok": False,
                    "error": res.get("error") or "HISTORY_UNAVAILABLE",
                    "message": "live price abhi nahi mil paya",
                }
            pts = res.get("points") or []
            summary: Dict[str, Any] = {
                "ok": True,
                "symbol": res["symbol"],
                "name": res["name"],
                "range": res["range"],
                "source": res.get("source"),
                "count": len(pts),
            }
            if pts:
                summary["latest"] = pts[-1]
                summary["first"] = pts[0]
                summary["high"] = max(p["high"] for p in pts if p.get("high") is not None)
                summary["low"] = min(p["low"] for p in pts if p.get("low") is not None)
                summary["pointsSample"] = pts[-24:]
            return summary

        if fn == "get_market_snapshot":
            from backend.services.market import get_market_snapshot
            snap = await get_market_snapshot()
            quotes = snap.get("quotes") or []
            if snap.get("status") == "error" and not quotes:
                return {"ok": False, "error": "LIVE_PRICE_UNAVAILABLE", "message": "live price abhi nahi mil paya"}
            return {
                "ok": True,
                "asOf": snap.get("asOf"),
                "mood": snap.get("mood"),
                "reasons": snap.get("reasons") or [],
                "quotes": quotes,
                "missingSymbols": snap.get("missingSymbols") or [],
            }

        if fn == "get_economic_events":
            days_raw = raw_args.get("days", 7)
            try:
                days = max(0, min(30, int(days_raw)))
            except (TypeError, ValueError):
                days = 7
            impact = str(raw_args.get("impact") or "high,medium").strip() or None
            cal = await get_economic_calendar(days=days, impact=impact)
            if cal.get("status") == "error" and not cal.get("events"):
                return {
                    "ok": False,
                    "error": cal.get("error") or "CALENDAR_UNAVAILABLE",
                    "message": "Economic calendar events abhi unavailable hain.",
                }
            return {
                "ok": True,
                "stale": bool(cal.get("stale")),
                "fetchedAt": cal.get("fetchedAt"),
                "events": (cal.get("events") or [])[:15],
            }

        return {"ok": False, "error": "UNKNOWN_TOOL", "message": f"Unknown tool: {fn}"}

    except Exception as exc:
        logger.warning("[MarketTools] Tool '%s' execution failed: %s", fn, redact_secrets(str(exc)))
        return {
            "ok": False,
            "error": "LIVE_PRICE_UNAVAILABLE",
            "message": "live price abhi nahi mil paya",
        }
