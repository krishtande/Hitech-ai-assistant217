# HiTech — Personal AI Assistant & Macro Workspace

**HiTech** (`v1.1.0`) is a cross-platform AI assistant built with **Flutter** and a **FastAPI** proxy backend. It combines real-time grounded web search, Hinglish/Hindi/English chat, live Forex & Macro market intelligence, a multi-provider Image Studio, private document Q&A, an on-device AES-256-GCM Vault, ready workflow templates, and explicit Render cold-start resilience.

---

## Key Features (v1.1.0)

- **Smart Query Routing & Live Google Search Grounding**
  - Classifies every prompt into **`STATIC`**, **`FRESH`**, **`MARKET`**, or **`DOC`** using `TITLE_MODEL` JSON output with deterministic regex fallback (`backend/services/query_router.py`).
  - **`FRESH`** queries (news, live events, `'abhi kya chal raha hai'`, recent laws/scores) route through Gemini `google_search` grounding (`SEARCH_MODEL` by default, or `CHAT_MODEL` when `GROUNDING_PAID=true`) and render clickable **Sources** chips directly under assistant replies.
  - Daily grounded-request counter (`GROUNDING_DAILY_LIMIT`) warns clearly when the search cap is reached instead of hallucinating current facts.
- **Polished Multilingual Chat**
  - **Stop generating**, **Regenerate**, message & syntax-labeled **Copy** buttons, full **Markdown tables**, collapsible long replies, **3 context-aware follow-up chips** in the user's language, model/live-search/offline provenance badges, explicit error states, inline chat image generation, and real Hinglish starter cards.
  - Includes a 30-question multilingual benchmark harness (`backend/tests/eval/chat_eval.py`).
- **Live Forex Calendar & Market Snapshot**
  - Real FairEconomy weekly feed (`ff_calendar_thisweek.json`) with 8s timeout, 1 retry, 15-min fresh cache, 6h stale fallback badge (`"updated X min ago"`), and honest `"Calendar unavailable"` error states — **zero fake or hardcoded events**.
  - Optional **FRED** API integration (`FRED_API_KEY`) attaching latest published US macro actuals (CPI, Core CPI, NFP, Unemployment, GDP, Fed Funds).
  - **16-symbol Market Snapshot** via Yahoo Finance (`USD/INR`, `DXY`, `EUR/USD`, `GBP/USD`, `USD/JPY`, `Gold`, `Silver`, `Brent`, `Nifty 50`, `Sensex`, `S&P 500`, `NASDAQ 100`, `VIX`, `US 10Y`) and Binance (`BTC`, `ETH`), showing `CLOSED` tags when exchanges are shut.
  - Deterministic **Risk-On / Risk-Off / Mixed** mood engine with explanations, a cached **5-line Hinglish AI Brief** (`GET /v1/market/brief`), Next Big Event live countdown, IST/UTC/Local timezone toggle, expandable `"What this means"` insights, optional 15m high-impact alerts, and one-tap **Ask HiTech** chat handoff.
- **Multi-Provider Image Studio**
  - Ordered fallback pipeline: **`gemini` -> `cloudflare` -> `pollinations` -> `aihorde`** (AI Horde sits last and is never default).
  - Native Gemini `generateContent` image generation & editing (`GEMINI_IMAGE_MODEL=gemini-3.1-flash-lite-image`) with startup `models.list` capability check, plus **Cloudflare Workers AI** `@cf/black-forest-labs/flux-1-schnell` (1024x1024, 6 steps, 10,000 daily neuron tracking).
  - Editable **Magic Prompt** Hindi/Hinglish -> English expansion with default negative prompt, 6 style presets, 4 aspect ratios (`1:1`, `16:9`, `9:16`, `4:5`), optional seed, live stage progress (`Enhancing prompt`, `Generating`, `Finalising`), local searchable gallery, and Download / Copy / Regenerate / Variation / Edit controls.
- **Strict Privacy, Documents, Vault & Diagnostics**
  - **Documents Library**: Shows step-by-step indexing progress and source page numbers (`[Page X]`). `"Allow cloud AI for documents"` in Settings is **OFF by default** so documents stay local unless explicitly enabled and never trigger web search.
  - **Encrypted Vault**: Zero-knowledge local AES-256-GCM storage with PIN/biometrics — strictly isolated from all cloud providers.
  - **AI Status Screen (`/settings/ai-status`)**: Displays Gemini key status, live connection test, active model, chat/image fallback chains, and free API signup links, alongside a 4-slide **Onboarding** walkthrough.
  - **Workflows**: Ships with 3 ready templates (**Morning brief**, **Forex pre-market check**, **Interview prep**) plus custom scheduled routines.
  - **Render Cold-Start Resilience**: Surfaces `"Server is waking up — cold starts can take 30–60s. Please wait or tap Retry."` whenever cloud wakeups take time or return HTTP 502/503/504.

---

## Visual Tour

