# HiTech Technical Architecture Specification

**Edition**: Sovereign Release 1.0.0  
**Stack**: Flutter 3.47 · Riverpod 2.5 · Drift SQLite 2.18 · WebAssembly / C++ FFI

---

## 1. System Architecture Overview

HiTech is engineered using a clean, unidirectional, layered architecture designed for cross-platform resilience and zero-knowledge privacy.

```mermaid
graph TD
    subgraph UI_Layer ["Presentation & UI Layer"]
        Shell["AppShell & Draggable TitleBar"]
        Chat["ChatScreen & Message Virtualizer"]
        Voice["Voice Consultation Dialog"]
        Briefing["Executive Briefing Screen"]
        Memory["Cognitive Memory Screen"]
        Vault["Private Vault Screen"]
        Settings["Settings & Diagnostics Screen"]
    end

    subgraph State_Layer ["State Management (Riverpod 2.5)"]
        ChatCtrl["ChatController (StateNotifier)"]
        ConvListCtrl["ConversationListController"]
        BriefingCtrl["BriefingController"]
        MemoryCtrl["MemoryController"]
        VaultCtrl["VaultController"]
        SettingsCtrl["SettingsController"]
    end

    subgraph Domain_Layer ["Domain & AI Abstraction"]
        AiProvider["AiProvider (Interface)"]
        MockAi["MockAiProvider (Streaming Engine)"]
        MemService["LocalMemoryService (BLUF Weighting)"]
        CryptoService["VaultCryptoService (AES-256-GCM)"]
        AuthService["VaultAuthService (Biometrics / PBKDF2)"]
        DesktopSvc["DesktopService (Tray / Hotkeys)"]
    end

    subgraph Data_Layer ["Persistence & Storage Layer"]
        ConvRepo["ConversationRepository"]
        MemoryRepo["MemoryRepository"]
        BriefingRepo["BriefingRepository"]
        DriftDB["AppDatabase (Drift SQLite / WASM)"]
        SecureStorage["FlutterSecureStorage / SharedPreferences"]
    end

    Shell --> State_Layer
    Chat --> ChatCtrl
    Chat --> ConvListCtrl
    Voice --> ChatCtrl
    Briefing --> BriefingCtrl
    Memory --> MemoryCtrl
    Vault --> VaultCtrl
    Settings --> SettingsCtrl

    ChatCtrl --> AiProvider
    AiProvider --> MockAi
    MockAi --> MemService
    MemService --> MemoryRepo

    VaultCtrl --> CryptoService
    VaultCtrl --> AuthService
    VaultCtrl --> ConvRepo

    ConvListCtrl --> ConvRepo
    BriefingCtrl --> BriefingRepo
    MemoryCtrl --> MemoryRepo
    SettingsCtrl --> DesktopSvc

    ConvRepo --> DriftDB
    MemoryRepo --> DriftDB
    CryptoService --> SecureStorage
```

---

## 2. Layer Descriptions

### 2.1 Presentation Layer
- **`AppShell`**: Responsive container managing navigation rails, drawer collapse, and the desktop luxury draggable title bar.
- **`ChatScreen`**: High-performance conversation workspace featuring token stream buffers, LaTeX/Markdown rendering, GFM checklist parsing, and executive plan cards.
- **`VoiceConsultationDialog`**: Concentric circular pulsing audio visualizer mimicking human cadence.
- **Glassmorphic Tokens**: Built on centralized `AppColors`, `AppSpacing`, `AppRadius`, and `AppDurations`.

### 2.2 State Management Layer (`StateNotifierProvider`)
- Unidirectional state flow where every screen subscribes to immutable state records.
- Explicit lifecycle and timer management (e.g. `enableInactivityTimer: false` in test harnesses) preventing memory leaks.

### 2.3 Domain & Cryptographic Layer
- **`VaultCryptoService`**:
  - Uses `cryptography` package on-device.
  - Generates 12-byte cryptographically secure random nonces for every encryption operation.
  - Produces packed Base64 blobs: `[12-byte nonce] + [16-byte authentication tag] + [ciphertext]`.
  - Constant-time string matching for salted PBKDF2 hash verification.
- **`LocalMemoryService`**:
  - Evaluates search relevance using term frequency, category matching, and temporal decay.
  - Automatically injects top relevant memories into AI context prompts as BLUF (Bottom Line Up Front) background.

### 2.4 Persistence Layer
- **Drift SQLite (`AppDatabase`)**:
  - Native C++ SQLite via `sqlite3_flutter_libs` on Windows, Linux, macOS, Android, and iOS.
  - WebAssembly SQLite via `drift_worker.js` and `sqlite3.wasm` on Web.
  - Strict partition between public conversations (`isVault = false`) and encrypted vault conversations (`isVault = true`).

---

## 3. Desktop Native Hardware Integration

```mermaid
sequenceDiagram
    participant User as Executive User
    participant OS as Windows / macOS / Linux OS
    participant Hotkey as HotKeyManager (Ctrl+Space)
    participant Tray as TrayManager
    participant Window as WindowManager
    participant App as HiTech Floating Sentinel

    User->>OS: Presses Ctrl + Space
    OS->>Hotkey: Broadcast Native Key Event
    Hotkey->>Window: Show & Bring to Front
    Window->>App: Render Quick Ask Sentinel
    User->>App: Submits urgent strategic query
    App-->>User: Streams executive answer
    User->>App: Clicks Close (X)
    App->>Window: Hide to Tray (No Termination)
    Window->>Tray: Maintain Background Residency
```

---

## 4. Cross-Platform Compilation Strategy

- **Web Target**: Built with Flutter release engine, CanvasKit renderer, and WebAssembly SQLite worker for 60fps in browser environments.
- **Windows Target**: CMake-driven Win32 application wrapped in single-file Inno Setup installer.
- **Linux Target**: GTK-3 application bundled into standard `.deb` Debian package and portable `.tar.gz`.
- **Android Target**: Gradle Kotlin DSL with R8 minification, resource shrinking, and ProGuard obfuscation.
- **macOS / iOS Target**: CocoaPods bundle with hardened runtime and privacy usage descriptions.
