# Changelog

All notable changes to **HiTech** are documented in this file.

## [1.0.0] - 2026-11-30

**Version:** `1.0.0+1` (First Production Release)

### Features & Capabilities

#### Executive Briefing, Weekly Analytics & Calendar
- **Executive Briefing Dashboard (`#/briefing`)**: Reorderable and toggleable dashboard modules, notification drawer, priority intelligence signals (search, category filter, pin, and detail sheet), persistent pending tasks, and briefing audio digest playback (Web `SpeechSynthesis` in browser; word-paced timer in the briefing card plus full `flutter_tts` synthesis in Voice Mode).
- **Weekly Productivity Report (`#/briefing/weekly`)**: Interactive Monday–Sunday task completion trends powered by `fl_chart`, `This Week / Last Week` switcher, and executive PDF report export (`pdf`, `printing`, `share_plus`).
- **Calendar & Market Sentinel (`#/forex-calendar`)**: Reads device calendars on Android and iOS (`device_calendar`) with runtime permission handling and automatic in-app agenda fallback on Web and Desktop; includes dedicated Forex Market Sentinel and economic calendar views.

#### AI Chat, Grounded Document Q&A & Multilingual Voice
- **Multi-Provider AI Chat (`#/chat`)**: Supports user-configured Cloud AI providers (via runtime Settings API keys), Local Ollama, optional FastAPI backend proxy, Markdown & syntax-highlighted code rendering, Quick Ask modal, and graceful fallback to the on-device offline assistant engine.
- **Document Library & Grounded Q&A (`#/documents`)**: Upload text-based PDF, TXT, MD, or DOCX files (up to 25 MB; scanned image-only PDFs are not OCR'd), perform local chunking + Okapi BM25 retrieval (`shared_preferences` index persistence), and generate answers grounded in uploaded material with `Source: Page X` citations.
- **Voice Mode & Smart Reminders**: Speech-to-text input (`speech_to_text`), spoken replies (`flutter_tts`), live 11-bar waveform + stop action, plus natural-language Hindi/Hinglish/English reminder parsing (`aaj`, `kal`, `parso`, time expressions) with editable confirmation cards and `flutter_local_notifications` OS/in-app scheduling.
- **Hindi, Hinglish & English Support**: Automatic language detection with `Auto / English / Hindi / Hinglish` override in Settings, localized core strings (`en` / `hi`), `Noto Sans Devanagari` font fallback, and `hi-IN` speech locale support.

#### Privacy, Vault Security & Offline Resilience
- **Salted PIN & Hardware Biometrics (`#/vault`, `#/settings`)**: Supports 4–6 digit PINs stored as 32-byte random-salted 10,000-round SHA-256 hashes in `flutter_secure_storage`, 5-attempt 30-second cooldown lockout, auto-lock timers (`Immediately / 30 sec / 1 min / 5 min`), background lock, and `local_auth` biometrics on supported Android, iOS, Windows, and macOS hardware with automatic PIN fallback.
- **On-Device AES-256-GCM Vault**: Encrypts Vault message bodies in Dart using `cryptography` AES-256-GCM before persisting to Drift SQLite, stores the Vault key in `flutter_secure_storage`, and restricts Vault chats to local Ollama or the offline on-device engine.
- **Offline-First & Accessibility**: Drift SQLite persistence (`sqlite3.wasm` + IndexedDB on Web), cached briefing/tasks/recent conversations, live `connectivity_plus` status banners with auto-refresh on reconnect, 3-slide first-launch onboarding (`#/onboarding`), Light/Dark theme switcher (`material_ui` + `google_fonts`), and `Reduce Motion` mode.

### Release Engineering (`1.0.0+1`)
- Standardized `"HiTech"` display title and app metadata across Android, Windows, Web, Linux, and iOS.
- Generated full multi-platform launcher icons and Android Adaptive Icon (`mipmap-anydpi-v26`) from `assets/branding/` monogram assets via `flutter_launcher_icons`.
- Hardened Android release signing in `android/app/build.gradle.kts` to load `android/key.properties` when present (ignoring secrets/keystores in `.gitignore`) and safely fall back to debug signing when absent.
- Configured GitHub Actions CI (`flutter pub get`, `flutter analyze --fatal-infos --fatal-warnings`, `flutter test`) and added `docs/RELEASE.md` build instructions.
