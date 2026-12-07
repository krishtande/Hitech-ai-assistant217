import asyncio
import json
import logging
import re
from typing import Any, Callable, Dict, Iterable, List, Optional, Tuple

from google.genai import types

from backend.config import get_settings
from backend.services.gemini_models import get_gemini_discovery_state
from backend.services.live_data.models import SymbolSpec
from backend.services.security import redact_secrets

logger = logging.getLogger("hitech.live_data.symbols")

# ------------------------------------------------------------------------------
# Canonical Symbol Registry
# ------------------------------------------------------------------------------

SYMBOL_REGISTRY: Dict[str, SymbolSpec] = {
    # Crypto
    "BTC": SymbolSpec("BTC", "Bitcoin Spot", "crypto", decimals=2, prefix="$", binance_symbol="BTCUSDT", coingecko_id="bitcoin", yahoo_symbol="BTC-USD", twelvedata_symbol="BTC/USD", snapshot_symbol="BTC", note="Crypto Spot Index"),
    "ETH": SymbolSpec("ETH", "Ethereum Spot", "crypto", decimals=2, prefix="$", binance_symbol="ETHUSDT", coingecko_id="ethereum", yahoo_symbol="ETH-USD", twelvedata_symbol="ETH/USD", snapshot_symbol="ETH", note="Crypto Spot Index"),
    "BNB": SymbolSpec("BNB", "BNB Spot", "crypto", decimals=2, prefix="$", binance_symbol="BNBUSDT", coingecko_id="binancecoin", yahoo_symbol="BNB-USD", twelvedata_symbol="BNB/USD"),
    "SOL": SymbolSpec("SOL", "Solana Spot", "crypto", decimals=2, prefix="$", binance_symbol="SOLUSDT", coingecko_id="solana", yahoo_symbol="SOL-USD", twelvedata_symbol="SOL/USD"),
    "XRP": SymbolSpec("XRP", "XRP Spot", "crypto", decimals=4, prefix="$", binance_symbol="XRPUSDT", coingecko_id="ripple", yahoo_symbol="XRP-USD", twelvedata_symbol="XRP/USD"),
    "DOGE": SymbolSpec("DOGE", "Dogecoin Spot", "crypto", decimals=4, prefix="$", binance_symbol="DOGEUSDT", coingecko_id="dogecoin", yahoo_symbol="DOGE-USD", twelvedata_symbol="DOGE/USD"),

    # Forex
    "USDINR": SymbolSpec("USDINR", "US Dollar / Indian Rupee", "forex", decimals=4, prefix="₹", yahoo_symbol="INR=X", yahoo_alt_symbols=("USDINR=X",), twelvedata_symbol="USD/INR", snapshot_symbol="USD/INR", note="Global Spot FX"),
    "EURUSD": SymbolSpec("EURUSD", "Euro / US Dollar", "forex", decimals=4, prefix="", yahoo_symbol="EURUSD=X", twelvedata_symbol="EUR/USD", snapshot_symbol="EUR/USD", note="Global Spot FX"),
    "GBPUSD": SymbolSpec("GBPUSD", "British Pound / US Dollar", "forex", decimals=4, prefix="", yahoo_symbol="GBPUSD=X", twelvedata_symbol="GBP/USD", snapshot_symbol="GBP/USD", note="Global Spot FX"),
    "USDJPY": SymbolSpec("USDJPY", "US Dollar / Japanese Yen", "forex", decimals=2, prefix="", yahoo_symbol="JPY=X", yahoo_alt_symbols=("USDJPY=X",), twelvedata_symbol="USD/JPY", snapshot_symbol="USD/JPY", note="Global Spot FX"),
    "AUDUSD": SymbolSpec("AUDUSD", "Australian Dollar / US Dollar", "forex", decimals=4, prefix="", yahoo_symbol="AUDUSD=X", twelvedata_symbol="AUD/USD", note="Global Spot FX"),
    "USDCAD": SymbolSpec("USDCAD", "US Dollar / Canadian Dollar", "forex", decimals=4, prefix="", yahoo_symbol="USDCAD=X", twelvedata_symbol="USD/CAD", note="Global Spot FX"),
    "EURINR": SymbolSpec("EURINR", "Euro / Indian Rupee", "forex", decimals=4, prefix="₹", yahoo_symbol="EURINR=X", twelvedata_symbol="EUR/INR", note="Global Spot FX"),

    # Commodities
    "XAUUSD": SymbolSpec("XAUUSD", "COMEX Gold Futures", "commodity", decimals=2, prefix="$", yahoo_symbol="GC=F", yahoo_alt_symbols=("XAUUSD=X",), twelvedata_symbol="XAU/USD", snapshot_symbol="Gold", note="Precious Metals Benchmark"),
    "XAGUSD": SymbolSpec("XAGUSD", "COMEX Silver Futures", "commodity", decimals=2, prefix="$", yahoo_symbol="SI=F", yahoo_alt_symbols=("XAGUSD=X",), twelvedata_symbol="XAG/USD", snapshot_symbol="Silver", note="Precious Metals Futures"),
    "WTI": SymbolSpec("WTI", "WTI Crude Oil Futures", "commodity", decimals=2, prefix="$", yahoo_symbol="CL=F", twelvedata_symbol="WTI/USD", note="NYMEX Crude Energy Benchmark"),
    "BRENT": SymbolSpec("BRENT", "Brent Crude Oil Futures", "commodity", decimals=2, prefix="$", yahoo_symbol="BZ=F", twelvedata_symbol="BRENT/USD", snapshot_symbol="Brent", note="ICE Brent Energy Benchmark"),
    "NATGAS": SymbolSpec("NATGAS", "Henry Hub Natural Gas", "commodity", decimals=3, prefix="$", yahoo_symbol="NG=F", twelvedata_symbol="NG/USD", note="NYMEX Natural Gas Benchmark"),

    # Indices
    "NIFTY50": SymbolSpec("NIFTY50", "NIFTY 50 Index", "index", decimals=2, prefix="", yahoo_symbol="^NSEI", twelvedata_symbol="NIFTY", snapshot_symbol="Nifty 50", note="National Stock Exchange India"),
    "SENSEX": SymbolSpec("SENSEX", "BSE SENSEX Index", "index", decimals=2, prefix="", yahoo_symbol="^BSESN", twelvedata_symbol="BSESN", snapshot_symbol="Sensex", note="Bombay Stock Exchange Benchmark"),
    "BANKNIFTY": SymbolSpec("BANKNIFTY", "NIFTY Bank Index", "index", decimals=2, prefix="", yahoo_symbol="^NSEBANK", note="National Stock Exchange Banking Index"),
    "SP500": SymbolSpec("SP500", "S&P 500 Index", "index", decimals=2, prefix="", yahoo_symbol="^GSPC", twelvedata_symbol="SPX", snapshot_symbol="S&P 500", note="US Large Cap Benchmark"),
    "NASDAQ100": SymbolSpec("NASDAQ100", "NASDAQ 100", "index", decimals=2, prefix="$", yahoo_symbol="^NDX", yahoo_alt_symbols=("QQQ",), twelvedata_symbol="NDX", snapshot_symbol="NASDAQ 100", note="NASDAQ-100 Benchmark"),
    "DOW": SymbolSpec("DOW", "Dow Jones Industrial Average", "index", decimals=2, prefix="", yahoo_symbol="^DJI", twelvedata_symbol="DJI", note="US Blue-Chip Benchmark"),
    "FTSE": SymbolSpec("FTSE", "FTSE 100 Index", "index", decimals=2, prefix="", yahoo_symbol="^FTSE", note="London Stock Exchange Benchmark"),
    "NIKKEI": SymbolSpec("NIKKEI", "Nikkei 225 Index", "index", decimals=2, prefix="", yahoo_symbol="^N225", note="Tokyo Stock Exchange Benchmark"),
    "DAX": SymbolSpec("DAX", "DAX Performance Index", "index", decimals=2, prefix="", yahoo_symbol="^GDAXI", note="Frankfurt Stock Exchange Benchmark"),

    # Macro Benchmarks
    "DXY": SymbolSpec("DXY", "US Dollar Index", "macro", decimals=2, prefix="", yahoo_symbol="DX-Y.NYB", twelvedata_symbol="DXY", snapshot_symbol="DXY", note="ICE US Dollar Index"),
    "VIX": SymbolSpec("VIX", "CBOE Volatility Index", "macro", decimals=2, prefix="", yahoo_symbol="^VIX", twelvedata_symbol="VIX", snapshot_symbol="VIX", note="Equity Volatility Gauge"),
    "US10Y": SymbolSpec("US10Y", "US 10-Year Treasury Yield", "macro", decimals=2, prefix="", is_yield=True, yahoo_symbol="^TNX", snapshot_symbol="US 10Y", note="Cboe 10-Year Treasury Yield"),

    # Indian Equities (NSE)
    "RELIANCE": SymbolSpec("RELIANCE", "Reliance Industries Ltd", "indian_stock", decimals=2, prefix="₹", yahoo_symbol="RELIANCE.NS", yahoo_alt_symbols=("RELIANCE.BO",), twelvedata_symbol="RELIANCE:NSE", note="NSE India"),
    "TCS": SymbolSpec("TCS", "Tata Consultancy Services Ltd", "indian_stock", decimals=2, prefix="₹", yahoo_symbol="TCS.NS", yahoo_alt_symbols=("TCS.BO",), twelvedata_symbol="TCS:NSE", note="NSE India"),
    "INFY": SymbolSpec("INFY", "Infosys Ltd", "indian_stock", decimals=2, prefix="₹", yahoo_symbol="INFY.NS", yahoo_alt_symbols=("INFY.BO",), twelvedata_symbol="INFY:NSE", note="NSE India"),
    "HDFCBANK": SymbolSpec("HDFCBANK", "HDFC Bank Ltd", "indian_stock", decimals=2, prefix="₹", yahoo_symbol="HDFCBANK.NS", yahoo_alt_symbols=("HDFCBANK.BO",), twelvedata_symbol="HDFCBANK:NSE", note="NSE India"),
    "ICICIBANK": SymbolSpec("ICICIBANK", "ICICI Bank Ltd", "indian_stock", decimals=2, prefix="₹", yahoo_symbol="ICICIBANK.NS", yahoo_alt_symbols=("ICICIBANK.BO",), twelvedata_symbol="ICICIBANK:NSE", note="NSE India"),
    "SBIN": SymbolSpec("SBIN", "State Bank of India", "indian_stock", decimals=2, prefix="₹", yahoo_symbol="SBIN.NS", yahoo_alt_symbols=("SBIN.BO",), twelvedata_symbol="SBIN:NSE", note="NSE India"),

    # US Equities
    "AAPL": SymbolSpec("AAPL", "Apple Inc.", "us_stock", decimals=2, prefix="$", yahoo_symbol="AAPL", twelvedata_symbol="AAPL", finnhub_symbol="AAPL", note="NASDAQ"),
    "MSFT": SymbolSpec("MSFT", "Microsoft Corporation", "us_stock", decimals=2, prefix="$", yahoo_symbol="MSFT", twelvedata_symbol="MSFT", finnhub_symbol="MSFT", note="NASDAQ"),
    "NVDA": SymbolSpec("NVDA", "NVIDIA Corporation", "us_stock", decimals=2, prefix="$", yahoo_symbol="NVDA", twelvedata_symbol="NVDA", finnhub_symbol="NVDA", note="NASDAQ"),
    "TSLA": SymbolSpec("TSLA", "Tesla, Inc.", "us_stock", decimals=2, prefix="$", yahoo_symbol="TSLA", twelvedata_symbol="TSLA", finnhub_symbol="TSLA", note="NASDAQ"),
    "GOOGL": SymbolSpec("GOOGL", "Alphabet Inc.", "us_stock", decimals=2, prefix="$", yahoo_symbol="GOOGL", twelvedata_symbol="GOOGL", finnhub_symbol="GOOGL", note="NASDAQ"),
    "AMZN": SymbolSpec("AMZN", "Amazon.com, Inc.", "us_stock", decimals=2, prefix="$", yahoo_symbol="AMZN", twelvedata_symbol="AMZN", finnhub_symbol="AMZN", note="NASDAQ"),
}

