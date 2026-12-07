"""
Unified Live Market Data Facade for HiTech.

Exposes normalized real-time quotes, shared caching/poller, multi-provider fallbacks,
symbol resolution (English/Hindi/Hinglish + Yahoo search), sparkline history, SSE deltas,
gold INR parity calculation, and Gemini tool declarations.
"""

from backend.services.live_data.cache_poller import (
    clear_live_data_caches,
    get_active_watched_symbols,
    set_cached_quote_epoch_for_test,
    start_live_data_background_services,
    stop_live_data_background_services,
)
from backend.services.live_data.facade import (
    compute_gold_inr_parity,
    fetch_price_history,
    fetch_quotes,
    fetch_single_quote,
    search_symbols,
    startup_probe,
    stream_price_deltas,
)
from backend.services.live_data.models import (
    MAX_QUOTE_BATCH,
    TROY_OUNCE_IN_GRAMS,
    VALID_HISTORY_RANGES,
    SymbolSpec,
    format_as_of,
)
from backend.services.live_data.rate_limiter import (
    COINGECKO_MONTHLY_QUOTA,
    PROVIDER_BUCKETS,
    reset_rate_limiters_and_quotas,
)
from backend.services.live_data.symbols import (
    ALIAS_MAP,
    SYMBOL_REGISTRY,
    clear_symbol_resolution_cache,
    extract_symbols_from_query,
    resolve_static_symbol,
    resolve_symbol_async,
    search_local_symbols,
)
from backend.services.live_data.tools import (
    MARKET_TOOLS,
    execute_market_tool,
)

__all__ = [
    "ALIAS_MAP",
    "COINGECKO_MONTHLY_QUOTA",
    "MARKET_TOOLS",
    "MAX_QUOTE_BATCH",
    "PROVIDER_BUCKETS",
    "SYMBOL_REGISTRY",
    "TROY_OUNCE_IN_GRAMS",
    "VALID_HISTORY_RANGES",
    "SymbolSpec",
    "clear_live_data_caches",
    "clear_symbol_resolution_cache",
    "compute_gold_inr_parity",
    "execute_market_tool",
    "extract_symbols_from_query",
    "fetch_price_history",
    "fetch_quotes",
    "fetch_single_quote",
    "format_as_of",
    "get_active_watched_symbols",
    "reset_rate_limiters_and_quotas",
    "resolve_static_symbol",
    "resolve_symbol_async",
    "search_local_symbols",
    "search_symbols",
    "set_cached_quote_epoch_for_test",
    "start_live_data_background_services",
    "startup_probe",
    "stop_live_data_background_services",
    "stream_price_deltas",
]
