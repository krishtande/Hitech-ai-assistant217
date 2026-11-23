# Adding the Paid Anthropic Claude API (Zero-UI Change Upgrade)

**Architecture Guarantee**: The backend proxy encapsulates all provider communication. Activating Anthropic Claude requires editing **zero lines of Flutter code** in the client app.

---

## 1. Overview

HiTech is engineered with pluggable provider architecture (`backend/providers/claude.py`). To upgrade from Google Gemini Free Tier to Anthropic Claude 3.5 Sonnet, you simply supply your API key and update your backend configuration.

---

## 2. Step-by-Step Activation

### Step 1: Obtain your Anthropic API Key
1. Sign up at the [Anthropic Console](https://console.anthropic.com/).
2. Navigate to **API Keys** and generate a new key (prefix: `sk-ant-api03-...`).
3. Set your spend limits under **Billing > Limits** (e.g., \$10/month cap) to prevent unexpected usage charges.

### Step 2: Configure the Backend Environment
Open your `backend/.env` file and update the following variables:

```env
# Switch active provider to Claude
LLM_PROVIDER=claude

# Anthropic Credentials
ANTHROPIC_API_KEY=sk-ant-api03-your-actual-api-key-here

# Recommended Model (Claude 3.5 Sonnet for unmatched executive depth)
CLAUDE_MODEL=claude-3-5-sonnet-20241022

# Generation Parameters
MAX_OUTPUT_TOKENS=2048
REQUEST_TIMEOUT_SECONDS=30
```

### Step 3: Restart the Backend Server
```bash
# In your backend terminal
uvicorn backend.main:app --host 0.0.0.0 --port 8000 --reload
```

### Step 4: Verify in the Flutter App
1. Open the HiTech application.
2. In **Settings > AI Brain**, click **Test Connection**.
3. The probe will confirm: `Online (claude: claude-3-5-sonnet-20241022)`.
4. Your chat queries now route directly through Claude 3.5 Sonnet with zero UI modifications.

---

## 3. Recommended Models & Pricing Guidance

| Model | ID | Best For | Typical Latency |
| :--- | :--- | :--- | :--- |
| **Claude 3.5 Sonnet** | `claude-3-5-sonnet-20241022` | Complex strategic reasoning, executive memos | ~20–35 tokens/sec |
| **Claude 3.5 Haiku** | `claude-3-5-haiku-20241022` | Ultra-low latency, quick daily check-ins | ~60–80 tokens/sec |

---

## 4. Architectural Verification

The provider code is located at:
`backend/providers/claude.py`
It natively streams SSE `content_block_delta` events, injects persona style directives into the system prompt, and forwards memory context without requiring any mobile, desktop, or web app rebuilds.
