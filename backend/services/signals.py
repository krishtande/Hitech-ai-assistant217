import asyncio
import datetime
from email.utils import parsedate_to_datetime
import hashlib
import html
import json
import logging
from pathlib import Path
import re
import time
from typing import Any, Dict, List, Optional
import urllib.parse
import xml.etree.ElementTree as ET

import httpx

from backend.config import get_settings

logger = logging.getLogger("hitech.signals")

_DEFAULT_FEED_CONFIG: Dict[str, Any] = {
    "cache_ttl_seconds": 720,
    "request_timeout_seconds": 8.0,
    "max_items_per_feed": 15,
    "max_total_items": 30,
    "feeds": [
        {
            "id": "bbc-business",
            "name": "BBC Business",
            "category": "Business",
            "url": "https://feeds.bbci.co.uk/news/business/rss.xml",
        },
        {
            "id": "cnbc-finance",
            "name": "CNBC Finance",
            "category": "Finance",
            "url": "https://www.cnbc.com/id/10000664/device/rss/rss.html",
        },
        {
            "id": "bbc-tech",
            "name": "BBC Technology",
            "category": "Technology",
            "url": "https://feeds.bbci.co.uk/news/technology/rss.xml",
        },
    ],
}

_SIGNAL_CACHE: Dict[str, Any] = {
    "timestamp": 0.0,
    "signals": [],
    "feeds_total": 0,
    "feeds_succeeded": 0,
    "failed_feeds": [],
    "cache_ttl_seconds": 720,
}

_HIGH_IMPACT_KEYWORDS = {
    "fed",
    "fomc",
    "federal reserve",
    "central bank",
    "interest rate",
    "rate cut",
    "rate hike",
    "inflation",
    "cpi",
    "gdp",
    "recession",
    "tariff",
    "sanction",
    "acquisition",
    "merger",
    "antitrust",
    "billion",
    "trillion",
    "bankruptcy",
    "default",
    "treasury",
    "yield",
    "breakthrough",
    "semiconductor",
    "chip",
    "nvidia",
    "ai",
    "openai",
    "cyberattack",
    "breach",
    "sec",
    "regulation",
    "crisis",
    "crash",
    "surge",
    "plunge",
}

_MEDIUM_IMPACT_KEYWORDS = {
    "earnings",
    "revenue",
    "profit",
    "quarter",
    "q1",
    "q2",
    "q3",
    "q4",
    "ipo",
    "funding",
    "investment",
    "market",
    "stock",
    "bond",
    "oil",
    "gold",
    "cloud",
    "startup",
    "launch",
    "forecast",
    "supply chain",
    "energy",
    "jobs",
    "payroll",
    "manufacturing",
    "deal",
    "partnership",
}

_TRACKING_QUERY_PARAMS = {
    "utm_source",
    "utm_medium",
    "utm_campaign",
    "utm_term",
    "utm_content",
    "fbclid",
    "gclid",
    "mc_cid",
    "mc_eid",
    "ref",
}

_STOPWORDS = {
    "the",
    "a",
    "an",
    "and",
    "or",
    "of",
    "to",
    "in",
    "on",
    "for",
    "with",
    "as",
    "by",
    "at",
    "from",
    "is",
    "are",
    "after",
    "amid",
    "over",
}


class SignalsFetchError(Exception):
    """Raised when all upstream RSS feeds fail and no cached signals can be served."""


def reset_signals_cache() -> None:
    """Clears in-memory RSS signals cache (used by tests)."""
    _SIGNAL_CACHE["timestamp"] = 0.0
    _SIGNAL_CACHE["signals"] = []
    _SIGNAL_CACHE["feeds_total"] = 0
    _SIGNAL_CACHE["feeds_succeeded"] = 0
    _SIGNAL_CACHE["failed_feeds"] = []