# ------------------------------------------------------------------------------
# Alias Map (English, Hindi Devanagari, Hinglish, Market Tickers)
# ------------------------------------------------------------------------------

ALIAS_MAP: Dict[str, str] = {
    # Crypto
    "btc": "BTC",
    "bitcoin": "BTC",
    "btcusdt": "BTC",
    "btc-usd": "BTC",
    "btc usd": "BTC",
    "बिटकॉइन": "BTC",
    "बिटकोइन": "BTC",
    "eth": "ETH",
    "ethereum": "ETH",
    "ether": "ETH",
    "ethusdt": "ETH",
    "eth-usd": "ETH",
    "इथेरियम": "ETH",
    "bnb": "BNB",
    "binance coin": "BNB",
    "bnbusdt": "BNB",
    "sol": "SOL",
    "solana": "SOL",
    "solusdt": "SOL",
    "xrp": "XRP",
    "ripple": "XRP",
    "xrpusdt": "XRP",
    "doge": "DOGE",
    "dogecoin": "DOGE",
    "dogeusdt": "DOGE",

    # Forex
    "usdinr": "USDINR",
    "usd inr": "USDINR",
    "usd/inr": "USDINR",
    "inr=x": "USDINR",
    "usdinr=x": "USDINR",
    "dollar rupee": "USDINR",
    "rupee dollar": "USDINR",
    "dollar rate": "USDINR",
    "dollar price": "USDINR",
    "dollar bhav": "USDINR",
    "dollar": "USDINR",
    "डॉलर": "USDINR",
    "डॉलर रुपया": "USDINR",
    "eurusd": "EURUSD",
    "eur usd": "EURUSD",
    "eur/usd": "EURUSD",
    "eurusd=x": "EURUSD",
    "euro dollar": "EURUSD",
    "gbpusd": "GBPUSD",
    "gbp usd": "GBPUSD",
    "gbp/usd": "GBPUSD",
    "gbpusd=x": "GBPUSD",
    "pound dollar": "GBPUSD",
    "usdjpy": "USDJPY",
    "usd jpy": "USDJPY",
    "usd/jpy": "USDJPY",
    "jpy=x": "USDJPY",
    "dollar yen": "USDJPY",
    "audusd": "AUDUSD",
    "aud usd": "AUDUSD",
    "aud/usd": "AUDUSD",
    "usdcad": "USDCAD",
    "usd cad": "USDCAD",
    "usd/cad": "USDCAD",
    "eurinr": "EURINR",
    "eur inr": "EURINR",
    "eur/inr": "EURINR",
    "euro rupee": "EURINR",

    # Commodities
    "xauusd": "XAUUSD",
    "xau": "XAUUSD",
    "xau/usd": "XAUUSD",
    "gold": "XAUUSD",
    "gc=f": "XAUUSD",
    "sona": "XAUUSD",
    "sone": "XAUUSD",
    "sone ka rate": "XAUUSD",
    "sone ka bhav": "XAUUSD",
    "sona price": "XAUUSD",
    "gold rate": "XAUUSD",
    "gold price": "XAUUSD",
    "सोना": "XAUUSD",
    "सोने": "XAUUSD",
    "सोने का भाव": "XAUUSD",
    "सोने का रेट": "XAUUSD",
    "xagusd": "XAGUSD",
    "xag": "XAGUSD",
    "xag/usd": "XAGUSD",
    "silver": "XAGUSD",
    "si=f": "XAGUSD",
    "chandi": "XAGUSD",
    "chandi ka rate": "XAGUSD",
    "chandi ka bhav": "XAGUSD",
    "चांदी": "XAGUSD",
    "चाँदी": "XAGUSD",
    "wti": "WTI",
    "crude": "WTI",
    "oil": "WTI",
    "crude oil": "WTI",
    "wti crude": "WTI",
    "cl=f": "WTI",
    "tel": "WTI",
    "kachcha tel": "WTI",
    "कच्चा तेल": "WTI",
    "brent": "BRENT",
    "brent crude": "BRENT",
    "brent oil": "BRENT",
    "bz=f": "BRENT",
    "natgas": "NATGAS",
    "natural gas": "NATGAS",
    "ng=f": "NATGAS",

    # Indices
    "nifty": "NIFTY50",
    "nifty50": "NIFTY50",
    "nifty 50": "NIFTY50",
    "^nsei": "NIFTY50",
    "nse nifty": "NIFTY50",
    "निफ्टी": "NIFTY50",
    "निफ्टी 50": "NIFTY50",
    "sensex": "SENSEX",
    "bse sensex": "SENSEX",
    "^bsesn": "SENSEX",
    "सेंसेक्स": "SENSEX",
    "banknifty": "BANKNIFTY",
    "bank nifty": "BANKNIFTY",
    "nifty bank": "BANKNIFTY",
    "^nsebank": "BANKNIFTY",
    "बैंक निफ्टी": "BANKNIFTY",
    "sp500": "SP500",
    "s&p": "SP500",
    "s&p 500": "SP500",
    "s&p500": "SP500",
    "spx": "SP500",
    "^gspc": "SP500",
    "nasdaq100": "NASDAQ100",
    "nasdaq 100": "NASDAQ100",
    "nasdaq": "NASDAQ100",
    "ndx": "NASDAQ100",
    "^ndx": "NASDAQ100",
    "qqq": "NASDAQ100",
    "dow": "DOW",
    "dow jones": "DOW",
    "djia": "DOW",
    "^dji": "DOW",
    "ftse": "FTSE",
    "ftse 100": "FTSE",
    "ftse100": "FTSE",
    "^ftse": "FTSE",
    "nikkei": "NIKKEI",
    "nikkei 225": "NIKKEI",
    "nikkei225": "NIKKEI",
    "^n225": "NIKKEI",
    "dax": "DAX",
    "dax 40": "DAX",
    "^gdaxi": "DAX",

    # Macro
    "dxy": "DXY",
    "dollar index": "DXY",
    "us dollar index": "DXY",
    "dx-y.nyb": "DXY",
    "vix": "VIX",
    "cboe vix": "VIX",
    "^vix": "VIX",
    "us10y": "US10Y",
    "us 10y": "US10Y",
    "10y yield": "US10Y",
    "treasury yield": "US10Y",
    "^tnx": "US10Y",

    # Indian Equities
    "reliance": "RELIANCE",
    "reliance industries": "RELIANCE",
    "reliance.ns": "RELIANCE",
    "ril": "RELIANCE",
    "रिलायंस": "RELIANCE",
    "tcs": "TCS",
    "tata consultancy": "TCS",
    "tcs.ns": "TCS",
    "infy": "INFY",
    "infosys": "INFY",
    "infy.ns": "INFY",
    "hdfcbank": "HDFCBANK",
    "hdfc bank": "HDFCBANK",
    "hdfc": "HDFCBANK",
    "hdfcbank.ns": "HDFCBANK",
    "icicibank": "ICICIBANK",
    "icici bank": "ICICIBANK",
    "icici": "ICICIBANK",
    "icicibank.ns": "ICICIBANK",
    "sbin": "SBIN",
    "sbi": "SBIN",
    "state bank of india": "SBIN",
    "sbin.ns": "SBIN",

    # US Equities
    "aapl": "AAPL",
    "apple": "AAPL",
    "msft": "MSFT",
    "microsoft": "MSFT",
    "nvda": "NVDA",
    "nvidia": "NVDA",
    "tsla": "TSLA",
    "tesla": "TSLA",
    "googl": "GOOGL",
    "goog": "GOOGL",
    "google": "GOOGL",
    "alphabet": "GOOGL",
    "amzn": "AMZN",
    "amazon": "AMZN",
}

