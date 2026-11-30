# HiTech · Sovereign AI Assistant

<p align="center">
  <img src="assets/branding/icon_master.svg" width="136" height="136" alt="HiTech Master Monogram" />
</p>

<p align="center">
  <strong>Cross-Platform AI Assistant, Real-Time Executive Briefing & On-Device AES-256-GCM Vault</strong><br>
  Version <code>v1.0.0+1</code> · Flutter · Dart · Riverpod · Drift SQLite · FastAPI
</p>

<p align="center">
  <a href="https://krishtande.github.io/Hitech-ai-assistant217/#/briefing"><strong>Live Web Demo</strong></a> •
  <a href="#demo">Demo</a> •
  <a href="#download">Download</a> •
  <a href="#features">Features</a> •
  <a href="#tech-stack">Tech Stack</a> •
  <a href="#folder-structure">Structure</a> •
  <a href="#roadmap">Roadmap</a> •
  <a href="LICENSE">Apache 2.0 License</a>
</p>

---

## Demo

![HiTech Interactive Walkthrough](docs/demo.gif)

> **Demo Walkthrough (`docs/demo.gif`):** Add a recorded walkthrough GIF at `docs/demo.gif` to animate this preview slot. Until recorded, explore the verified screen captures in [Screenshots](#screenshots) (starting with [`docs/screenshots/briefing.png`](docs/screenshots/briefing.png)).

---

## Live Demo

- **Web App (GitHub Pages):** https://krishtande.github.io/Hitech-ai-assistant217/#/briefing

> **Hosted Backend Free-Tier Cold Start Note:** When connected to a free-tier hosted FastAPI backend (such as Render), the server sleeps after periods of inactivity, so the **first `/health` check or live request may take 30–60 seconds**. HiTech shows `"Server jag raha hai, 30-60 sec lag sakte hain"` with a **Retry** control while waking up.  
> If no hosted backend URL is set or the server cannot be reached, HiTech seamlessly switches to its on-device/mock fallback engines and shows compact **`Offline/Demo`** and **`Demo data`** indicators so Briefing, Document Q&A (BM25), Vault encryption, and PDF export keep working. You can also set a custom backend URL anytime under **Settings → Backend URL (Optional Override)**.

---

## Download

Pre-built binaries are published on the GitHub Releases page via [`.github/workflows/release.yml`](.github/workflows/release.yml):

- **All Releases & Checksums:** https://github.com/krishtande/Hitech-ai-assistant217/releases

### Android APK Install

1. Open [GitHub Releases](https://github.com/krishtande/Hitech-ai-assistant217/releases) and download `app-release.apk` (built from `HiTech-Android-Release-APK`).
2. Transfer or open the `.apk` file on your Android device.
3. If prompted, allow **Install unknown apps** for your browser or file manager in Android Settings.
4. Tap **Install** and launch **HiTech**.

### Windows x64 Portable Zip Install

1. Open [GitHub Releases](https://github.com/krishtande/Hitech-ai-assistant217/releases) and download `HiTech-Windows-x64-Portable.zip` (or use the Inno Setup `.exe` installer if attached to the release).
2. Extract **all** files inside the archive into a permanent folder (keep `hitech.exe`, `flutter_windows.dll`, plugin DLLs, and `data/` together).
3. Double-click `hitech.exe` to launch **HiTech**. *(If Windows SmartScreen appears on an unsigned build, click **More info → Run anyway**.)*

> Want to compile signed APK or Windows builds yourself? Follow [docs/RELEASE.md](docs/RELEASE.md) and review [CHANGELOG.md](CHANGELOG.md).

---

## Features

1. **Live Executive Briefing & Real-Time RSS Signals (`#/briefing`, `#/briefing/weekly`, `#/forex-calendar`)**
   - **Real RSS Signals Aggregation (`GET /signals`)**: Backend ([backend/services/signals.py](backend/services/signals.py)) fetches free RSS feeds across `Business`, `Finance`, and `Technology` configured in [backend/signals_feeds.json](backend/signals_feeds.json), deduplicates stories across sources, classifies `High` / `Medium` / `Low` impact, isolates individual feed timeouts/errors, and caches responses for 12 minutes.
   - **Offline Cache, Pull-to-Refresh & Demo Fallback**: Displays publisher source names and clickable original links on every card and detail sheet, supports `RefreshIndicator` pull-to-refresh, shimmer loading skeletons, inline error retry, offline signal restoration (`Offline Cache`), and automatic mock fallback labeled `Demo data` when offline or unconfigured.
   - **Briefing Workspace & Analytics**: Reorderable/toggleable dashboard cards, notification drawer, persistent task manager, briefing voice digest, Android/iOS device calendar sync (`device_calendar`) with desktop/web agenda fallback, Weekly Report charts (`fl_chart`), and branded PDF export.

2. **Hosted FastAPI Backend & Configurable Endpoints**
   - **Configurable Runtime URL**: Accepts `--dart-define=BACKEND_URL` at build time (injected automatically from GitHub repo variable `vars.BACKEND_URL` in [deploy-pages.yml](.github/workflows/deploy-pages.yml)), defaults to `http://localhost:8000` in debug mode, and supports a validated & saved Settings override.
   - **Cold-Start Health Probing**: Checks `GET /health` at startup with slow-wake notification (`"Server jag raha hai, 30-60 sec lag sakte hain"`) and seamless offline/demo fallback.
   - **Production Hardening** ([backend/README.md](backend/README.md)): Environment-only secrets, strict `ALLOWED_ORIGINS` CORS (wildcard `*` stripped in production), per-IP `slowapi` rate limiting (separate AI and Image Studio limits), request size caps, Pydantic input validation, and redacted telemetry logs.

3. **Multilingual AI Chat, Grounded Document Q&A & Voice Mode (`#/chat`, `#/documents`)**
   - **Document Q&A**: Upload text-based PDF, TXT, MD, or DOCX files (up to 25 MB; scanned image-only PDFs are not OCR'd), chunk & index locally with Okapi BM25 ranking persisted in `shared_preferences`, and answer with `Source: Page X` citations.
   - **Hindi / Hinglish / English Intelligence**: Automatic script/language detection, `Auto / English / Hindi / Hinglish` override in Settings, localized core labels (`en` / `hi`), `Noto Sans Devanagari` font fallback, speech-to-text (`speech_to_text`), and spoken replies (`flutter_tts`).
   - **Smart Reminders**: Natural-language Hindi/Hinglish/English schedule parsing (`aaj`, `kal`, `parso`, `"shaam 6 baje"`) with confirmation cards and local notification scheduling (`flutter_local_notifications`).

4. **Sovereign Privacy, PIN/Biometric Vault & Release Polish (`#/vault`, `#/settings`)**
   - **Hardware Biometrics & Salted PIN**: Optional Fingerprint / Face Unlock / Windows Hello (`local_auth`) with automatic 4–6 digit PIN fallback stored as a 32-byte random-salted, 10,000-round SHA-256 hash in `flutter_secure_storage` and 5-attempt 30-second cooldown lockout.
   - **On-Device AES-256-GCM Encryption**: Vault message bodies are encrypted locally (`cryptography` AES-256-GCM) before storage in Drift SQLite, and Vault conversations block cloud AI routing (local Ollama / on-device engine only).
   - **Multi-Platform Release Packaging**: Unified `"HiTech"` display names, adaptive launcher icons generated from `assets/branding/`, `key.properties` Android signing with debug fallback, 16 light/dark themes, onboarding tour (`#/onboarding`), and `Reduce Motion`.

---

## Screenshots

### Executive Briefing Dashboard (`#/briefing`)
![Executive Briefing Dashboard](docs/screenshots/briefing.png)

### Weekly Report Analytics (`#/briefing/weekly`) & Forex Market Sentinel (`#/forex-calendar`)
| Weekly Productivity & Signal Trend (`#/briefing/weekly`) | Forex Market Sentinel & Economic Calendar (`#/forex-calendar`) |
| :---: | :---: |
| ![Weekly Report Analytics](docs/screenshots/weekly_report.png) | ![Forex Market Sentinel](docs/screenshots/forex_calendar.png) |

### Multilingual AI Chat (`#/chat`), Document Q&A (`#/documents`) & Image Studio (`#/image-studio`)
| Conversational AI (Hindi / Hinglish / English) | Grounded Document Q&A Library | Creative AI Image Studio |
| :---: | :---: | :---: |
| ![AI Chat Assistant](docs/screenshots/chat.png) | ![Documents Library](docs/screenshots/documents.png) | ![HiTech Image Studio](docs/screenshots/image_studio.png) |

### Security Vault (`#/vault`), Workflows (`#/workflows`), Onboarding (`#/onboarding`) & Settings (`#/settings`)
| Private PIN & Biometric Vault | Autonomous Strategic Workflows |
| :---: | :---: |
| ![Vault Security Lock](docs/screenshots/vault.png) | ![Autonomous Workflows](docs/screenshots/workflows.png) |
| **3-Slide First-Launch Onboarding** | **16 Executive Themes & Security Settings** |
| ![First-Launch Onboarding](docs/screenshots/onboarding.png) | ![Settings & Themes](docs/screenshots/settings.png) |

---

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **App Framework & UI** | Flutter (`stable`), Dart `^3.4.0`, `material_ui`, `google_fonts`, `fl_chart` |
| **State & Navigation** | `flutter_riverpod`, `go_router` |
| **Persistence & Security** | `drift` + `sqlite3_flutter_libs` (`sqlite3.wasm` / IndexedDB on Web), `shared_preferences`, `flutter_secure_storage`, `cryptography` (AES-256-GCM), `local_auth` |
| **AI, Docs & Device APIs** | On-device Okapi BM25 (`xml`, `archive`, `file_picker`), `pdf` & `printing`, `speech_to_text`, `flutter_tts`, `device_calendar`, `flutter_local_notifications`, `connectivity_plus`, `url_launcher` |
| **Backend Proxy (`backend/`)** | Python 3.10+, FastAPI, Uvicorn, Pydantic v2, `httpx`, `slowapi`, `PyJWT`, `google-genai`, `faster-whisper`, Pillow |
| **CI/CD & Hosting** | GitHub Actions ([ci.yml](.github/workflows/ci.yml), [deploy-pages.yml](.github/workflows/deploy-pages.yml), [release.yml](.github/workflows/release.yml)), GitHub Pages, Render |

---

## Folder Structure

```text
hitech/
├── .github/workflows/       # CI quality checks, GitHub Pages deploy, multi-OS release matrix
├── android/                 # Android runner, adaptive icons, key.properties signing setup
├── assets/branding/         # Master SVG monogram, adaptive foreground, launcher icons
├── backend/
│   ├── providers/           # Gemini, Claude, Ollama & Image Studio provider routers
│   ├── services/            # Auth JWT, SlowAPI limiters, RSS signals, market/calendar, STT
│   ├── tests/               # Pytest suite (auth, RSS signals, production hardening, image studio)
│   ├── signals_feeds.json   # Configurable RSS feed URLs (Business, Finance, Technology)
│   ├── config.py            # Environment settings, CORS sanitization & rate limits
│   ├── main.py              # FastAPI app (/health, /signals, /v1/* endpoints, SPA serving)
│   └── README.md            # Render deployment & backend hardening guide
├── docs/
│   ├── screenshots/         # UI screenshots embedded in README
│   ├── ARCHITECTURE.md      # System architecture & sovereign security design
│   ├── RELEASE.md           # Signed Android APK & Windows release build instructions
│   └── ...                  # Privacy policy, CI secrets, Ollama setup & QA reports
├── lib/
│   ├── core/                # Theme palettes, localization, connectivity, /health, link opener
│   ├── data/                # Drift SQLite database & conversation repositories
│   ├── features/            # briefing, chat, documents, image_studio, memory, reminders, settings, shell, vault, voice, workflows
│   ├── models/              # Domain models (chat messages, conversations)
│   └── shared/              # Reusable glass cards, buttons, skeletons & brand logo widgets
├── test/                    # Flutter unit & widget test suite
├── windows/                 # Windows desktop runner & Inno Setup packaging config
├── CHANGELOG.md             # Release history starting at v1.0.0+1
└── pubspec.yaml             # Flutter dependencies & launcher icon configuration
```

---

## Getting Started & Run Steps

### Prerequisites

- **Flutter SDK** (`stable`, 3.47+) & **Dart SDK** (`^3.4.0`)
- **Python 3.10+** *(optional — only needed to run the FastAPI backend proxy / live RSS & image routes locally)*

### 1. Clone & Install Dependencies

```bash
git clone https://github.com/krishtande/Hitech-ai-assistant217.git
cd Hitech-ai-assistant217
flutter pub get
```

### 2. Run the App

```bash
# Run on Chrome (debug defaults BACKEND_URL to http://localhost:8000)
flutter run -d chrome

# Or pass a hosted backend URL at build time
flutter build web --release --dart-define=BACKEND_URL=https://your-backend.onrender.com
python -m http.server 8080 --directory build/web
```

### 3. (Optional) Start the FastAPI Backend Proxy

```bash
python -m venv backend/venv
# Windows PowerShell: .\backend\venv\Scripts\Activate.ps1
# macOS/Linux: source backend/venv/bin/activate
pip install -r backend/requirements.txt
# Copy backend/.env.example -> backend/.env and add local keys (never commit .env)
uvicorn backend.main:app --host 0.0.0.0 --port 8000
```

Interactive API docs are served at `http://localhost:8000/docs`. See [backend/README.md](backend/README.md) for Render cloud hosting steps.

### 4. Verify Analysis & Tests

```bash
flutter analyze --fatal-infos --fatal-warnings
flutter test
python -m pytest backend/tests/
```

---

## Platform Notes & Limitations

- **Storage & Encryption**: Native targets use OS keystores (`EncryptedSharedPreferences`, Keychain, Credential Manager, `libsecret`). On **Web**, secrets reside in browser `localStorage` via WebCrypto (`flutter_secure_storage_web`) and Drift uses `sqlite3.wasm` + IndexedDB; AES-256-GCM encryption runs in Dart memory via `cryptography`.
- **Biometrics & Calendar**: Hardware biometrics (`local_auth`) require enrolled sensors on Android/iOS/Windows/macOS and fall back to PIN on Web/Linux. Device calendar sync (`device_calendar`) is Android/iOS only; Web and Desktop show in-app tasks and reminders instead.
- **Voice, Fonts & PDFs**: Browser STT requires Web Speech API support; offline PDF Q&A extracts embedded text layers only (image-only scans are not OCR'd).

---

## Roadmap

- **Command Palette (`Ctrl+K` / `Cmd+K`)**: Keyboard-first quick-action launcher to jump between screens, search cached documents/signals, and run assistant prompts from anywhere.
- **Opt-In End-to-End Encrypted Cloud Sync**: Cross-device synchronization of workspace tasks, pinned RSS signals, memories, and preferences using client-side encrypted blobs.
- **Encrypted Sovereign Backup & Restore**: User-passphrase-protected `.hitechbackup` archive export & recovery for Vault threads, local SQLite history, and knowledge library snapshots.

---

## Architecture & Docs

- [Changelog (v1.0.0)](CHANGELOG.md)
- [Release Build Guide (Android & Windows)](docs/RELEASE.md)
- [Backend Proxy & Render Deploy Guide](backend/README.md)
- [Architecture Overview](docs/ARCHITECTURE.md)
- [Privacy Policy](docs/PRIVACY_POLICY.md)
- [Ollama Local AI Setup](docs/OLLAMA_SETUP.md)
- [CI Secrets Guide](docs/CI_SECRETS.md)

---

## License

Licensed under the **Apache License, Version 2.0** — see [LICENSE](LICENSE) for full terms.
