# Changelog

All notable changes to **HiTech** are documented in this file.

## [1.1.0] - 2026-12-07

### Added
- **Smart Query Router & Live Grounded Search (`backend/services/query_router.py`)**:
  - Classifies messages into `STATIC`, `FRESH`, `MARKET`, or `DOC` using `TITLE_MODEL` JSON output with a deterministic regex fallback.
  - Routes `FRESH` queries (news, current events, `'abhi kya chal raha hai'`, recent laws/scores) to `SEARCH_MODEL` (`gemini-2.5-flash-lite`, or `CHAT_MODEL` when `GROUNDING_PAID=true`) with Gemini `google_search` grounding and clickable `Sources` chips via SSE `event: sources`.
  - Tracks daily grounded-search quota (`GROUNDING_DAILY_LIMIT`) and appends an explicit outdated warning notice when the daily limit is reached.
- **Document & Vault Privacy Guarantees**:
  - Added `"Allow cloud AI for documents"` toggle in Settings (**OFF by default**), ensuring attached documents stay local unless explicitly opted in and never trigger web search (`DOC` path).
  - Document Library now displays step-by-step indexing progress and source page numbers in grounded answers.
  - Verified zero-knowledge local AES-256-GCM Vault remains strictly isolated from all cloud endpoints.
- **Real Forex & Macro Intelligence (`backend/services/economic_calendar.py`, `backend/services/market.py`, modular calendar widgets)**:
  - Removed all hardcoded `_CURATED_MAJOR_EVENTS`; fetches real calendar data from `https://nfs.faireconomy.media/ff_calendar_thisweek.json` with 8s timeout, 1 retry, 15-min fresh cache, 6h stale cache (`stale=true`), and honest unavailable state when offline.
  - Added optional `FRED_API_KEY` enrichment attaching latest published US macro actuals (CPI, Core CPI, NFP, Unemployment, GDP, Fed Funds).
  - Extended live market coverage to 16 symbols across Yahoo Finance (`USD/INR`, `DXY`, `EUR/USD`, `GBP/USD`, `USD/JPY`, `Gold`, `Silver`, `Brent`, `Nifty 50`, `Sensex`, `S&P 500`, `NASDAQ 100`, `VIX`, `US 10Y`) and Binance (`BTC`, `ETH`) with `marketState` (`CLOSED` badges when shut).
  - Added `GET /v1/market/snapshot` with deterministic market mood (`risk-on`, `risk-off`, `mixed`) + reasons, and `GET /v1/market/brief` returning a 5-line Hinglish AI brief (10-min cache) with safety footer.
  - Rebuilt Forex Calendar UI into modular widgets with Next Big Event countdown, Market Snapshot strip, Mood + AI Brief card, Impact/Currency/Day filters, IST/UTC/Local toggle, expandable `"What this means"` details, optional 15m high-impact alerts, and `"Ask HiTech"` deep-link button.
- **Multi-Provider Image Studio (`backend/providers/image/*`, `magic_prompt.py`, `intent_router.py`)**:
  - Updated fallback order to `gemini,cloudflare,pollinations,aihorde` (with AI Horde always last and never default).
  - Replaced Imagen 3 with native Gemini `generateContent` image generation & editing (`GEMINI_IMAGE_MODEL=gemini-3.1-flash-lite-image`, startup `models.list` capability check).
  - Added Cloudflare Workers AI `@cf/black-forest-labs/flux-1-schnell` (1024x1024, 6 steps) with daily 10,000-neuron budget tracking.
  - Added `TITLE_MODEL` Magic Prompt enhancement (Hindi/Hinglish -> expanded English prompt + negative prompt), style presets, aspect ratios (`1:1`, `16:9`, `9:16`, `4:5`), optional seed, hash caching, per-device daily quota, SSE real progress stages, inline chat image generation, Variations/Edit/Download/Copy actions, local searchable gallery, and model provenance badges.
- **Chat UX, Workflows Templates, AI Status & Cold-Start Polish**:
  - Added **Stop generating**, **Regenerate**, message/code **Copy** with language labels, rich Markdown tables, collapsible long messages, 3 `TITLE_MODEL` follow-up chips, model/grounding/offline badges, explicit error states, and real Hinglish starter cards.
  - Added 3 ready Workflows templates (`Morning brief`, `Forex pre-market check`, `Interview prep`), dedicated **AI Status** screen (key status, active model, test connection, fallback chains, free-key links), and 4-slide Onboarding with optional Gemini key setup.
  - Added explicit `"Server is waking up — cold starts can take 30–60s. Please wait or tap Retry."` cold-start messaging across health checks, status banner, and AI proxy error states.
  - Added `backend/tests/eval/chat_eval.py` (30 English/Hindi/Hinglish evaluation questions).
  - Added root `.env.example` and Render deployment environment checklist (`GEMINI_API_KEY`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN`, `FRED_API_KEY`, `ENVIRONMENT=production`, `ALLOWED_ORIGINS`).

### Changed
- Standardized branding on **HiTech**, replaced `'Sovereign'` / `'Executive'` / `'Command Your Intelligence'` copy, added time-of-day personalized greetings by name, and replaced static dashboard metrics (`99.8%`, `Secured`) with live backend/signals/vault/task status and `"Demo"` fallback labels.
- Bumped application version to `1.1.0+2`.

## [1.0.0] - 2026-11-30

### Added
- **Initial Release**: Cross-platform Flutter AI Assistant supporting Android, iOS, macOS, Windows, Linux, and Web.
- **AI Engine & Secure Proxy Backend**: FastAPI proxy service (`backend/`) handling SSE streaming (`ProxyAiProvider`), device JWT registration (`/v1/auth/register`), local Whisper audio transcription (`/v1/transcribe`), and server-side API keys (Gemini, Claude, local Ollama).
- **Zero-Knowledge Encrypted Vault**: AES-256-GCM on-device encryption, SHA-256 salted PIN lock with 5-attempt cooldown, and biometric authentication gate (`local_auth`).
- **Briefing Dashboard & Tools**: Daily Dashboard with voice digest, Weekly Report charts & PDF export, Forex & Macro Calendar, Smart Document Q&A (PDF/DOCX/MD/TXT), Knowledge Memory Manager, Autonomous Workflows, and Desktop System Tray / Hotkey integration.
- **16 Aesthetic Themes**: Curated color collections with Light/Dark/System adaptive contrast and Reduce Motion accessibility support.
