# Phase 7: Real AI & External API Integration Blueprint

**Status**: Planned & Prepared (To be executed in Phase 7 upon explicit user approval)  
**Security Constraint**: No secrets committed to git. All credentials stored in the Private Vault or local environment.

---

## 1. Objective

Phase 7 will transition HiTech from `MockAiProvider` to real-time generative intelligence, neural voice synthesizers, and live market data feeds while preserving the zero-knowledge local-first architecture established in Phases 1 through 6.

---

## 2. Pluggable `AiProvider` Architecture

The domain layer already abstracts AI generation behind the `AiProvider` contract:

```dart
abstract class AiProvider {
  Stream<String> generateStream({
    required String prompt,
    required List<ChatMessage> history,
    required String persona,
    List<MemoryItem> contextMemories = const [],
  });
}
```

In Phase 7, the following concrete implementations will be added:

```mermaid
graph TD
    AiProviderInterface["AiProvider (Interface)"]
    MockProvider["MockAiProvider (Offline / Demo)"]
    ClaudeProvider["AnthropicClaudeProvider (Claude 3.5 Sonnet)"]
    OpenAiProvider["OpenAiProvider (GPT-4o)"]
    GeminiProvider["GoogleGeminiProvider (Gemini 1.5 Pro)"]
    LocalLlamaProvider["LocalLlamaProvider (Ollama / On-Device)"]

    AiProviderInterface --> MockProvider
    AiProviderInterface --> ClaudeProvider
    AiProviderInterface --> OpenAiProvider
    AiProviderInterface --> GeminiProvider
    AiProviderInterface --> LocalLlamaProvider
```

---

## 3. Targeted Service Providers

### 3.1 LLM Inference Providers
1. **Anthropic Claude 3.5 Sonnet**:
   - Best-in-class for executive tone, complex strategic analysis, and strict adherence to BLUF formatting.
   - Streaming API via Server-Sent Events (SSE).
2. **OpenAI GPT-4o**:
   - High throughput, rapid streaming, and advanced code reasoning.
3. **Google Gemini 1.5 Pro**:
   - Exceptional 1M+ token context window for large document ingestion.
4. **Local LLaMA 3 / Mistral (Optional Local-Only Mode)**:
   - Connects to local `http://localhost:11434` (Ollama) for 100% air-gapped, zero-network intelligence.

### 3.2 Real Neural Voice & Audio Providers
1. **ElevenLabs Conversational AI / TTS**:
   - Ultra-realistic executive voice models (e.g. Adam, Rachel, Antoni).
   - Low-latency WebSocket streaming for real-time speech rendering.
2. **Deepgram Speech-to-Text (STT)**:
   - Ultra-fast real-time audio transcription with automatic punctuation and speaker diarization.

### 3.3 Live Global Market & Macro Data
1. **AlphaVantage / Polygon.io API**:
   - Live quotes for S&P 500, NASDAQ, Gold (XAU), Bitcoin, and 10-Year Treasury Yields.
2. **Financial Modeling Prep (FMP)**:
   - Real-time SEC filings, earnings transcripts, and analyst consensus.

---

## 4. Secure Key Management Strategy

API keys will NEVER be hardcoded or written to configuration files in the repository:
1. **Secure Vault Ingestion**:
   - In Settings, an "API Keys & Integrations" section will allow the user to input their API key.
   - Keys are immediately encrypted via `VaultCryptoService` with AES-256-GCM and stored in the on-device secure keystore.
2. **Runtime Fallback**:
   - If no API key is provided, HiTech seamlessly falls back to `MockAiProvider` with zero crashes or missing UI components.

---

## 5. Phase 7 Implementation Checklist

- [ ] Add `http` / `dio` or provider SDKs (`anthropic_sdk_dart`, `google_generative_ai`).
- [ ] Implement `ClaudeAiProvider` with SSE token streaming and error recovery.
- [ ] Implement `GeminiAiProvider` with multi-modal context support.
- [ ] Add API Key input modal with AES-256-GCM encryption in `SettingsScreen`.
- [ ] Add Provider Selector dropdown in Settings (Mock, Claude 3.5, GPT-4o, Gemini Pro, Local Ollama).
- [ ] Connect `VoiceConsultationDialog` to Deepgram STT and ElevenLabs TTS audio streaming.
- [ ] Connect `BriefingRepository` to real market ticker APIs with 15-minute caching.