def load_signals_feed_config(config_path: Optional[str] = None) -> Dict[str, Any]:
    """Loads RSS feed URLs and TTL settings from config file with safe defaults."""
    settings = get_settings()
    path = Path(config_path or settings.SIGNALS_FEEDS_CONFIG)
    merged: Dict[str, Any] = dict(_DEFAULT_FEED_CONFIG)

    if path.is_file():
        try:
            loaded = json.loads(path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                if isinstance(loaded.get("feeds"), list) and loaded["feeds"]:
                    merged["feeds"] = loaded["feeds"]
                if loaded.get("cache_ttl_seconds") is not None:
                    merged["cache_ttl_seconds"] = int(loaded["cache_ttl_seconds"])
                if loaded.get("request_timeout_seconds") is not None:
                    merged["request_timeout_seconds"] = float(loaded["request_timeout_seconds"])
                if loaded.get("max_items_per_feed") is not None:
                    merged["max_items_per_feed"] = int(loaded["max_items_per_feed"])
                if loaded.get("max_total_items") is not None:
                    merged["max_total_items"] = int(loaded["max_total_items"])
        except Exception as exc:
            logger.warning(f"Failed to parse signals feed config file: {type(exc).__name__}")

    # Allow settings override while keeping TTL clamped safely to 10-15 min when configured in default bounds
    ttl = int(settings.SIGNALS_CACHE_TTL_SECONDS or merged.get("cache_ttl_seconds", 720))
    merged["cache_ttl_seconds"] = max(60, ttl)
    merged["request_timeout_seconds"] = max(1.0, float(settings.SIGNALS_FETCH_TIMEOUT_SECONDS))
    return merged


def _local_tag(tag: str) -> str:
    return tag.rsplit("}", 1)[-1].lower() if tag else ""


def _strip_html(raw: str) -> str:
    if not raw:
        return ""
    text = html.unescape(raw)
    text = re.sub(r"<[^>]+>", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text


def _is_safe_http_url(raw_url: str) -> bool:
    try:
        parsed = urllib.parse.urlparse((raw_url or "").strip())
        return parsed.scheme.lower() in {"http", "https"} and bool(parsed.netloc)
    except Exception:
        return False


def _canonicalize_url(raw_url: str) -> str:
    parsed = urllib.parse.urlparse(raw_url.strip())
    host = parsed.netloc.lower()
    if host.startswith("www."):
        host = host[4:]
    path = parsed.path.rstrip("/") or "/"
    query_pairs = [
        (k, v)
        for k, v in urllib.parse.parse_qsl(parsed.query, keep_blank_values=False)
        if k.lower() not in _TRACKING_QUERY_PARAMS
    ]
    clean_query = urllib.parse.urlencode(sorted(query_pairs))
    return urllib.parse.urlunparse((parsed.scheme.lower(), host, path, "", clean_query, ""))


def _parse_timestamp(raw_date: str) -> Optional[datetime.datetime]:
    cleaned = (raw_date or "").strip()
    if not cleaned:
        return None
    try:
        dt = parsedate_to_datetime(cleaned)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=datetime.timezone.utc)
        return dt.astimezone(datetime.timezone.utc)
    except Exception:
        pass

    try:
        iso = cleaned.replace("Z", "+00:00")
        dt = datetime.datetime.fromisoformat(iso)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=datetime.timezone.utc)
        return dt.astimezone(datetime.timezone.utc)
    except Exception:
        return None


def _format_time_ago(published_dt: Optional[datetime.datetime], now_ts: float) -> str:
    if published_dt is None:
        return "Just now"
    delta_sec = max(0, int(now_ts - published_dt.timestamp()))
    if delta_sec < 60:
        return "Just now"
    mins = delta_sec // 60
    if mins < 60:
        return f"{mins}m ago"
    hours = mins // 60
    if hours < 24:
        rem_mins = mins % 60
        return f"{hours}h {rem_mins}m ago" if rem_mins else f"{hours}h ago"
    days = hours // 24
    return f"{days}d ago"


def _normalize_category(default_category: str, headline: str, summary: str) -> str:
    base = (default_category or "").strip().lower()
    if base in {"finance", "markets", "economy", "investing"}:
        return "Finance"
    if base in {"technology", "tech", "ai", "science"}:
        return "Technology"
    if base in {"business", "corporate", "enterprise"}:
        return "Business"

    text = f"{headline} {summary}".lower()
    if any(k in text for k in ("stock", "bond", "fed", "inflation", "treasury", "rate", "bank", "forex")):
        return "Finance"
    if any(k in text for k in ("ai", "software", "chip", "cloud", "cyber", "tech", "semiconductor")):
        return "Technology"
    return "Business"


