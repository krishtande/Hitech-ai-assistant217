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
3. Add **Environment Variables** in Render **Environment** settings (never commit real secrets to Git):

   | Variable | Example / Description |
   | :--- | :--- |
   | `ENVIRONMENT` | `production` (disables local dev origin regex) |
   | `ALLOWED_ORIGINS` | `https://krishtande.github.io` *(comma-separated for multiple domains; do not use `*`)* |
   | `JWT_SECRET` | Strong random secret (`>= 16` chars, e.g. `openssl rand -hex 32`) |
   | `LLM_PROVIDER` | `gemini` *(or `claude` / `ollama`)* |
   | `GEMINI_API_KEY` | Optional Gemini API key from Google AI Studio |
   | `AI_RATE_LIMIT_PER_MINUTE` | `15` *(per-IP limit for AI chat, title, transcribe, prompt helpers)* |
   | `IMAGE_RATE_LIMIT_PER_MINUTE` | `5` *(stricter per-IP limit for image generation/edit/describe)* |
   | `AUTH_RATE_LIMIT_PER_MINUTE` | `10` *(per-IP limit for `/v1/auth/register` and key settings)* |
   | `IMAGE_DAILY_QUOTA` | `50` *(daily per-IP image quota)* |

4. Deploy and verify:
   ```bash
   curl https://<your-render-service>.onrender.com/health
   # {"status":"ok","provider":"gemini","chat_model":"gemini-2.5-flash","version":"1.0.0"}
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

* `GET /health`: Operational health status (`{"status":"ok",...}`) without exposing secrets.
* `POST /v1/auth/register`: Signed JWT device token issuance.
* `POST /v1/chat/stream`: SSE streaming chat reply (`AI` rate limit).
* `POST /v1/title`: Conversation title generation (`AI` rate limit).
* `POST /v1/transcribe`: Audio transcription via `faster-whisper` (`AI` rate limit, `10 MB` limit).
* `GET /v1/image/providers`: Image provider configuration status.
* `POST /v1/image/generate`, `/v1/image/edit`, `/v1/image/describe`: Image Studio endpoints (`Image` rate limit, `10 MB` limit on uploads).
* `POST /v1/image/magic-prompt`, `/v1/image/intent`: Prompt translation & intent routing.

---

## 6. Running the Backend Tests

Run automated tests from the repository root (zero live Gemini quota consumed):
```bash
pytest backend/tests -v
```
