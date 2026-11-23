# HiTech Sovereign Backend Proxy Service

A privacy-preserving, high-performance FastAPI proxy designed to broker real-time generative intelligence for the **HiTech Luxury Sovereign Assistant**.

---

## 1. Key Architectural Guarantees

1. **Zero Secret Leakage**: API keys live strictly in the backend server's `.env` environment (`GEMINI_API_KEY`). No secrets are ever sent to client devices or stored in Git.
2. **Zero Conversation Logging**: Server logs capture strictly operational HTTP telemetry (timestamps, route paths, HTTP response codes, latency in ms). The server **never logs or persists conversation messages, memories, or audio data**.
3. **Free-Tier Protection**: Enforces per-device rate limiting (default: 15 requests/min) and server-side concurrency queuing to prevent quota bursts (`HTTP 429 RESOURCE_EXHAUSTED`).
4. **Sovereign Pluggability**: Seamlessly routes between:
   * **Google Gemini (Free Tier)** via official `google-genai` SDK
   * **Local Ollama** (100% on-device air-gapped LLM)
   * **Anthropic Claude** (documented upgrade stub for paid enterprise API)

---

## 2. Hardware & System Requirements

| Component | Minimum Spec | Recommended |
| :--- | :--- | :--- |
| **Python** | Python 3.10+ | Python 3.11 / 3.12 |
| **RAM** | 2.5 GB (with Whisper Small) | 4.0 GB+ |
| **CPU** | 2 Cores | 4 Cores |
| **GPU (Optional)** | None (runs on CPU via int8) | NVIDIA CUDA (optional for 10x faster STT) |

---

## 3. Local Setup & Execution

### Option A: Standard Local Python Environment

1. **Navigate to the backend directory**:
   ```bash
   cd backend
   ```

2. **Create and activate a virtual environment**:
   ```bash
   python -m venv .venv
   # Windows:
   .venv\Scripts\activate
   # Linux / macOS:
   source .venv/bin/activate
   ```

3. **Install dependencies**:
   ```bash
   pip install -r requirements.txt
   ```

4. **Configure your `.env`**:
   ```bash
   cp .env.example .env
   ```
   Open `.env` and set your `GEMINI_API_KEY` (obtained for free from [Google AI Studio](https://aistudio.google.com/)).

5. **Start the server**:
   ```bash
   uvicorn backend.main:app --host 0.0.0.0 --port 8000 --reload
   ```

6. **Verify health endpoint**:
   ```bash
   curl http://localhost:8000/health
   ```

---

### Option B: Docker Container

1. **Build the container**:
   ```bash
   docker build -t hitech-backend .
   ```

2. **Run with your `.env`**:
   ```bash
   docker run -d -p 8000:8000 --env-file .env --name hitech-backend hitech-backend
   ```

---

## 4. API Endpoints

* `GET /health`: Health and active model telemetry.
* `POST /v1/auth/register`: Anonymous signed JWT device token issuance.
* `POST /v1/chat/stream`: Server-Sent Events (SSE) streaming chat reply with memory injection and persona guidance.
* `POST /v1/title`: Generates concise executive discussion titles.
* `POST /v1/transcribe`: Audio transcription fallback via self-hosted `faster-whisper`.

---

## 5. Running the Backend Tests

Run automated tests (with the Google Gemini client mocked so zero quota is consumed):
```bash
pytest backend/tests/test_backend.py -v
```
