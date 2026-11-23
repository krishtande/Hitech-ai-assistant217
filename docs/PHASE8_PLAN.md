# HiTech Phase 8: Signature Features Blueprint & Implementation Plan

**Date**: October 2026  
**Status**: PROPOSED (Waiting for User Approval)  
**Target Milestone**: Signature Luxury Features (Document Q&A, Smart Tools, Universal Capture, Screen-Aware Help, Cross-Device Sync)

---

## 1. Executive Summary & Architectural Principles

Phase 8 elevates **HiTech** from a luxury conversational AI into an indispensable executive operating system. It introduces signature features that set HiTech apart: on-device document retrieval, instant offline productivity tools, desktop screen analysis with mandatory redaction, and multi-device encrypted sync.

### Guiding Principles for Phase 8:
1. **Planning Mode & Phased Execution**: Build ONE module at a time. Run full verification (`flutter analyze` + `flutter test`) after each module and wait for approval before moving forward.
2. **Feature Flags**: Every new capability is guarded behind a developer toggle in **Settings > Developer & System Diagnostics** and has a complete **Mock mode** implementation.
3. **Sovereign Privacy**:
   - Zero silent transmissions: nothing leaves the device without explicit, per-action confirmation.
   - Private Vault isolation: Vault conversations and files **never hit cloud APIs**.
   - Gemini Free Tier Transparency: Clearly disclose Google's free-tier data terms before sending attachments or screenshots.
4. **Quota Efficiency**: Pure-Dart local tools and BM25 local ranking require 0 API calls, preserving free-tier limits.
5. **Platform Transparency**: State clearly what runs on Windows vs Android vs macOS/Linux, and document what cannot be tested on the current host.

---

## 2. Module Risk, Effort & Feasibility Matrix

| Module | Scope & Signature Capability | Effort | Risk | Hardware / OS Requirements | User Recommendation |
| :--- | :--- | :---: | :---: | :--- | :--- |
| **Module A** | **Document Q&A ("Ask your files")**: PDF, DOCX, TXT, MD, images. Local BM25 ranking, chunk citations, quick action chips, Vault isolation. | **Medium-High** | **Medium** | Pure-Dart text extraction runs on all platforms (Web, Windows, Android, macOS). | **Recommended** (High executive value) |
| **Module B** | **Smart Tools & Quick Commands**: Slash command popup (`/summarize`, `/plan`), prompt template library, instant local calculator/converters, luxury PDF/MD export. | **Medium** | **Low** | Pure Flutter logic; 100% testable and runnable on current machine. Zero API quota cost. | **Recommended** (High daily utility) |
| **Module C** | **Universal Capture & Smart Widgets**: Android share target & home widget (`home_widget`), Windows tray clipboard capture, iOS documented setup. | **Medium** | **Medium** | Windows clipboard verifiable locally; Android/iOS widget integration configured & documented. | **Recommended** (Great cross-device capture) |
| **Module D** | **Screen-Aware Help (Desktop, Opt-in)**: One-shot desktop capture, mandatory redaction/crop canvas preview, Gemini vision analysis, disabled in Vault. | **Medium** | **Medium** | Windows desktop capture; macOS permission notice; Linux Wayland limitations documented. | **Recommended** (Unique assistant feature) |
| **Module E** | **Cross-Device Sync (Optional)**: E2EE sync design, passphrase-derived encryption (Argon2), conflict resolution, Vault exclusion, `SyncRepository` mock. | **High** | **High** | Architectural design document (`docs/SYNC_DESIGN.md`) first; code implemented upon explicit approval. | **Optional** (Keep for last) |

---

## 3. Module Details & Step-by-Step Task Lists

### MODULE A: DOCUMENT Q&A ("Ask your files")

#### A.1 Architecture & Pipeline
```mermaid
graph LR
    File[Attached File<br/>PDF/DOCX/TXT/MD/IMG] --> Picker[FilePicker / Desktop Drop]
    Picker --> Chip[Luxury Document Chip<br/>Name, Size, Pages, Actions]
    Picker --> TextExtractor[On-Device Text Extractor]
    TextExtractor --> ChunkEngine[Text Chunking & Page Tagging]
    ChunkEngine --> BM25[Local BM25 / TF-IDF Ranker]
    BM25 --> TopK[Top-K Context Chunks]
    TopK --> PromptContext[Injected Prompt with Citations]
    PromptContext --> CloudWarning[Free-Tier Privacy Warning]
    CloudWarning --> Provider[ProxyAiProvider / MockAiProvider]
```

