# Local Model Setup Guide (Ollama & Air-Gapped LLMs)

**Philosophy**: 100% on-device data sovereignty. Zero bytes transmitted across the public internet.

---

## 1. Hardware Realities & Honest Trade-Offs

Running large language models locally on consumer hardware provides unparalleled privacy, but requires realistic expectations compared to cloud models like Google Gemini 1.5 Flash:

| Dimension | Cloud (Gemini Free) | Local Ollama (Consumer Laptop) | Local Ollama (High-End GPU) |
| :--- | :--- | :--- | :--- |
| **Data Privacy** | Subject to Google Free Tier sampling | **100% Sovereign & Air-Gapped** | **100% Sovereign & Air-Gapped** |
| **Generation Speed** | ~40–60 tokens/second | ~5–15 tokens/second (CPU only) | ~30–50 tokens/second (NVIDIA/Apple Silicon) |
| **System Load** | Minimal (Web traffic only) | High CPU/RAM utilization | Dedicated VRAM utilization |
| **Context Window** | 1,000,000+ tokens | 8,192 – 32,768 tokens | 8,192 – 32,768 tokens |
| **Reasoning Quality** | State-of-the-art | Excellent for summaries & direct answers | Excellent for summaries & direct answers |

> [!NOTE]
> Quality and speed depend directly on your physical hardware. On standard laptops without dedicated GPUs, smaller quantized models (3B to 7B parameters) are strongly recommended.

---

## 2. Installing Ollama

1. **Download Ollama**:
   * Visit the official portal: [https://ollama.com/download](https://ollama.com/download)
   * Download and install the version for your operating system (macOS, Windows, or Linux).

2. **Verify installation**:
   Open a terminal and run:
   ```bash
   ollama --version
   ```

---

## 3. Recommended Models for HiTech

Choose a model matched to your available system RAM:

### Option A: `llama3.2:3b` (Recommended for Laptops & 8GB RAM)
Compact, fast, and remarkably sharp for executive conversation:
```bash
ollama run llama3.2:3b
```

### Option B: `mistral:7b` (Recommended for 16GB+ RAM)
Exceptional executive tone, structured analytical outputs:
```bash
ollama run mistral:7b
```

### Option C: `phi3:mini` (Ultra-Lightweight 3.8B)
Engineered for rapid instruction following and minimal battery drain:
```bash
ollama run phi3:mini
```

---

## 4. Pointing the HiTech Backend Proxy to Ollama

1. Open your backend environment file (`backend/.env`):
   ```env
   LLM_PROVIDER=ollama
   OLLAMA_ENDPOINT=http://localhost:11434
   OLLAMA_MODEL=llama3.2:3b
   ```

2. Restart your backend server:
   ```bash
   uvicorn backend.main:app --host 0.0.0.0 --port 8000 --reload
   ```

3. In the HiTech Flutter App:
   * Navigate to **Settings > AI Brain & Intelligence Engine**.
   * Under **Active Assistant Brain**, select **Local (Ollama)**.
   * Click **Test Connection** to verify that the handshake succeeds.

---

## 5. Using Ollama with the Private Vault

When **Local (Ollama)** is active, HiTech permits AI consultation inside the **Private Knowledge Vault**, ensuring zero cloud exposure while maintaining intelligent interactive assistance.
