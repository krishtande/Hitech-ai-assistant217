# HiTech · Sovereign AI Assistant

<p align="center">
  <img src="assets/branding/icon_master.svg" width="140" height="140" alt="HiTech Master Monogram" />
</p>

<p align="center">
  <strong>Cross-Platform AI Assistant, Executive Briefing Dashboard & Private Encrypted Vault</strong><br>
  Built with Flutter · Dart · Riverpod · Drift SQLite · FastAPI · On-Device AES-256-GCM
</p>

<p align="center">
  <a href="https://krishtande.github.io/Hitech-ai-assistant217/#/briefing"><strong>Live Web Demo (GitHub Pages)</strong></a> •
  <a href="#screenshots">Screenshots</a> •
  <a href="#features">Features</a> •
  <a href="#platform-notes--limitations">Platform Notes</a> •
  <a href="#getting-started--run-steps">Run Steps</a> •
  <a href="#github-pages-deployment">GitHub Pages</a> •
  <a href="LICENSE">Apache 2.0 License</a>
</p>

---

## Overview

**HiTech** is an offline-first, cross-platform AI assistant and executive productivity workspace built in Flutter & Dart with an optional FastAPI backend proxy. It combines interactive macro briefings, weekly analytics & PDF export, grounded document Q&A, multilingual Hindi/Hinglish/English voice & smart reminders, and local AES-256-GCM vault protection.

> **Live Hash-Routed Web Preview:** `https://krishtande.github.io/Hitech-ai-assistant217/#/briefing`
> *(The static GitHub Pages demo runs all UI, cached briefing/tasks, local text extraction & BM25 Document Q&A, PDF export, PIN Vault lock, and the on-device offline assistant engine in-browser. Multi-provider Cloud AI chat can use your own API keys in Settings or a local FastAPI backend; Image Studio generation and local Ollama require running the backend/Ollama on your machine.)*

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

## Features

1. **Interactive Executive Briefing (`#/briefing`) & Weekly Report (`#/briefing/weekly`)**
   - Daily AI Briefing digest with reorderable/toggleable dashboard widgets, notification drawer, interactive signals (filter/search/pin/detail sheet), persistent task manager, and briefing audio playback (uses Web `SpeechSynthesis` on Web; word-paced timer playback fallback in non-Web briefing card, with full `flutter_tts` spoken synthesis in Voice Mode).
   - **Calendar Integration (`Aaj ki meetings`)**: reads device calendar events on **Android & iOS** (`device_calendar`) with runtime permission handling, and automatically falls back to in-app tasks, reminders, and agenda items on **Web and Desktop (Windows/macOS/Linux)**. Includes schedule summaries in the spoken briefing script.
   - **Briefing & Weekly PDF Export**: branded executive PDF generation (`pdf` + `printing`, normalized ASCII Helvetica text) with Share/Save (`share_plus` / `file_picker` / browser download) across Web, Mobile, and Desktop, plus interactive `Mon–Sun` bar analytics (`fl_chart`) with `This Week / Last Week` switcher.

