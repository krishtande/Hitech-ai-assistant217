# HiTech · Sovereign AI Assistant

<p align="center">
  <img src="assets/branding/icon_master.svg" width="140" height="140" alt="HiTech Master Monogram" />
</p>

<p align="center">
  <strong>Cross-Platform AI Assistant, Executive Briefing Dashboard & Private Biometric Vault</strong><br>
  Built with Flutter · Dart · Riverpod · Drift SQLite · FastAPI · Hardware-Anchored AES-256-GCM
</p>

<p align="center">
  <a href="https://krishtande.github.io/Hitech-ai-assistant217/#/briefing"><strong>Live Web Demo (GitHub Pages)</strong></a> •
  <a href="#screenshots">Screenshots</a> •
  <a href="#features">Features</a> •
  <a href="#getting-started--run-steps">Run Steps</a> •
  <a href="#github-pages-deployment">GitHub Pages</a> •
  <a href="LICENSE">Apache 2.0 License</a>
</p>

---

## Overview

**HiTech** is an offline-first, cross-platform AI assistant and executive productivity workspace built in Flutter & Dart with an optional FastAPI backend proxy. It combines interactive macro briefings, weekly analytics & PDF export, grounded document Q&A, multilingual Hindi/Hinglish/English voice & smart reminders, and zero-knowledge vault security.

> **Live Hash-Routed Web Preview:** `https://krishtande.github.io/Hitech-ai-assistant217/#/briefing`
> *(Static GitHub Pages demo runs all UI, cached briefing/tasks, offline Document Q&A, PDF export, Vault security lock, and Local Mock/On-Device engines in-browser; live Cloud AI proxy / backend image endpoints require running the FastAPI backend locally or adding your own API keys in Settings.)*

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
   - Daily AI Briefing digest with text-to-speech playback (`flutter_tts`), reorderable/toggleable dashboard widgets, notification drawer, interactive signals (filter/search/pin/detail sheet), and persistent task manager.
   - **Calendar Integration (`Aaj ki meetings`)**: reads device calendar events on mobile (`device_calendar`) and seamlessly falls back to in-app tasks/reminders on web/desktop, plus includes schedule summaries in voice briefings.
   - **Briefing & Weekly PDF Export**: branded executive PDF generation (`pdf` + `printing`) with Share/Save support (`share_plus`) across web, mobile, and desktop, plus interactive `Mon–Sun` bar analytics (`fl_chart`) with `This Week / Last Week` switcher.

2. **AI Assistant, Document Q&A, Voice & Smart Reminders**
   - **Document Q&A (`#/documents`)**: upload PDF, TXT, MD, or DOCX (`file_picker`), extract/chunk text locally with Okapi BM25 ranking, and answer strictly from document context with exact `Source: page/section` citations.
   - **Voice Mode**: speech-to-text commands (`speech_to_text`), spoken responses (`flutter_tts`), live animated waveform & stop control, and clear messages on platforms without STT support.
   - **Hindi / Hinglish / English Support**: automatic language detection + `Auto / English / Hindi / Hinglish` override in Settings, `flutter_localizations`, Devanagari font (`Noto Sans Devanagari`), and `hi-IN` speech support.
   - **Smart Reminders**: natural-language parsing of Hindi/Hinglish/English schedules (`aaj`, `kal`, `parso`, `"shaam 6 baje"`, `"next Monday"`), editable confirmation card before saving, local notifications (`flutter_local_notifications`), and sync into Pending Tasks & Briefing.

3. **Vault & App Security**
   - **Biometric Unlock (`local_auth`)**: Fingerprint / Face ID / Windows Hello toggle in Settings with automatic PIN fallback on Web, Linux, and biometric-less devices.
   - **Salted 4–6 Digit PIN Lock**: never stores plaintext PINs; stores salted multi-round hashes in `flutter_secure_storage`, supports set/change/remove PIN, and enforces a brute-force cooldown lockout after 5 wrong attempts.
   - **Auto-Lock (`Immediately / 30 sec / 1 min / 5 min`)**: locks both App and Vault on backgrounding or inactivity behind theme-adaptive lock screens.

4. **Polish, Offline Mode & 60fps Motion**
   - **Onboarding (`#/onboarding`)**: 3-slide welcome tour (`What is HiTech`, `Core Capabilities`, `Privacy & Vault`) with persistent `hasSeenOnboarding` flag and `Replay Onboarding` button in Settings.
   - **Offline-First Caching**: caches last `BriefingDigest`, tasks, and recent non-vault chats (`shared_preferences`), watches network state (`connectivity_plus`), displays top `Offline Mode` / `Back Online` banner, auto-refreshes on reconnect, and gracefully guards network-only AI/Image calls.
   - **60fps Animations & Reduce Motion**: fade + slide page transitions, chart draw-in animations, staggered card entrances, tactile press scaling, `RepaintBoundary` isolation, and a `Reduce Motion` toggle in Settings.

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
