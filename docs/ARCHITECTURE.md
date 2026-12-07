# System Architecture — HiTech v1.1.0

HiTech is built on a privacy-first **Offline-Capable Cross-Platform Clean Architecture**. All server-side AI keys, live market scrapers, grounded search routing, and multi-provider image pipelines live inside the FastAPI proxy (`backend/`), while personal notes, zero-knowledge Vault secrets, and document indexing boundaries stay controlled on-device inside the Flutter application (`lib/`).

---

## High-Level System Overview

```mermaid
flowchart TD
    subgraph Client ["Flutter Client (Web / Windows / macOS / Linux / Android / iOS)"]
        UI["HiTech Presentation Layer\n(Dashboard, AI Chat, Forex Calendar, Documents, Vault, Image Studio, Workflows, AI Status)"]
        Health["BackendHealthController & OfflineStatusBanner\n(Cold-Start 'Server is waking up' Detection + Retry)"]
        Provider["CompositeAiProviderManager\n(ProxyAiProvider <-> On-Device LocalKnowledgeEngine Fallback)"]
        LocalStorage[("Encrypted Storage\nDrift SQLite + AES-256-GCM Vault + SecureStorage PIN")]
        DocGuard{"Document Privacy Guard\n'Allow cloud AI for documents' = OFF"}
    end

    subgraph Proxy ["FastAPI Backend Proxy (backend/ — Render / Docker / Local)"]
        Auth["Auth & Rate Limiter\n(HS256 Device JWT, SlowAPI AI/Image/Auth Limits, Log Redaction)"]
        Router["Query Router (query_router.py)\n(TITLE_MODEL JSON + Regex Fallback: DOC | MARKET | FRESH | STATIC)"]
        ChatLLM["Gemini Provider & Fallbacks\n(gemini-3.8-flash -> 3.6-flash -> 3.5-flash-lite -> 2.5-flash-lite)"]
        SearchLLM["Google Search Grounding\n(SEARCH_MODEL / CHAT_MODEL + Daily Quota Counter -> SSE 'sources')"]
        MarketSvc["Market & Calendar Services\n(16 Yahoo/Binance Quotes, Mood Engine, Hinglish Brief, FairEconomy + FRED)"]
        ImageRouter["Image Studio Pipeline (providers/image/router.py)\n(Magic Prompt -> gemini -> cloudflare -> pollinations -> aihorde)"]
        Whisper["faster-whisper Local STT\n(/v1/transcribe)"]
    end

    UI --> Health
    UI --> Provider
    UI --> LocalStorage
    Provider --> DocGuard
    DocGuard -- "OFF (default) or Vault data" --> LocalStorage
    DocGuard -- "Cloud Chat / Allowed Docs" --> Auth
    Auth --> Router
    Router -- "STATIC / DOC" --> ChatLLM
    Router -- "FRESH" --> SearchLLM
    Router -- "MARKET" --> MarketSvc
    MarketSvc --> ChatLLM
    UI --> ImageRouter
    UI --> Whisper
```

---

## 1. Query Classification, Search Grounding & Privacy Boundaries

### Smart Query Routing (`backend/services/query_router.py`)
Every chat request sent to `POST /v1/chat/stream` is classified before generation using a fast JSON-structured call on `TITLE_MODEL` (`gemini-3.5-flash-lite`), backed by deterministic regex matching if the LLM classifier is unavailable:

| Route | Trigger Examples | Backend Execution Path | Web Search Used? |
| :--- | :--- | :--- | :--- |
| **`DOC`** | Attached document context markers | Strictly grounded document prompt path | **Never** |
| **`MARKET`** | Forex, gold, Nifty, VIX, crypto, yields, central banks | Injects live `/v1/market/snapshot` & calendar context into chat | Optional/Live Snapshot |
| **`FRESH`** | News, today, latest updates, live scores, recent laws, `'abhi kya chal raha hai'` | Invokes Gemini with `google_search` tool via `SEARCH_MODEL` (or `CHAT_MODEL` if `GROUNDING_PAID=true`) and streams clickable source links as SSE `event: sources` | **Yes** (subject to `GROUNDING_DAILY_LIMIT`) |
| **`STATIC`** | Coding, explanations, math, writing, Hinglish/Hindi general Q&A | Standard model fallback chain without grounding overhead | **No** |

- **Daily Grounding Counter**: When `GROUNDING_DAILY_LIMIT` (default `500`) is reached, live web search is disabled and the answer includes an explicit notice: `"live search limit reached, this answer may be outdated"`.
- **Follow-Ups & Model Metadata**: After each answer finishes streaming, the backend emits `event: meta` (`model`, `route`, `grounded`, `offline`) and `POST /v1/followups` uses `TITLE_MODEL` to generate three follow-up suggestion chips in the user's language.

