import json
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient
import httpx
import pytest

import backend.config as config_mod
import backend.main as main_mod
from backend.services.limiter import reset_rate_limiters
from backend.services.signals import (
    SignalsFetchError,
    fetch_signals,
    load_signals_feed_config,
    parse_rss_or_atom_xml,
    reset_signals_cache,
)

RSS_BUSINESS_XML = """<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title>Mock Business Wire</title>
    <item>
      <title>Fed Signals Rate Cut Amid Cooling Inflation &lt;b&gt;Report&lt;/b&gt;</title>
      <link>https://business.example.com/fed-rate-cut?utm_source=rss</link>
      <description>&lt;p&gt;Central bank policy makers weigh benchmark interest rate adjustments.&lt;/p&gt;</description>
      <pubDate>Mon, 30 Nov 2026 10:00:00 GMT</pubDate>
    </item>
    <item>
      <title>Retail Chains Prepare Seasonal Promotions</title>
      <link>https://business.example.com/retail-seasonal</link>
      <description>Stores expand holiday delivery windows ahead of winter shopping.</description>
      <pubDate>Mon, 30 Nov 2026 08:00:00 GMT</pubDate>
    </item>
    <item>
      <title>Unsafe Link Entry</title>
      <link>javascript:alert(1)</link>
      <description>Should be dropped due to unsafe scheme.</description>
    </item>
  </channel>
</rss>
"""

RSS_FINANCE_DUPE_XML = """<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title>Mock Finance Desk</title>
    <item>
      <title>Fed Signals Rate Cut Amid Cooling Inflation Report</title>
      <link>https://www.business.example.com/fed-rate-cut?fbclid=abc123</link>
      <description>Duplicate headline and canonical URL across feeds.</description>
      <pubDate>Mon, 30 Nov 2026 10:05:00 GMT</pubDate>
    </item>
    <item>
      <title>Quarterly Earnings Lift Cloud Software Stocks</title>
      <link>https://finance.example.com/quarterly-earnings-cloud</link>
      <description>Enterprise SaaS revenue beat consensus forecasts in Q3.</description>
      <pubDate>Mon, 30 Nov 2026 09:30:00 GMT</pubDate>
    </item>
  </channel>
</rss>
"""

ATOM_TECH_XML = """<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Mock Tech Lab</title>
  <entry>
    <title>New 2nm Semiconductor Chip Breakthrough Boosts AI Throughput</title>
    <link rel="alternate" href="https://tech.example.com/2nm-chip-breakthrough" />
    <summary>Foundries demonstrate major inference efficiency gains on wafer-scale silicon.</summary>
    <updated>2026-11-30T11:00:00Z</updated>
  </entry>
</feed>
"""


@pytest.fixture(autouse=True)
def _clean_signals_state():
    reset_signals_cache()
    reset_rate_limiters()
    config_mod.reload_settings()
    yield
    reset_signals_cache()
    reset_rate_limiters()
    config_mod.reload_settings()


def test_signals_feed_config_has_categories_and_valid_ttl():
    cfg = load_signals_feed_config()
    assert 600 <= cfg["cache_ttl_seconds"] <= 900
    feeds = cfg["feeds"]
    categories = {f["category"] for f in feeds}
    assert {"Business", "Finance", "Technology"}.issubset(categories)
    assert all(str(f["url"]).startswith("https://") for f in feeds)


def test_parse_rss_and_atom_classifies_impact_and_filters_unsafe_links():
    items = parse_rss_or_atom_xml(
        RSS_BUSINESS_XML,
        feed_name="Mock Business Wire",
        default_category="Business",
    )
    assert len(items) == 2  # javascript: entry skipped
    fed_item = items[0]
    assert fed_item["category"] == "Business"
    assert fed_item["impactLevel"] == "High"
    assert fed_item["source"] == "Mock Business Wire"
    assert fed_item["url"] == "https://business.example.com/fed-rate-cut?utm_source=rss"
    assert "<b>" not in fed_item["headline"]
    assert "<p>" not in fed_item["summary"]

    retail_item = items[1]
    assert retail_item["impactLevel"] == "Low"

    atom_items = parse_rss_or_atom_xml(
        ATOM_TECH_XML,
        feed_name="Mock Tech Lab",
        default_category="Technology",
    )
    assert len(atom_items) == 1
    assert atom_items[0]["category"] == "Technology"
    assert atom_items[0]["impactLevel"] == "High"