### HiTech Dashboard & Weekly Report
<p align="center">
  <img src="docs/screenshots/briefing.png" alt="HiTech Dashboard" width="48%" />
  &nbsp;
  <img src="docs/screenshots/weekly_report.png" alt="Weekly Productivity & Signal Report" width="48%" />
</p>

### AI Chat & Forex Macro Calendar
<p align="center">
  <img src="docs/screenshots/chat.png" alt="HiTech AI Chat with Hinglish Starters" width="48%" />
  &nbsp;
  <img src="docs/screenshots/forex_calendar.png" alt="Forex Calendar & Live Market Snapshot" width="48%" />
</p>

### Documents Library & Zero-Knowledge Vault
<p align="center">
  <img src="docs/screenshots/documents.png" alt="Documents Library" width="48%" />
  &nbsp;
  <img src="docs/screenshots/vault.png" alt="AES-256-GCM Encrypted Vault" width="48%" />
</p>

### Image Studio & Ready Workflows
<p align="center">
  <img src="docs/screenshots/image_studio.png" alt="HiTech Image Studio" width="48%" />
  &nbsp;
  <img src="docs/screenshots/workflows.png" alt="Ready Workflows Templates" width="48%" />
</p>

### AI Status, Settings & Onboarding
<p align="center">
  <img src="docs/screenshots/ai_status.png" alt="AI Status Diagnostics & Fallback Chain" width="48%" />
  &nbsp;
  <img src="docs/screenshots/settings.png" alt="HiTech Settings & 16 Themes" width="48%" />
</p>
<p align="center">
  <img src="docs/screenshots/onboarding.png" alt="4-Slide HiTech Onboarding" width="48%" />
</p>

---

## Provider Setup & API Keys Table

HiTech stores **all provider credentials on the FastAPI backend (`backend/.env` or Render Environment)** — API keys are never compiled into Flutter client builds.