#### A.2 Implementation Tasks
- [ ] **A.1 Dependencies & Models**:
  - Add `file_picker: ^8.0.0` to `pubspec.yaml`.
  - Create `lib/features/documents/models/attached_document.dart` (id, name, path, bytes, extension, pageCount, sizeBytes, extractedText, chunks).
  - Create `lib/features/documents/models/document_chunk.dart` (chunkIndex, pageNumber, text, tokenEstimate).
- [ ] **A.2 Local Text Extractors**:
  - `PlainTextExtractor`: UTF-8 reader for `.txt` and `.md`.
  - `DocxTextExtractor`: Unzips `word/document.xml` using `archive` and extracts plain text via `xml`.
  - `PdfTextExtractor`: Pure-Dart text extraction supporting standard PDFs.
- [ ] **A.3 Chunking & Local BM25 Ranking Engine**:
  - `DocumentChunker`: Chunks documents into 600-character segments (~150 tokens) with 100-character overlap, maintaining page metadata.
  - `LocalBm25Ranker`: Fast keyword frequency / inverted index computing BM25 relevance scores. Selects top 3-5 chunks matching user query within token budget.
  - Document upgrade path to vector embeddings in `docs/DOCUMENT_QA_ARCHITECTURE.md`.
- [ ] **A.4 Luxury UI Components**:
  - `AttachedDocumentBar`: Sits above `InputBar` in `ChatScreen`. Displays document chip, page count, file size, and remove button.
  - `DocumentQuickActionsSheet`: One-tap executive actions ("Summarize Document", "Extract Action Items", "Key Takeaways", "Explain Simply", "Generate Briefing").
  - Drag-and-Drop: Wire up `desktop_drop` in `ChatScreen` so dropping files attaches them instantly.
- [ ] **A.5 Citations & Source Inspection**:
  - Format answers with tappable citation badges: `[Page 3]`.
  - Tapping opens `CitationExcerptSheet` highlighting the exact passage.
  - "Answer not found" guard: If top BM25 score is below relevance threshold, AI explicitly states information is not present in the document.
- [ ] **A.6 Persistence & Sovereign Vault Isolation**:
  - Drift SQLite table `conversation_documents` stores local document references.
  - Vault guard: Documents attached in a Vault conversation **strictly block cloud providers** and run through Mock/Ollama only.
- [ ] **A.7 Automated Tests**:
  - `test/documents_test.dart`: Extraction tests, chunking tests, BM25 ranking tests, Vault isolation assertions.

---

### MODULE B: SMART TOOLS & QUICK COMMANDS

#### B.1 Implementation Tasks
- [ ] **B.1 Slash Commands Autocomplete Popup**:
  - Detects `/` prefix in `InputBar`.
  - Floating glassmorphic autocomplete overlay with keyboard arrow selection:
    `/summarize`, `/translate`, `/rewrite`, `/explain`, `/plan`, `/brainstorm`, `/clear`, `/persona <name>`, `/remember <text>` (persists to Memory), `/forget`.
- [ ] **B.2 Executive Prompt Template Library**:
  - `PromptTemplate` model with variable parsing (e.g., `"Draft board memo on {topic} with {tone} tone"`).
  - Searchable `PromptLibraryDialog` with pre-built executive templates (Strategy, M&A, Technical, Governance).
  - Create, edit, delete, and JSON export/import.
- [ ] **B.3 Zero-AI Instant Local Tools**:
  - Math Calculator: regex evaluator for expressions (`(1200 * 1.15) - 350`, `sqrt(256)`).
  - Unit Converter: currency estimations, Celsius/Fahrenheit, Km/Miles, Kg/Lbs.
  - Date/Time Math: "days until Oct 31", "3 weeks from Friday".
  - Responses marked with a gold **`[INSTANT LOCAL TOOL]`** badge; zero network calls, zero quota consumption.
