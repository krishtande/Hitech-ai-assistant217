# HiTech Sovereign Backend Proxy Service

A privacy-preserving, production-ready FastAPI proxy designed to broker real-time generative intelligence and Image Studio pipelines for **HiTech**.

---

## 1. Security & Production Guarantees

1. **Environment-Only Secrets & Safe Missing-Key Fallbacks**: API keys (`GEMINI_API_KEY`, `ANTHROPIC_API_KEY`, `CLOUDFLARE_API_TOKEN`, `HUGGINGFACE_API_KEY`, `JWT_SECRET`) are loaded strictly from environment variables (or git-ignored local `.env`). Missing keys return clean error messages or safe fallbacks without crashing.
2. **Strict CORS Policy (`ALLOWED_ORIGINS`)**: Configured via comma-separated `ALLOWED_ORIGINS` (for example `https://krishtande.github.io`). Wildcard `*` is rejected and stripped in production.
3. **Per-IP Rate Limiting (`slowapi`) & Queuing**: Separate per-IP rate limits protect AI endpoints (`AI_RATE_LIMIT_PER_MINUTE=15` req/min) and Image endpoints (`IMAGE_RATE_LIMIT_PER_MINUTE=5` req/min), alongside concurrency queuing (`CONCURRENCY_LIMIT=2`) and daily image quota tracking.
4. **Payload Limits & Pydantic Validation**: Enforces strict body-size limits on both `Content-Length` and streamed/chunked payloads (`1 MB` JSON, `10 MB` media/image uploads) and strict Pydantic field bounds on every route.
5. **Redacted Telemetry Logs**: Server & uvicorn logs record only operational metadata (method, route path, status code, duration) and automatically mask API keys, auth headers, and sensitive query parameters — user prompts and keys are never logged.

---

## 2. Hardware & System Requirements

| Component | Minimum Spec | Recommended |
| :--- | :--- | :--- |
| **Python** | Python 3.10+ | Python 3.11 / 3.12 |
| **RAM** | 512 MB (chat/proxy without Whisper) / 2.5 GB (with Whisper Small) | 4.0 GB+ |
| **CPU** | 1–2 Cores | 4 Cores |
| **GPU (Optional)** | None (CPU int8) | NVIDIA CUDA (for faster STT) |

---

## 3. Deploy to Render (Production Hosting)