2. **AI Assistant, Document Q&A, Voice & Smart Reminders**
   - **Document Q&A (`#/documents`)**: upload text-based PDF, TXT, MD, or DOCX files (`file_picker`, up to 25 MB; scanned image-only PDFs are not OCR'd), extract & chunk text locally with Okapi BM25 ranking, persist indexed docs locally (`shared_preferences`), and generate grounded answers with `Source: Page X` citations (works offline with the on-device engine, or with configured Cloud LLMs / local Ollama when available).
   - **Voice Mode**: speech-to-text commands (`speech_to_text`) and spoken replies (`flutter_tts`) supporting English and Hindi (`hi-IN`), live 11-bar waveform + mid-speech Stop button, and clear fallback banners on browsers/platforms without microphone STT support.
   - **Hindi / Hinglish / English Support**: automatic language detection + `Auto / English / Hindi / Hinglish` override in Settings, `flutter_localizations` (`en` / `hi`) for core navigation/labels/hints, `Noto Sans Devanagari` font fallback via `google_fonts` (plus web font stylesheet), and `hi-IN` voice locale support.
   - **Smart Reminders**: natural-language parsing of Hindi/Hinglish/English schedules (`aaj`, `kal`, `parso`, `"shaam 6 baje"`, `"next Monday"`), editable confirmation card before saving, local notifications (`flutter_local_notifications` OS scheduling on mobile/Windows/macOS, active-tab timer + browser notifications on Web), and sync into Pending Tasks & Briefing.

3. **Vault & App Security**
   - **Biometric Unlock (`local_auth`)**: Fingerprint / Face Unlock / Windows Hello toggle in Settings on supported Android, iOS, Windows, and macOS hardware, with automatic PIN fallback on Web, Linux, and biometric-less devices.
   - **Salted 4–6 Digit PIN Lock**: never stores or logs plaintext PINs; stores a 32-byte random salt + 10,000-round iterated SHA-256 hash in `flutter_secure_storage` (with `SharedPreferences` fallback only if a stripped test/headless environment lacks a platform keystore), supports set/change/remove PIN, and enforces a 30-second cooldown lockout after 5 wrong attempts.
   - **On-Device AES-256-GCM Vault**: encrypts Vault message bodies in Dart (`cryptography` AES-256-GCM) before storing them in local Drift SQLite, and blocks Cloud AI providers inside Vault (`vaultAiProvider` only permits Local Ollama or on-device Mock AI). Conversation titles stay unencrypted metadata, and the Vault AES key is stored in `flutter_secure_storage`.
   - **Auto-Lock (`Immediately / 30 sec / 1 min / 5 min`)**: locks App and Vault immediately when backgrounded (`paused`/`hidden`) and on inactivity timers (with a 15-second on-screen reading grace window when set to `Immediately`).

4. **Polish, Offline Mode & Smooth Motion**
   - **Onboarding (`#/onboarding`)**: 3-slide welcome tour (`What is HiTech`, `Core Capabilities`, `Privacy & Vault`) with persistent `hasSeenOnboarding` flag and `Replay Onboarding` button in Settings.
   - **Offline-First Caching**: persists full chats/memories in Drift SQLite (`sqlite3.wasm` + IndexedDB on Web), caches the latest `BriefingDigest`, tasks, pinned signals, and up to 15 recent non-vault conversations in `shared_preferences`, monitors connectivity (`connectivity_plus`) with `Offline Mode` / `Back Online` banners, auto-refreshes Briefing on reconnect, blocks offline Image Studio actions clearly, and falls back from unreachable Cloud AI to the local on-device engine.
   - **Smooth Animations & Reduce Motion**: fade + slide route transitions, animated chart draw-ins, `StaggeredEntrance` cards, `AnimatedPressFeedback`, `RepaintBoundary` isolation on heavy layers, and a `Reduce Motion` setting (also honoring OS `disableAnimations`) that turns off transitions, background orbs, and blur effects.

---

## Platform Notes & Limitations

- **Storage & Encryption on Web vs Native**: On Android (`EncryptedSharedPreferences`), iOS/macOS (`Keychain`), Windows (`Credential Manager`), and Linux (`libsecret`), `flutter_secure_storage` uses OS credential storage. On **Web**, `flutter_secure_storage_web` stores encrypted blobs in browser `localStorage` via WebCrypto (not hardware keystore), and Drift runs SQLite over `sqlite3.wasm` + IndexedDB. AES-256-GCM cipher operations run in Dart memory using the `cryptography` package.
- **Biometrics & Calendar**: Biometrics (`local_auth`) require enrolled hardware on Android/iOS/Windows/macOS and automatically use PIN fallback on Web and Linux. Device calendar sync (`device_calendar`) is Android/iOS only; Web and Desktop show in-app tasks, reminders, and agenda items instead.
- **Notifications on Web & Desktop**: Scheduled background OS notifications work natively via `flutter_local_notifications` (`zonedSchedule`) on Android, iOS, macOS, and Windows; Web relies on in-app timers (up to 7 days) + browser Web Notification permission while the tab stays open.
- **Voice, Fonts & PDFs**: Voice STT relies on browser `SpeechRecognition` (best on Chrome/Edge) or OS speech services and shows an unsupported notice where unavailable (e.g. Linux / browsers without Web Speech API). `Noto Sans Devanagari` loads via Google Fonts when online or falls back to OS Devanagari fonts offline. PDF Q&A extracts embedded text streams only (scanned image PDFs without text layers need text pasting or external OCR).

---

## Getting Started & Run Steps

### Prerequisites
- **Flutter SDK** (`stable`, e.g. 3.47+) & **Dart SDK** (`^3.4.0`)
- **Python 3.10+** *(optional — only needed for the local FastAPI backend proxy / image generation routes)*

### 1. Clone & Install Dependencies
```bash
git clone https://github.com/krishtande/Hitech-ai-assistant217.git
cd Hitech-ai-assistant217
flutter pub get
```

### 2. Run the Flutter Web / Desktop / Mobile App
```bash
# Run on Chrome (Web)
flutter run -d chrome

# Or build & serve release web bundle locally
flutter build web --release
python -m http.server 8080 --directory build/web
```
Open `http://localhost:8080/#/briefing`.

### 3. (Optional) Start the FastAPI Backend Proxy
```bash
# From the repository root:
python -m venv backend/venv
# Windows PowerShell: .\backend\venv\Scripts\Activate.ps1
# macOS/Linux: source backend/venv/bin/activate
pip install -r backend/requirements.txt
# Windows: copy backend\.env.example backend\.env   (macOS/Linux: cp backend/.env.example backend/.env)
# Add your GEMINI_API_KEY / provider keys locally (never commit .env)
uvicorn backend.main:app --host 0.0.0.0 --port 8000
```
API docs will be available at `http://localhost:8000/docs`.

### 4. Run Static Analysis & Full Test Suite
```bash
flutter analyze --fatal-infos --fatal-warnings
flutter test
```

---

## GitHub Pages Deployment

HiTech uses Flutter's default hash routing (`#/briefing`, `#/chat`, `#/vault`, `#/settings`), which works out-of-the-box on static hosts like GitHub Pages without server-side URL rewrite rules.

- Automated deployment workflow: [.github/workflows/deploy-pages.yml](.github/workflows/deploy-pages.yml) builds Flutter Web with `--base-href "/Hitech-ai-assistant217/"` on pushes to `main` and publishes to the `gh-pages` branch.
- To serve live: in your GitHub repository go to **Settings → Pages → Build and deployment → Deploy from a branch**, select **`gh-pages`** (`/ (root)`), and save.

---

## Architecture & Docs
- [Architecture Overview](docs/ARCHITECTURE.md)
- [Privacy Policy](docs/PRIVACY_POLICY.md)
- [Ollama Local AI Setup](docs/OLLAMA_SETUP.md)
- [CI Secrets Guide](docs/CI_SECRETS.md)

---

## License

Licensed under the **Apache License, Version 2.0** — see [LICENSE](LICENSE) for full terms.