- [ ] **B.4 Conversation Export & Organization**:
  - Export conversation to clean Markdown (`.md`) or styled luxury PDF (`.pdf`).
  - Pin conversations to top of sidebar.
  - Conversation tags/folders (e.g., `#finance`, `#strategy`).
  - Vault security: Vault conversations require master PIN re-entry before export.
- [ ] **B.5 Automated Tests**:
  - `test/smart_tools_test.dart`: Command autocomplete, calculator math, prompt variable replacement, export formatting.

---

### MODULE C: UNIVERSAL CAPTURE & SMART WIDGETS

#### C.1 Implementation Tasks
- [ ] **C.1 Android Share Sheet & Home Screen Widget**:
  - Configure `receive_sharing_intent` for Android intent filters (`text/plain`, `image/*`).
  - Configure `home_widget` for Android app widgets: "Quick Ask", "Today's Top Task", "Start Voice".
- [ ] **C.2 iOS WidgetKit & Share Extension Setup**:
  - Create `docs/IOS_WIDGET_SHARE_SETUP.md` with complete Swift code, App Groups entitlement, and Info.plist configurations.
- [ ] **C.3 Windows / Linux Desktop Capture**:
  - System Tray menu action: **"Capture Clipboard to HiTech"**.
  - Quick Ask Sentinel hotkey (`Ctrl + Space`) detects clipboard text on explicit trigger.
  - Source attribution label: `[Captured via Clipboard]`.
- [ ] **C.4 Automated Tests**:
  - `test/capture_test.dart`: Text intake, clipboard parsing, source badge assignment.

---

### MODULE D: SCREEN-AWARE HELP (Desktop, Opt-in)

#### D.1 Implementation Tasks
- [ ] **D.1 Feature Flag & Safety Safeguards**:
  - Toggle in **Settings > Developer**: `enableScreenAwareHelp` (Default: **OFF**).
  - Hard disabled inside Private Vault (never capture screen while Vault is open).
- [ ] **D.2 One-Shot Desktop Capture Engine**:
  - Captures exactly one snapshot on trigger (`Ctrl + Shift + S` or Tray > "Analyze Screen").
  - Zero continuous capture; zero background recording.
- [ ] **D.3 Mandatory Pre-Send Privacy & Redaction Canvas**:
  - Interactive preview dialog:
    - Bounding-box crop tool (select only relevant window/region).
    - Blur / blackout brush for redacting passwords, bank details, or private names.
    - Transparent disclaimer: *"Captured image will be sent to Google Gemini for visual analysis under free-tier terms."*
    - Explicit **"Send to HiTech"** vs **"Discard"** buttons.
- [ ] **D.4 Multi-Modal Cloud Delivery**:
  - Formats image payload for `/v1/chat/stream` with Gemini 1.5 Flash vision.
  - Platform support matrix documented (Windows, macOS permissions, Linux X11/Wayland).
- [ ] **D.5 Automated Tests**:
  - `test/screen_help_test.dart`: Crop bounding calculations, redaction masking, Vault rejection assertions.

---

### MODULE E: CROSS-DEVICE SYNC (Optional, Do Last)

#### E.1 Implementation Tasks
- [ ] **E.1 Architectural Specification**:
  - Write `docs/SYNC_DESIGN.md`: End-to-end encryption (PBKDF2/Argon2 passphrase derivation, AES-256-GCM payloads, remote server stores opaque ciphertext only).
  - Conflict resolution design (Last-Write-Wins timestamps).
  - Vault exclusion rules.
- [ ] **E.2 SyncRepository Abstraction & Local Mock**:
  - Implement `SyncRepository` interface with `MockSyncRepository` for testing.
  - Round-trip encryption tests: `test/sync_test.dart`.

---

## 4. Verification & Quality Gates

Every module must meet the following criteria before advancing:
1. `flutter analyze` reports **0 issues found**.
2. `flutter test` reports **100% passing tests** (expanding on existing 59 tests).
3. Production web build compiles cleanly (`flutter build web --release`).
4. Walkthrough markdown artifact detailing changes, screenshots/visual previews, and privacy disclosures.

---

## 5. Next Immediate Action

Once you approve this Implementation Plan:
We will immediately begin **MODULE A: DOCUMENT Q&A ("Ask your files")**, following the step-by-step task list and maintaining complete privacy and testing rigor.