### Document & Vault Isolation
- **Vault (`lib/features/vault/`)**: Encrypted locally with AES-256-GCM and a salted SHA-256 PIN / biometric lock (`local_auth`). Vault entries and PIN verification never hit any cloud API (`ProxyAiProvider` and cloud routing never read Vault data).
- **Documents (`lib/features/documents/`)**: Shows indexing progress and attaches cited source page numbers (`[Page X]`). The `"Allow cloud AI for documents"` Settings toggle defaults to **OFF**; when disabled, grounded document queries stay on-device via `LocalKnowledgeEngine`.

---

## 2. Live Markets & Economic Calendar Architecture

- **Economic Calendar (`backend/services/economic_calendar.py`)**:
  - Fetches live weekly releases from `https://nfs.faireconomy.media/ff_calendar_thisweek.json` (`8s` timeout, `1` retry, `15m` fresh cache, `6h` stale fallback with `stale=true` and `fetchedAt`).
  - Zero hardcoded `_CURATED_MAJOR_EVENTS` or invented forecasts — when offline with no valid cache, returns an explicit `CALENDAR_UNAVAILABLE` status so the Flutter UI displays `"Calendar unavailable"` instead of fake rows.
  - Converts all timestamps into UTC & `Asia/Kolkata` (`istDatetime`), computes `status` (`upcoming` | `live` | `released`) and `minutesToEvent`, and attaches optional `FRED_API_KEY` latest US actuals (CPI, Core CPI, NFP, Unemployment, GDP, Fed Funds).
  - UI (`lib/features/briefing/presentation/forex_calendar_screen.dart` + modular `widgets/`) renders Next Big Event countdown, 6-card Market Snapshot strip, deterministic Mood badge + Hinglish AI Brief, IST/UTC/Local toggle, impact/currency/day filters, `"What this means"` expansion, optional 15m High-Impact alert, and `"Ask HiTech"` chat handoff.
- **Market Snapshot & Hinglish Brief (`backend/services/market.py`)**:
  - Aggregates 16 instruments across **Yahoo Finance** (`USD/INR`, `DXY`, `EUR/USD`, `GBP/USD`, `USD/JPY`, `Gold`, `Silver`, `Brent`, `Nifty 50`, `Sensex`, `S&P 500`, `NASDAQ 100`, `VIX`, `US 10Y`) and **Binance** (`BTC`, `ETH`), surfacing `CLOSED` badges via `marketState` when exchanges are shut.
  - Computes deterministic sentiment (`risk-on`, `risk-off`, or `mixed`) with reasons from VIX, DXY, equities, and yields.
  - `GET /v1/market/brief` prompts Gemini using ONLY the live snapshot + next 3 high-impact events (10-min cache) and appends the fixed footer `"AI summary from live data, not financial advice"`.

---

## 3. Image Studio Pipeline

1. **Intent & Magic Prompt (`intent_router.py`, `magic_prompt.py`)**: Detects image requests inside AI Chat (e.g., `"image banao"`, `"photo generate"`) and uses a single `TITLE_MODEL` call to translate Hindi/Hinglish prompts into detailed English prompts plus a default negative prompt (`blurry, extra fingers, deformed, watermark, text artifacts`).
2. **Startup Discovery & Capability Check**: Inspects Gemini's `models.list` at boot to verify availability of `GEMINI_IMAGE_MODEL` (default `gemini-3.1-flash-lite-image`; higher-quality option `gemini-3.1-flash-image`) and skips Gemini automatically without delay if the key lacks image quota.
3. **Ordered Fallback Chain (`IMAGE_PROVIDER_FALLBACK_ORDER=gemini,cloudflare,pollinations,aihorde`)**:
   - `gemini`: Native `generateContent` image generation & editing (`1:1`, `16:9`, `9:16`, `4:5`).
   - `cloudflare`: Workers AI `@cf/black-forest-labs/flux-1-schnell` (`1024x1024`, `6` steps max `8`) with daily `CLOUDFLARE_NEURON_DAILY_LIMIT=10000` protection.
   - `pollinations`: Zero-key fallback.
   - `aihorde`: Zero-key final fallback (**always last, never default**).
4. **Resilience & Quotas**: Each provider enforces a `40s` timeout and `1` retry before moving to the next provider. Content safety blocks raise `CONTENT_BLOCKED` cleanly (never faking success with placeholders). Completed renders are cached by `hash(prompt + style + aspect + seed)` and governed by per-device `IMAGE_DAILY_QUOTA` (default `50`).

---

## 4. Cold-Start Resilience & Security

- **Render Cold-Start Detection (`BackendHealthController`, `OfflineStatusBanner`, `ProxyAiProvider`)**:
  - When `/health` exceeds the `2s` slow-wake threshold or encounters HTTP `502`/`503`/`504` / non-local timeouts while booting, HiTech displays `"Server is waking up — cold starts can take 30–60s. Please wait or tap Retry."` across the persistent top status banner, Dashboard card, AI Status diagnostics, and chat error states.
- **Secret Hygiene**: Zero LLM/cloud keys are bundled into Flutter builds or sent in `--dart-define`. Device sessions use HS256 JWTs (`/v1/auth/register`), CORS rejects `*` wildcards via explicit `ALLOWED_ORIGINS`, and structured log filters strip bearer tokens, API keys, and sensitive query parameters.
