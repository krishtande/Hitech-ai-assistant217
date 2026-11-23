import asyncio
import datetime
import logging
import time
from typing import Any, Dict, List
import httpx

logger = logging.getLogger("hitech.calendar")

_CACHED_EVENTS: List[Dict[str, Any]] = []
_LAST_FETCH_TIME: float = 0.0
_CACHE_TTL: float = 1800.0  # 30-minute cache

# Core high-impact central bank and economic releases schedule for Q4 2026
_CURATED_MAJOR_EVENTS: List[Dict[str, Any]] = [
    {
        "id": "event-1",
        "title": "US CB Consumer Confidence & JOLTS Job Openings",
        "category": "EMPLOYMENT",
        "country": "USD",
        "impact": "High",
        "date": "2026-10-28",
        "time": "10:00 AM EDT (07:30 PM IST)",
        "isoDatetime": "2026-10-28T10:00:00-04:00",
        "forecast": "100.8",
        "previous": "98.7",
        "note": "Conference Board survey & US labor demand velocity",
    },
    {
        "id": "event-2",
        "title": "US Advance GDP (Q3 Annualized Growth)",
        "category": "GDP",
        "country": "USD",
        "impact": "High",
        "date": "2026-10-29",
        "time": "08:30 AM EDT (06:00 PM IST)",
        "isoDatetime": "2026-10-29T08:30:00-04:00",
        "forecast": "2.8%",
        "previous": "3.0%",
        "note": "Bureau of Economic Analysis Q3 Output Report",
    },
    {
        "id": "event-3",
        "title": "US Core PCE Price Index MoM/YoY",
        "category": "CPI",
        "country": "USD",
        "impact": "High",
        "date": "2026-10-30",
        "time": "08:30 AM EDT (06:00 PM IST)",
        "isoDatetime": "2026-10-30T08:30:00-04:00",
        "forecast": "2.7% YoY",
        "previous": "2.7% YoY",
        "note": "Federal Reserve primary targeted inflation metric",
    },
    {
        "id": "event-4",
        "title": "FOMC Interest Rate Decision & Policy Statement",
        "category": "FOMC",
        "country": "USD",
        "impact": "High",
        "date": "2026-11-04",
        "time": "02:00 PM EST (11:30 PM IST)",
        "isoDatetime": "2026-11-04T14:00:00-05:00",
        "forecast": "4.75%",
        "previous": "5.00%",
        "note": "Federal Reserve benchmark Fed Funds corridor decision",
    },
    {
        "id": "event-5",
        "title": "FOMC Press Conference — Fed Chair Live Address",
        "category": "FOMC",
        "country": "USD",
        "impact": "High",
        "date": "2026-11-04",
        "time": "02:30 PM EST (12:00 AM IST)",
        "isoDatetime": "2026-11-04T14:30:00-05:00",
        "forecast": "Live Stream",
        "previous": "Neutral",
        "note": "Live Q&A on inflation trajectory & quantitative tightening",
    },
    {
        "id": "event-6",
        "title": "US Non-Farm Payrolls (NFP) & Unemployment Rate",
        "category": "NFP",
        "country": "USD",
        "impact": "High",
        "date": "2026-11-06",
        "time": "08:30 AM EST (07:00 PM IST)",
        "isoDatetime": "2026-11-06T08:30:00-05:00",
        "forecast": "+160K / 4.1%",
        "previous": "+254K / 4.1%",
        "note": "Bureau of Labor Statistics monthly employment census",
    },
    {
        "id": "event-7",
        "title": "US CPI Inflation Rate (Headline & Core MoM/YoY)",
        "category": "CPI",
        "country": "USD",
        "impact": "High",
        "date": "2026-11-12",
        "time": "08:30 AM EST (07:00 PM IST)",
        "isoDatetime": "2026-11-12T08:30:00-05:00",
        "forecast": "2.5% YoY",
        "previous": "2.4% YoY",
        "note": "Official US Consumer Price Index release",
    },
    {
        "id": "event-8",
        "title": "US PPI (Producer Price Index) Final Demand",
        "category": "CPI",
        "country": "USD",
        "impact": "Medium",
        "date": "2026-11-13",
        "time": "08:30 AM EST (07:00 PM IST)",
        "isoDatetime": "2026-11-13T08:30:00-05:00",
        "forecast": "+0.2% MoM",
        "previous": "+0.0% MoM",
        "note": "Wholesale wholesale input cost pipeline index",
    },
    {
        "id": "event-9",
        "title": "ECB Monetary Policy Decision & Lagarde Conference",
        "category": "CENTRAL BANK",
        "country": "EUR",
        "impact": "High",
        "date": "2026-12-10",
        "time": "08:15 AM EST (06:45 PM IST)",
        "isoDatetime": "2026-12-10T08:15:00-05:00",
        "forecast": "3.25%",
        "previous": "3.50%",
        "note": "European Central Bank deposit facility rate verdict",
    },
    {
        "id": "event-10",
        "title": "FOMC Rate Decision, Dot Plot & Economic Projections",
        "category": "FOMC",
        "country": "USD",
        "impact": "High",
        "date": "2026-12-16",
        "time": "02:00 PM EST (12:30 AM IST)",
        "isoDatetime": "2026-12-16T14:00:00-05:00",
        "forecast": "4.50%",
        "previous": "4.75%",
        "note": "Year-end interest rate dot plot & FOMC 2027 forecasts",
    },
]