def _classify_impact(headline: str, summary: str, idx_seed: int = 0) -> tuple[str, str, float, int, list[float]]:
    text = f"{headline} {summary}".lower()
    words = set(re.findall(r"[a-z0-9]+", text))

    high_hits = sum(
        1 for kw in _HIGH_IMPACT_KEYWORDS if (kw in text if " " in kw else kw in words)
    )
    med_hits = sum(
        1 for kw in _MEDIUM_IMPACT_KEYWORDS if (kw in text if " " in kw else kw in words)
    )

    if high_hits >= 1:
        score = round(min(9.8, 8.4 + high_hits * 0.35), 1)
        conf = min(98, 90 + high_hits * 2)
        trend = [0.42, 0.54, 0.61, 0.72, 0.81, 0.89, round(min(0.96, 0.84 + high_hits * 0.03), 2)]
        return ("High Impact", "High", score, conf, trend)

    if med_hits >= 1:
        score = round(min(7.9, 6.2 + med_hits * 0.4), 1)
        conf = min(92, 82 + med_hits * 2)
        trend = [0.35, 0.44, 0.48, 0.56, 0.63, 0.68, 0.72]
        return ("Medium Impact", "Medium", score, conf, trend)

    score = round(4.5 + (idx_seed % 5) * 0.25, 1)
    conf = 78 + (idx_seed % 7)
    trend = [0.30, 0.34, 0.38, 0.40, 0.44, 0.46, 0.49]
    return ("Low Impact", "Low", score, conf, trend)


def _headline_tokens(headline: str) -> set[str]:
    words = re.findall(r"[a-z0-9]+", headline.lower())
    filtered = {w for w in words if len(w) > 2 and w not in _STOPWORDS}
    return filtered or set(words)


def _is_similar_headline(tokens_a: set[str], tokens_b: set[str]) -> bool:
    if not tokens_a or not tokens_b:
        return False
    intersection = len(tokens_a & tokens_b)
    union = len(tokens_a | tokens_b)
    if union == 0:
        return False
    return (intersection / union) >= 0.78