@pytest.mark.asyncio
async def test_fetch_signals_deduplicates_caches_and_survives_partial_feed_failures(tmp_path: Path):
    cfg_path = tmp_path / "feeds.json"
    cfg_path.write_text(
        json.dumps(
            {
                "cache_ttl_seconds": 720,
                "feeds": [
                    {"id": "b1", "name": "Business Wire", "category": "Business", "url": "https://feed.test/business"},
                    {"id": "f1", "name": "Finance Desk", "category": "Finance", "url": "https://feed.test/finance"},
                    {"id": "t1", "name": "Tech Lab", "category": "Technology", "url": "https://feed.test/tech"},
                    {"id": "bad", "name": "Slow Timeout Feed", "category": "Business", "url": "https://feed.test/timeout"},
                    {"id": "err", "name": "Broken 500 Feed", "category": "Finance", "url": "https://feed.test/error500"},
                ],
            }
        ),
        encoding="utf-8",
    )

    call_counts = {"calls": 0}

    def handler(request: httpx.Request) -> httpx.Response:
        call_counts["calls"] += 1
        u = str(request.url)
        if u.endswith("/business"):
            return httpx.Response(200, text=RSS_BUSINESS_XML)
        if u.endswith("/finance"):
            return httpx.Response(200, text=RSS_FINANCE_DUPE_XML)
        if u.endswith("/tech"):
            return httpx.Response(200, text=ATOM_TECH_XML)
        if u.endswith("/timeout"):
            raise httpx.ReadTimeout("Simulated feed timeout", request=request)
        return httpx.Response(500, text="upstream down")

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as mock_client:
        res1 = await fetch_signals(client=mock_client, config_path=str(cfg_path))
        assert res1["cached"] is False
        assert res1["feeds_total"] == 5
        assert res1["feeds_succeeded"] == 3
        assert set(res1["failed_feeds"]) == {"Slow Timeout Feed", "Broken 500 Feed"}
        # 5 raw items - 1 unsafe link - 1 cross-feed duplicate = 4 unique signals
        headlines = [s["headline"] for s in res1["signals"]]
        assert len(headlines) == 4
        assert headlines.count("Fed Signals Rate Cut Amid Cooling Inflation Report") == 1
        assert call_counts["calls"] == 5

        # Second call hits 12-min cache without touching network
        res2 = await fetch_signals(client=mock_client, config_path=str(cfg_path))
        assert res2["cached"] is True
        assert call_counts["calls"] == 5

        # Filter query works over cached set
        fin_only = await fetch_signals(
            client=mock_client,
            config_path=str(cfg_path),
            category="Finance",
            impact="Medium",
        )
        assert len(fin_only["signals"]) == 1
        assert fin_only["signals"][0]["headline"] == "Quarterly Earnings Lift Cloud Software Stocks"

        # force_refresh bypasses cache
        res3 = await fetch_signals(
            force_refresh=True,
            client=mock_client,
            config_path=str(cfg_path),
        )
        assert res3["cached"] is False
        assert call_counts["calls"] == 10


def test_get_signals_endpoint_success_and_503_on_total_failure():
    client = TestClient(main_mod.app)
    sample_payload = {
        "status": "ok",
        "timestamp": 1732900000.0,
        "cached": False,
        "cache_ttl_seconds": 720,
        "feeds_total": 3,
        "feeds_succeeded": 2,
        "failed_feeds": ["Ars Technica"],
        "signals": [
            {
                "id": "sig-abc123",
                "category": "Technology",
                "headline": "2nm AI Chip Enters Volume Production",
                "summary": "New lithography cuts inference power draw.",
                "source": "BBC Technology",
                "url": "https://www.bbc.co.uk/news/tech-123",
                "impact": "High Impact",
                "impactLevel": "High",
                "impactScore": 9.1,
                "confidencePercent": 94,
                "trendPoints": [0.4, 0.6, 0.8],
                "timeAgo": "12m ago",
                "readDuration": "2 min read",
                "publishedAt": "2026-11-30T10:00:00+00:00",
            }
        ],
    }

    with patch("backend.main.fetch_signals", return_value=sample_payload):
        resp = client.get("/signals")
        assert resp.status_code == 200
        body = resp.json()
        assert body["status"] == "ok"
        assert body["feeds_succeeded"] == 2
        assert body["signals"][0]["url"] == "https://www.bbc.co.uk/news/tech-123"
        assert body["signals"][0]["category"] == "Technology"

    with patch("backend.main.fetch_signals", side_effect=SignalsFetchError("All feeds failed")):
        err_resp = client.get("/signals")
        assert err_resp.status_code == 503
        assert "All feeds failed" in err_resp.json()["detail"]