_PHRASE_FILLER_RE = re.compile(
    r"\b(?:ka|ki|ke|rate|rates|price|prices|bhav|value|today|abhi|live|current|share|stock|kya|chal|raha|hai|kitna|kitni|mein|me|batao|bataiye|tell|check|what|is|the|of|how|much|please|in|inr|rupees|rs)\b",
    re.IGNORECASE,
)

# Pre-sorted multi-word/single aliases longest first for phrase scanning
_SORTED_ALIASES = sorted(ALIAS_MAP.keys(), key=len, reverse=True)
_DYNAMIC_RESOLVED_CACHE: Dict[str, Optional[SymbolSpec]] = {}


def clear_symbol_resolution_cache() -> None:
    _DYNAMIC_RESOLVED_CACHE.clear()


def _normalize_token(raw: str) -> str:
    text = (raw or "").strip().lower()
    text = re.sub(r"[?.,!\"'`():;]+", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text


def resolve_static_symbol(query_or_symbol: str) -> Optional[SymbolSpec]:
    """
    Synchronously resolve canonical symbols and English/Hindi/Hinglish aliases.
    Returns None if not found in the static registry/alias map.
    """
    norm = _normalize_token(query_or_symbol)
    if not norm:
        return None

    upper = norm.upper().replace(" ", "")
    if upper in SYMBOL_REGISTRY:
        return SYMBOL_REGISTRY[upper]

    if norm in ALIAS_MAP:
        return SYMBOL_REGISTRY[ALIAS_MAP[norm]]

    compact = norm.replace(" ", "")
    if compact in ALIAS_MAP:
        return SYMBOL_REGISTRY[ALIAS_MAP[compact]]

    # Strip Hindi/Hinglish/English question filler words ("sone ka rate" -> "sone")
    stripped = _PHRASE_FILLER_RE.sub(" ", norm)
    stripped = re.sub(r"\s+", " ", stripped).strip()
    if stripped:
        if stripped.upper() in SYMBOL_REGISTRY:
            return SYMBOL_REGISTRY[stripped.upper()]
        if stripped in ALIAS_MAP:
            return SYMBOL_REGISTRY[ALIAS_MAP[stripped]]

    # Longest-alias phrase boundary match inside longer strings
    for alias in _SORTED_ALIASES:
        if len(alias) < 2:
            continue
        if any(ord(ch) > 127 for ch in alias):
            if alias in norm:
                return SYMBOL_REGISTRY[ALIAS_MAP[alias]]
        else:
            if re.search(rf"(?<![a-z0-9]){re.escape(alias)}(?![a-z0-9])", norm):
                return SYMBOL_REGISTRY[ALIAS_MAP[alias]]

    return None


def extract_symbols_from_query(text: str, *, max_symbols: int = 6) -> List[SymbolSpec]:
    """Extract all recognized canonical symbols referenced in a natural-language question."""
    norm = _normalize_token(text)
    if not norm:
        return []
    found: List[SymbolSpec] = []
    seen = set()

    for alias in _SORTED_ALIASES:
        canonical = ALIAS_MAP[alias]
        if canonical in seen:
            continue
        matched = False
        if any(ord(ch) > 127 for ch in alias):
            matched = alias in norm
        else:
            matched = re.search(rf"(?<![a-z0-9]){re.escape(alias)}(?![a-z0-9])", norm) is not None
        if matched:
            seen.add(canonical)
            found.append(SYMBOL_REGISTRY[canonical])
            if len(found) >= max_symbols:
                break
    return found


def search_local_symbols(query: str, *, limit: int = 10) -> List[Dict[str, str]]:
    """Fast local search across SYMBOL_REGISTRY + aliases."""
    q = _normalize_token(query)
    if not q:
        return []
    matches: List[Tuple[int, SymbolSpec]] = []
    seen = set()

    exact = resolve_static_symbol(q)
    if exact:
        seen.add(exact.canonical)
        matches.append((100, exact))

    for spec in SYMBOL_REGISTRY.values():
        if spec.canonical in seen:
            continue
        haystack = f"{spec.canonical.lower()} {spec.name.lower()} {(spec.yahoo_symbol or '').lower()}"
        if q in haystack:
            seen.add(spec.canonical)
            score = 80 if spec.canonical.lower().startswith(q) or spec.name.lower().startswith(q) else 50
            matches.append((score, spec))

    for alias, canonical in ALIAS_MAP.items():
        if canonical in seen:
            continue
        if q in alias:
            seen.add(canonical)
            matches.append((60, SYMBOL_REGISTRY[canonical]))

    matches.sort(key=lambda item: (-item[0], item[1].canonical))
    return [
        {
            "symbol": spec.canonical,
            "name": spec.name,
            "category": spec.category,
            "yahooSymbol": spec.yahoo_symbol or "",
            "source": "registry",
        }
        for _, spec in matches[:limit]
    ]


def _spec_from_yahoo_candidate(item: Dict[str, Any], raw_query: str) -> SymbolSpec:
    ticker = str(item.get("symbol") or "").strip().upper()
    name = str(item.get("shortname") or item.get("longname") or ticker).strip()
    quote_type = str(item.get("quoteType") or "").upper()
    exchange = str(item.get("exchange") or "").upper()

    if quote_type == "CRYPTOCURRENCY":
        category = "crypto"
        prefix = "$"
        base = ticker.replace("-USD", "")
        coingecko_guess = None
        if base in SYMBOL_REGISTRY:
            return SYMBOL_REGISTRY[base]
    elif quote_type == "CURRENCY":
        category = "forex"
        prefix = "₹" if ticker.endswith("INR=X") else ""
    elif quote_type == "INDEX":
        category = "index"
        prefix = ""
    elif quote_type in {"FUTURE", "COMMODITY"}:
        category = "commodity"
        prefix = "$"
    elif ticker.endswith(".NS") or ticker.endswith(".BO") or exchange in {"NSI", "BSE", "BOM"}:
        category = "indian_stock"
        prefix = "₹"
    else:
        category = "us_stock" if quote_type == "EQUITY" else "other"
        prefix = "$" if category == "us_stock" else ""

    canonical = re.sub(r"[^A-Z0-9.=^-]", "", ticker) or raw_query.upper()[:16]
    if category == "indian_stock" and "." in canonical:
        canonical = canonical.split(".")[0]

    return SymbolSpec(
        canonical=canonical,
        name=name,
        category=category,  # type: ignore[arg-type]
        decimals=4 if category == "forex" else 2,
        prefix=prefix,
        yahoo_symbol=ticker,
        finnhub_symbol=ticker if category == "us_stock" else None,
        twelvedata_symbol=ticker if category in {"us_stock", "forex"} else None,
        dynamic=True,
    )


async def _disambiguate_with_llm(
    query: str,
    candidates: List[Dict[str, Any]],
    *,
    client: Any = None,
    settings: Any = None,
) -> Optional[Dict[str, Any]]:
    """Ask cheap TITLE_MODEL only when Yahoo search returns multiple ambiguous tickers."""
    if client is None:
        settings = settings or get_settings()
        api_key = settings.get_sanitized_gemini_key()
        if not api_key:
            return None
        from google import genai
        client = genai.Client(api_key=api_key)

    settings = settings or get_settings()
    title_model = getattr(settings, "TITLE_MODEL", "gemini-3.5-flash-lite")
    discovery = get_gemini_discovery_state()
    if discovery.discovery_succeeded and title_model not in discovery.raw_models and discovery.active_chat_model:
        title_model = discovery.active_chat_model

    compact = [
        {
            "symbol": c.get("symbol"),
            "name": c.get("shortname") or c.get("longname"),
            "type": c.get("quoteType"),
            "exchange": c.get("exchange"),
        }
        for c in candidates[:5]
    ]
    prompt = (
        f"User looked up ticker for: '{query[:120]}'.\n"
        f"Candidates: {json.dumps(compact, ensure_ascii=False)}\n"
        'Pick the best matching candidate symbol or null if none fit. Return JSON ONLY: {"symbol": "TICKER_OR_NULL"}'
    )
    try:
        def _call():
            return client.models.generate_content(
                model=title_model,
                contents=prompt,
                config=types.GenerateContentConfig(
                    temperature=0.0,
                    max_output_tokens=40,
                    response_mime_type="application/json",
                ),
            )

        resp = await asyncio.wait_for(asyncio.to_thread(_call), timeout=3.5)
        raw = re.sub(r"^```(?:json)?\s*|\s*```$", "", (getattr(resp, "text", "") or "").strip(), flags=re.IGNORECASE)
        picked = (json.loads(raw).get("symbol") or "").strip().upper()
        for c in candidates[:5]:
            if str(c.get("symbol") or "").strip().upper() == picked:
                return c
    except Exception as exc:
        logger.debug("[Symbols] LLM disambiguation failed cleanly: %s", redact_secrets(str(exc)))
    return None


async def resolve_symbol_async(
    raw_query: str,
    *,
    yahoo_search_fn: Optional[Callable[[str], Any]] = None,
    llm_client: Any = None,
    settings: Any = None,
) -> Optional[SymbolSpec]:
    """
    Resolve static symbol/alias first, then fall back to Yahoo search for unknown names,
    asking TITLE_MODEL only if candidates remain ambiguous.
    """
    static_spec = resolve_static_symbol(raw_query)
    if static_spec is not None:
        return static_spec

    cleaned = _normalize_token(raw_query)
    cleaned = _PHRASE_FILLER_RE.sub(" ", cleaned)
    cleaned = re.sub(r"\s+", " ", cleaned).strip()
    if not cleaned or len(cleaned) < 2:
        return None

    if cleaned in _DYNAMIC_RESOLVED_CACHE:
        return _DYNAMIC_RESOLVED_CACHE[cleaned]

    if yahoo_search_fn is None:
        from backend.services.live_data.yahoo_provider import search_yahoo_tickers
        yahoo_search_fn = search_yahoo_tickers

    try:
        candidates = await yahoo_search_fn(cleaned)
    except Exception as exc:
        logger.warning("[Symbols] Yahoo search failed for '%s': %s", cleaned, redact_secrets(str(exc)))
        return None

    usable = [
        c
        for c in (candidates or [])
        if isinstance(c, dict)
        and c.get("symbol")
        and str(c.get("quoteType") or "").upper() in {"EQUITY", "INDEX", "CURRENCY", "CRYPTOCURRENCY", "ETF", "FUTURE", "COMMODITY"}
    ]
    if not usable:
        _DYNAMIC_RESOLVED_CACHE[cleaned] = None
        return None

    chosen = usable[0]
    if len(usable) > 1:
        top_sym = str(usable[0].get("symbol") or "").upper()
        top_name = str(usable[0].get("shortname") or usable[0].get("longname") or "").lower()
        exact_hit = top_sym in {cleaned.upper(), f"{cleaned.upper()}.NS", f"{cleaned.upper()}.BO"} or cleaned == top_name
        if not exact_hit:
            disambiguated = await _disambiguate_with_llm(cleaned, usable, client=llm_client, settings=settings)
            if disambiguated is not None:
                chosen = disambiguated

    spec = _spec_from_yahoo_candidate(chosen, cleaned)
    _DYNAMIC_RESOLVED_CACHE[cleaned] = spec
    return spec