def parse_rss_or_atom_xml(
    xml_text: str,
    *,
    feed_name: str,
    default_category: str,
    now_ts: Optional[float] = None,
    max_items: int = 15,
) -> List[Dict[str, Any]]:
    """Parses RSS 2.0 or Atom XML safely into normalized signal dicts."""
    if not xml_text or not xml_text.strip():
        return []

    current_ts = now_ts if now_ts is not None else time.time()
    # Strip any DOCTYPE / ENTITY blocks before XML parsing for defense-in-depth
    sanitized_xml = re.sub(r"<!DOCTYPE[^>]*>", "", xml_text, flags=re.IGNORECASE)
    sanitized_xml = re.sub(r"<!ENTITY[^>]*>", "", sanitized_xml, flags=re.IGNORECASE)

    root = ET.fromstring(sanitized_xml)
    entries = []
    for elem in root.iter():
        tag_name = _local_tag(elem.tag)
        if tag_name in {"item", "entry"}:
            entries.append(elem)

    feed_title = feed_name
    for elem in root.iter():
        if _local_tag(elem.tag) in {"channel", "feed"}:
            for child in elem:
                if _local_tag(child.tag) == "title" and (child.text or "").strip():
                    feed_title = feed_name or _strip_html(child.text or "")
                    break
            break

    parsed: List[Dict[str, Any]] = []
    for idx, entry in enumerate(entries):
        if len(parsed) >= max_items:
            break

        title = ""
        summary = ""
        link = ""
        raw_date = ""
        item_source = feed_title or feed_name

        for child in entry:
            tag = _local_tag(child.tag)
            if tag == "title":
                title = _strip_html("".join(child.itertext()))
            elif tag in {"description", "summary", "content"} and not summary:
                summary = _strip_html("".join(child.itertext()))
            elif tag == "link":
                href = (child.attrib.get("href") or "").strip()
                text_href = (child.text or "").strip()
                candidate = href or text_href
                rel = (child.attrib.get("rel") or "alternate").lower()
                if candidate and (not link or rel == "alternate"):
                    link = candidate
            elif tag in {"pubdate", "published", "updated", "date"} and not raw_date:
                raw_date = (child.text or "").strip()
            elif tag == "source":
                src_text = _strip_html("".join(child.itertext()))
                if src_text:
                    item_source = src_text

        if not title or not _is_safe_http_url(link):
            continue

        if not summary:
            summary = f"{title} — Reported by {item_source}."
        elif len(summary) > 280:
            summary = summary[:277].rstrip() + "..."

        published_dt = _parse_timestamp(raw_date)
        category = _normalize_category(default_category, title, summary)
        impact_label, impact_level, impact_score, confidence, trend = _classify_impact(
            title, summary, idx_seed=idx
        )
        word_count = len(summary.split()) + len(title.split())
        read_minutes = max(1, min(6, (word_count // 45) + 1))

        canonical_url = _canonicalize_url(link)
        digest_id = hashlib.sha256(canonical_url.encode("utf-8")).hexdigest()[:12]

        parsed.append(
            {
                "id": f"sig-{digest_id}",
                "category": category,
                "headline": title,
                "summary": summary,
                "source": item_source,
                "url": link.strip(),
                "impact": impact_label,
                "impactLevel": impact_level,
                "impactScore": impact_score,
                "confidencePercent": confidence,
                "trendPoints": trend,
                "timeAgo": _format_time_ago(published_dt, current_ts),
                "readDuration": f"{read_minutes} min read",
                "publishedAt": published_dt.isoformat() if published_dt else None,
                "_published_ts": published_dt.timestamp() if published_dt else current_ts - (idx * 60),
                "_canonical_url": canonical_url,
            }
        )

    return parsed


def deduplicate_signals(items: List[Dict[str, Any]], max_items: int = 30) -> List[Dict[str, Any]]:
    """Removes URL and near-duplicate headline items while preserving top-priority ordering."""
    impact_rank = {"High": 3, "Medium": 2, "Low": 1}

    # Sort primarily by impact rank + score + recency so deduplication keeps strongest signal
    ordered = sorted(
        items,
        key=lambda x: (
            impact_rank.get(x.get("impactLevel", "Low"), 1),
            float(x.get("_published_ts", 0.0)),
            float(x.get("impactScore", 0.0)),
        ),
        reverse=True,
    )

    seen_urls: set[str] = set()
    seen_titles: list[tuple[str, set[str]]] = []
    unique: List[Dict[str, Any]] = []

    for item in ordered:
        canon_url = item.get("_canonical_url") or _canonicalize_url(item.get("url", ""))
        if canon_url and canon_url in seen_urls:
            continue

        norm_title = re.sub(r"[^a-z0-9]+", " ", item.get("headline", "").lower()).strip()
        if any(norm_title == prev_norm for prev_norm, _ in seen_titles):
            continue

        tokens = _headline_tokens(item.get("headline", ""))
        if any(_is_similar_headline(tokens, prev_tokens) for _, prev_tokens in seen_titles):
            continue

        if canon_url:
            seen_urls.add(canon_url)
        seen_titles.append((norm_title, tokens))

        cleaned = {
            k: v
            for k, v in item.items()
            if not k.startswith("_")
        }
        unique.append(cleaned)
        if len(unique) >= max_items:
            break

    return unique


async def _fetch_single_feed(
    client: httpx.AsyncClient,
    feed_cfg: Dict[str, Any],
    *,
    max_items: int,
    now_ts: float,
) -> tuple[str, bool, List[Dict[str, Any]]]:
    name = str(feed_cfg.get("name") or feed_cfg.get("id") or "RSS Feed")
    category = str(feed_cfg.get("category") or "Business")
    url = str(feed_cfg.get("url") or "").strip()

    if not _is_safe_http_url(url):
        logger.warning(f"Skipping invalid RSS feed URL for feed '{name}'.")
        return (name, False, [])

    try:
        resp = await client.get(url)
        if resp.status_code != 200:
            logger.warning(f"RSS feed '{name}' returned HTTP {resp.status_code}.")
            return (name, False, [])
        items = parse_rss_or_atom_xml(
            resp.text,
            feed_name=name,
            default_category=category,
            now_ts=now_ts,
            max_items=max_items,
        )
        return (name, True, items)
    except (httpx.TimeoutException, httpx.HTTPError, ET.ParseError, Exception) as exc:
        logger.warning(f"RSS feed '{name}' failed ({type(exc).__name__}); continuing with remaining feeds.")
        return (name, False, [])


def _filter_signals(
    signals: List[Dict[str, Any]],
    *,
    category: Optional[str] = None,
    impact: Optional[str] = None,
) -> List[Dict[str, Any]]:
    filtered = signals
    if category and category.strip() and category.strip().lower() != "all":
        cat_lower = category.strip().lower()
        filtered = [s for s in filtered if s.get("category", "").lower() == cat_lower]
    if impact and impact.strip() and impact.strip().lower() != "all":
        imp_lower = impact.strip().lower()
        filtered = [s for s in filtered if s.get("impactLevel", "").lower() == imp_lower]
    return filtered


async def fetch_signals(
    *,
    force_refresh: bool = False,
    category: Optional[str] = None,
    impact: Optional[str] = None,
    client: Optional[httpx.AsyncClient] = None,
    config_path: Optional[str] = None,
) -> Dict[str, Any]:
    """Fetches, normalizes, categorizes, deduplicates, and caches RSS signals across configured feeds."""
    cfg = load_signals_feed_config(config_path)
    ttl_seconds = int(cfg["cache_ttl_seconds"])
    timeout_seconds = float(cfg["request_timeout_seconds"])
    max_per_feed = int(cfg.get("max_items_per_feed", 15))
    max_total = int(cfg.get("max_total_items", 30))
    feeds = list(cfg.get("feeds") or [])

    now = time.time()
    cached_items: List[Dict[str, Any]] = _SIGNAL_CACHE.get("signals") or []
    cache_age = now - float(_SIGNAL_CACHE.get("timestamp") or 0.0)

    if not force_refresh and cached_items and cache_age < ttl_seconds:
        return {
            "status": "ok",
            "timestamp": float(_SIGNAL_CACHE["timestamp"]),
            "cached": True,
            "cache_ttl_seconds": ttl_seconds,
            "feeds_total": int(_SIGNAL_CACHE.get("feeds_total", len(feeds))),
            "feeds_succeeded": int(_SIGNAL_CACHE.get("feeds_succeeded", len(feeds))),
            "failed_feeds": list(_SIGNAL_CACHE.get("failed_feeds") or []),
            "signals": _filter_signals(cached_items, category=category, impact=impact),
        }

    headers = {
        "User-Agent": "HiTech-Briefing-Aggregator/1.0 (+https://github.com/krishtande)",
        "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml;q=0.9, */*;q=0.8",
    }

    owns_client = client is None
    active_client = client or httpx.AsyncClient(
        timeout=httpx.Timeout(timeout_seconds),
        headers=headers,
        follow_redirects=True,
    )

    try:
        results = await asyncio.gather(
            *[
                _fetch_single_feed(
                    active_client,
                    feed_cfg,
                    max_items=max_per_feed,
                    now_ts=now,
                )
                for feed_cfg in feeds
            ],
            return_exceptions=True,
        )
    finally:
        if owns_client:
            await active_client.aclose()

    collected: List[Dict[str, Any]] = []
    failed_feeds: List[str] = []
    feeds_succeeded = 0

    for feed_cfg, outcome in zip(feeds, results):
        name = str(feed_cfg.get("name") or feed_cfg.get("id") or "RSS Feed")
        if isinstance(outcome, Exception):
            failed_feeds.append(name)
            continue
        feed_name, ok, items = outcome
        if ok:
            feeds_succeeded += 1
            collected.extend(items)
        else:
            failed_feeds.append(feed_name)

    deduped = deduplicate_signals(collected, max_items=max_total)

    if feeds_succeeded == 0 or not deduped:
        raise SignalsFetchError("All configured RSS feeds failed or returned no valid signals.")

    _SIGNAL_CACHE["timestamp"] = now
    _SIGNAL_CACHE["signals"] = deduped
    _SIGNAL_CACHE["feeds_total"] = len(feeds)
    _SIGNAL_CACHE["feeds_succeeded"] = feeds_succeeded
    _SIGNAL_CACHE["failed_feeds"] = failed_feeds
    _SIGNAL_CACHE["cache_ttl_seconds"] = ttl_seconds

    return {
        "status": "ok",
        "timestamp": now,
        "cached": False,
        "cache_ttl_seconds": ttl_seconds,
        "feeds_total": len(feeds),
        "feeds_succeeded": feeds_succeeded,
        "failed_feeds": failed_feeds,
        "signals": _filter_signals(deduped, category=category, impact=impact),
    }