1. Push this repository to GitHub and create a **New Web Service** in the [Render Dashboard](https://dashboard.render.com/) connected to the repo.
2. Leave **Root Directory** blank (repo root) so `backend.main:app` imports resolve cleanly, and set:
   - **Environment:** `Python 3`
   - **Build Command:**
     ```bash
     pip install -r backend/requirements.txt
     ```
   - **Start Command:**
     ```bash
     uvicorn backend.main:app --host 0.0.0.0 --port $PORT
     ```
   - **Health Check Path:** `/health` (returns HTTP `200` with `{"status":"ok",...}`)
3. Add **Render Environment Checklist** in Render **Environment** settings (never commit real secrets to Git):

   | Variable | Example / Value | Description |
   | :--- | :--- | :--- |
   | `GEMINI_API_KEY` | `AIza...` | Primary Gemini key (Chat, Query Router, Search Grounding & Native Images) |
   | `CLOUDFLARE_ACCOUNT_ID` | `<account_id>` | Cloudflare Workers AI Account ID for `@cf/black-forest-labs/flux-1-schnell` |
   | `CLOUDFLARE_API_TOKEN` | `<api_token>` | Cloudflare Workers AI token (10,000 free neurons/day budget tracking) |
   | `FRED_API_KEY` | `<fred_key>` *(optional)* | Optional free FRED API key for latest US CPI, NFP, GDP & Fed Funds actuals |
   | `ENVIRONMENT` | `production` | Enables strict CORS enforcement and production `/health` key diagnostics |
   | `ALLOWED_ORIGINS` | `https://krishtande.github.io` | Comma-separated allowed frontend domains (wildcard `*` rejected) |
   | `JWT_SECRET` | `openssl rand -hex 32` | Recommended so issued device tokens persist across Render cold starts |
   | `AI_RATE_LIMIT_PER_MINUTE` | `15` | Per-IP rate limit for AI chat, title, follow-ups & transcribe |
   | `IMAGE_RATE_LIMIT_PER_MINUTE` | `5` | Per-IP rate limit for Image Studio generation/edit/describe |
   | `IMAGE_DAILY_QUOTA` | `50` | Daily per-device image quota |

> **Render Cold Starts:** Free-tier Render containers sleep after inactivity and require **30–60s** to boot. HiTech displays `"Server is waking up — cold starts can take 30–60s. Please wait or tap Retry."` until `/health` returns `200 OK`.

4. Deploy and verify:
   ```bash
   curl https://<your-render-service>.onrender.com/health
   # {"status":"ok","provider":"gemini","chat_model":"gemini-3.8-flash","chat_mode":"live","key_present":true}
   ```

---

## 4. Local Setup & Execution

### Option A: Standard Local Python Environment

From the **repository root**:

1. **Create and activate a virtual environment**:
   ```bash
   python -m venv backend/venv
   # Windows PowerShell:
   .\backend\venv\Scripts\Activate.ps1
   # Linux / macOS:
   source backend/venv/bin/activate
   ```
2. **Install pinned dependencies**:
   ```bash
   pip install -r backend/requirements.txt
   ```
3. **Configure your local `backend/.env`**:
   ```bash
   cp backend/.env.example backend/.env
   ```
   Add `GEMINI_API_KEY` and any optional keys locally (never commit `backend/.env`).
4. **Start the server**:
   ```bash
   uvicorn backend.main:app --host 0.0.0.0 --port 8000 --reload
   ```
5. **Verify health endpoint**:
   ```bash
   curl http://localhost:8000/health
   ```

### Option B: Docker Container

```bash
docker build -t hitech-backend -f backend/Dockerfile backend
docker run -d -p 8000:8000 --env-file backend/.env --name hitech-backend hitech-backend
```

---

## 5. API Endpoints

* `GET /health`: Operational health status, `chat_mode` (`live` | `degraded`), `key_present`, discovered models, and image capability without exposing secrets.
* `POST /v1/auth/register`: Signed HS256 JWT device token issuance.
* `POST /v1/chat/stream`: SSE streaming chat proxy with query routing (`STATIC` / `FRESH` / `MARKET` / `DOC`), Google Search grounding sources (`event: sources`), model metadata (`event: meta`), and daily quota guards (`AI` rate limit).
* `POST /v1/title`: Conversation title generation using `TITLE_MODEL` (`AI` rate limit).
* `POST /v1/followups`: Three context-aware follow-up chips generated in the user's language (`AI` rate limit).
* `POST /v1/transcribe`: Audio transcription via `faster-whisper` (`AI` rate limit, `10 MB` limit).
* `GET /v1/market/quotes` & `GET /v1/market/snapshot`: Live 16-symbol Yahoo Finance & Binance snapshot built on `live_data` plus deterministic market mood (`risk-on` | `risk-off` | `mixed`) and reasons.
* `GET /v1/market/quote?symbols=BTC,USDINR,NIFTY50`: Unified multi-provider live quote endpoint (up to 20 symbols, English/Hindi/Hinglish aliases & Yahoo search fallback, Binance WS/REST/data host -> CoinGecko -> Yahoo / Twelve Data / Finnhub).
* `GET /v1/market/search?q=reliance`: Search canonical symbols, aliases, and Yahoo Finance tickers.
* `GET /v1/market/history?symbol=BTC&range=1d`: Intraday / multi-day OHLCV points (`1d`, `5d`, `1mo`, `3mo`, `6mo`, `1y`).
* `GET /v1/market/stream?symbols=BTC,USDINR`: SSE endpoint pushing initial quotes and only changed prices.
* `GET /v1/market/brief`: 5-line Hinglish AI brief grounded in live quotes & top 3 high-impact events (10-min cache + safety footer).
* `GET /v1/market/economic-calendar`: FairEconomy live calendar (`15m` fresh cache / `6h` stale fallback) + optional FRED US macro actuals (`?impact=`, `?currency=`, `?days=`).
* `GET /signals`: Multi-feed RSS intelligence signals (`12m` TTL).
* `GET /v1/settings/key-status` & `POST /v1/settings/gemini-key`: Masked key diagnostics and optional local verification.
* `GET /v1/image/providers`: Image fallback chain status (`gemini,cloudflare,pollinations,aihorde`).
* `POST /v1/image/generate`, `/v1/image/generate/stream`, `/v1/image/edit`, `/v1/image/describe`: Image Studio endpoints with progress stages, hash cache & per-device daily quota (`Image` rate limit, `10 MB` upload cap).
* `POST /v1/image/magic-prompt`, `/v1/image/intent`: `TITLE_MODEL` prompt enhancement and chat image-intent detection.

---

## 6. Running the Backend Tests

Run automated tests from the repository root (zero live Gemini quota consumed):
```bash
pytest backend/tests -v
```