| Variable | Provider / Service | Role in HiTech | Required? | Free Tier & Key Link |
| :--- | :--- | :--- | :--- | :--- |
| `GEMINI_API_KEY` | **Google Gemini** | Primary chat (`gemini-3.8-flash`), query router & follow-ups (`gemini-3.5-flash-lite`), Search grounding (`gemini-2.5-flash-lite`), native images (`gemini-3.1-flash-lite-image`), Hinglish market brief | **Recommended** *(Offline fallback works without it)* | Free tier available at [Google AI Studio](https://aistudio.google.com/apikey) |
| `CLOUDFLARE_ACCOUNT_ID` | **Cloudflare Workers AI** | Secondary Image Studio fallback (`@cf/black-forest-labs/flux-1-schnell`) | Optional | Free account ID from [Cloudflare Dashboard](https://dash.cloudflare.com/) |
| `CLOUDFLARE_API_TOKEN` | **Cloudflare Workers AI** | Authenticates Workers AI image generation (`10,000` neurons/day free budget) | Optional | Create a *Workers AI* token in [Cloudflare API Tokens](https://dash.cloudflare.com/profile/api-tokens) |
| `FRED_API_KEY` | **St. Louis Fed (FRED)** | Enriches Economic Calendar with latest published US actuals (CPI, Core CPI, NFP, Unemployment, GDP, Fed Funds) | Optional | Free instant key via [FRED API Docs](https://fred.stlouisfed.org/docs/api/api_key.html) |
| `COINGECKO_DEMO_KEY` | **CoinGecko** | Fallback crypto pricing when Binance primary & data hosts are blocked (`10,000` calls/month cap + attribution) | Optional | Free Demo plan at [CoinGecko API](https://www.coingecko.com/en/api) |
| `TWELVEDATA_KEY` | **Twelve Data** | Secondary fallback for forex, commodities, indices & equities when Yahoo chart fails (`8` calls/min) | Optional | Free tier at [Twelve Data](https://twelvedata.com/) |
| `FINNHUB_KEY` | **Finnhub** | Secondary fallback for US stocks (`60` calls/min) | Optional | Free tier at [Finnhub](https://finnhub.io/) |
| `ANTHROPIC_API_KEY` | **Anthropic Claude** | Alternative chat LLM (`claude-sonnet-5-5`) when `LLM_PROVIDER=claude` | Optional | Pay-as-you-go at [Anthropic Console](https://console.anthropic.com/) |
| `HUGGINGFACE_API_KEY` | **HuggingFace Inference** | Extra image fallback when added to `IMAGE_PROVIDER_FALLBACK_ORDER` | Optional | Free token at [HuggingFace Tokens](https://huggingface.co/settings/tokens) |
| *No Key Needed* | **Pollinations / AI Horde / Yahoo / Binance / FairEconomy** | Fallback image generation (AI Horde last), 16 live market quotes, weekly economic calendar, local Whisper STT, local Ollama | Built-in | Works automatically with zero keys |

### Provider Setup Notes
1. **Google Gemini (Primary AI & Search)**: Create an API key in Google AI Studio and set `GEMINI_API_KEY`. At startup, HiTech calls `models.list` to verify available chat & image models and automatically filters out unavailable models so requests never stall on unsupported endpoints. Set `GROUNDING_PAID=true` only if you want `FRESH` web-grounded queries to run on `CHAT_MODEL` instead of `SEARCH_MODEL` (`gemini-2.5-flash-lite`).
2. **Cloudflare Workers AI (Fast Flux Image Fallback)**: Copy your Cloudflare Account ID and generate an API token with **Workers AI: Read/Edit** permissions. HiTech runs `@cf/black-forest-labs/flux-1-schnell` at `1024x1024` (`6` steps, max `8`) and stops automatically before exceeding `CLOUDFLARE_NEURON_DAILY_LIMIT=10000`.
3. **FRED Macro Actuals (Economic Calendar)**: Without `FRED_API_KEY`, FairEconomy schedule/forecast/previous events still work normally and FRED enrichment is skipped silently.
4. **Local Ollama (100% Offline LLM)**: Run Ollama locally and set `LLM_PROVIDER=ollama` in `.env` — see [docs/OLLAMA_SETUP.md](docs/OLLAMA_SETUP.md).

---

## Render Deployment & Environment Checklist

When deploying `backend/` to **Render** (free tier or paid):
- **Build Command**: `pip install -r backend/requirements.txt`
- **Start Command**: `uvicorn backend.main:app --host 0.0.0.0 --port $PORT`
- **Health Check Path**: `/health`

### Render Env Checklist
Verify all **6 core variables** below in **Render Dashboard -> Environment** before going live:

- [ ] `GEMINI_API_KEY` — Your Google AI Studio key for live chat, router, Google Search grounding, and Gemini images
- [ ] `CLOUDFLARE_ACCOUNT_ID` — Cloudflare account ID for Flux-1-schnell image fallback
- [ ] `CLOUDFLARE_API_TOKEN` — Cloudflare Workers AI token
- [ ] `FRED_API_KEY` — *(Optional)* Free St. Louis Fed key for US macro actuals (`CPI`, `NFP`, `GDP`, `Fed Funds`)
- [ ] `ENVIRONMENT=production` — Enables strict production CORS checks and key diagnostics on `/health`
- [ ] `ALLOWED_ORIGINS` — Comma-separated frontend URLs (e.g., `https://your-username.github.io`), wildcard `*` is rejected
- [ ] *(Recommended)* `JWT_SECRET` — 32+ random characters so registered device JWTs remain valid across cold restarts

> **Cold-Start UX on Render Free Tier:** Sleeping Render instances take **30–60 seconds** to wake up. HiTech automatically detects slow `/health` responses and HTTP `502`/`503`/`504` wake responses, showing `"Server is waking up — cold starts can take 30–60s. Please wait or tap Retry."` until the backend comes online.

---

## Quick Start (Local Development)

### 1. Backend Setup (FastAPI)

```powershell
# From repository root
python -m venv backend/venv
.\backend\venv\Scripts\Activate.ps1
pip install -r backend/requirements.txt

# Configure local environment (see .env.example or backend/.env.example)
Copy-Item .env.example backend\.env

# Start API proxy (also serves build/web at / if built)
.\backend\venv\Scripts\python.exe -m uvicorn backend.main:app --host 0.0.0.0 --port 8000
```

### 2. Frontend Setup (Flutter)

```powershell
flutter pub get

# Run locally in Chrome pointing at http://localhost:8000
flutter run -d chrome --dart-define=BACKEND_URL=http://localhost:8000

# Build release Web bundle for production / GitHub Pages
flutter build web --release --dart-define=BACKEND_URL=https://your-service.onrender.com
```

---

## Verification & Quality Gates

Run the full verification suite before tagging or releasing:

```powershell
# Static analysis
flutter analyze

# All Flutter unit & widget tests
flutter test

# All Python backend tests
.\backend\venv\Scripts\python.exe -m pytest backend/tests/ -v

# Release Web build check
flutter build web --release
```

*(Optional real-API quality evaluation across 30 English/Hindi/Hinglish prompts: `.\backend\venv\Scripts\python.exe -m backend.tests.eval.chat_eval`)*

---

## Documentation Index

- **[System Architecture](docs/ARCHITECTURE.md)** — Query routing, privacy boundaries, market/calendar & image pipelines
- **[Changelog](CHANGELOG.md)** — Release history (`v1.1.0`, `v1.0.0`)
- **[Backend Setup & Render Guide](backend/README.md)** — Proxy setup, endpoints & rate limits
- **[Environment Template](.env.example)** / **[Backend Env Template](backend/.env.example)** — Complete variable reference
- **[Privacy Policy](docs/PRIVACY_POLICY.md)** — Local Vault guarantees & `"Allow cloud AI for documents"` boundary
- **[Local Ollama Setup](docs/OLLAMA_SETUP.md)** — Offline LLM runtime guide
- **[CI & Secrets Guide](docs/CI_SECRETS.md)** — GitHub Actions & Pages configuration