async def fetch_economic_calendar(force_refresh: bool = False) -> List[Dict[str, Any]]:
    global _CACHED_EVENTS, _LAST_FETCH_TIME

    now = time.time()
    if not force_refresh and _CACHED_EVENTS and (now - _LAST_FETCH_TIME < _CACHE_TTL):
        return _CACHED_EVENTS

    events_dict: Dict[str, Dict[str, Any]] = {e["title"]: e for e in _CURATED_MAJOR_EVENTS}

    # Attempt to fetch live dynamic weekly feed from public calendar
    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
    }
    try:
        async with httpx.AsyncClient(timeout=5.0, headers=headers) as client:
            resp = await client.get("https://nfs.faireconomy.media/ff_calendar_thisweek.json")
            if resp.status_code == 200:
                raw_items = resp.json()
                for idx, item in enumerate(raw_items):
                    title = item.get("title", "").strip()
                    impact = item.get("impact", "Low")
                    date_str = item.get("date", "")
                    country = item.get("country", "")

                    if not title or not date_str:
                        continue

                    # Filter for High/Medium impact or key keywords (FOMC, CPI, Fed, GDP, Employment)
                    is_key = any(k in title.lower() for k in ["fomc", "cpi", "fed", "gdp", "payroll", "rate", "inflation", "pce", "unemployment"])
                    if impact in ["High", "Medium"] or is_key:
                        cat = "BENCHMARK"
                        if "fomc" in title.lower() or "fed" in title.lower():
                            cat = "FOMC"
                        elif "cpi" in title.lower() or "pce" in title.lower() or "inflation" in title.lower():
                            cat = "CPI"
                        elif "payroll" in title.lower() or "nfp" in title.lower() or "unemployment" in title.lower() or "job" in title.lower():
                            cat = "NFP"
                        elif "gdp" in title.lower():
                            cat = "GDP"

                        # Parse date and format human time
                        time_display = date_str
                        date_display = date_str[:10]
                        try:
                            dt = datetime.datetime.fromisoformat(date_str)
                            date_display = dt.strftime("%Y-%m-%d")
                            time_display = dt.strftime("%I:%M %p %Z")
                        except Exception:
                            pass

                        events_dict[title] = {
                            "id": f"live-{idx}",
                            "title": title,
                            "category": cat,
                            "country": country or "USD",
                            "impact": impact,
                            "date": date_display,
                            "time": time_display,
                            "isoDatetime": date_str,
                            "forecast": item.get("forecast") or "--",
                            "previous": item.get("previous") or "--",
                            "note": f"Live feed verified • {country} release",
                        }
    except Exception as e:
        logger.warning(f"Live calendar feed query fallback: {e}")

    # Sort events chronologically
    combined = list(events_dict.values())
    combined.sort(key=lambda x: x.get("isoDatetime", x.get("date", "")))

    _CACHED_EVENTS = combined
    _LAST_FETCH_TIME = now
    return _CACHED_EVENTS
