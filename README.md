# HiTech · Sovereign Luxury Artificial Intelligence Assistant

<p align="center">
  <img src="assets/branding/icon_master.svg" width="160" height="160" alt="HiTech Master Monogram" />
</p>

<p align="center">
  <strong>The Ultra-Luxury Cross-Platform AI Assistant for Desktop, Mobile & Web</strong><br>
  Built with Flutter 3.47 · Riverpod · Drift SQLite · Hardware-Anchored AES-256-GCM
</p>

<p align="center">
  <a href="#architecture">Architecture</a> •
  <a href="#core-capabilities">Core Capabilities</a> •
  <a href="#data-sovereignty">Data Sovereignty</a> •
  <a href="#getting-started">Getting Started</a> •
  <a href="#release-builds">Release Builds</a> •
  <a href="#phase-7-roadmap">Roadmap</a>
</p>

---

## Executive Overview

**HiTech** is an ultra-premium, local-first artificial intelligence assistant engineered for executives, strategic operators, and high-performance individuals. Crafted with obsessive attention to aesthetic elegance, typography, and mathematical responsiveness, HiTech merges cutting-edge on-device security with bespoke conversational intelligence.

### Design Philosophy
- **Obsidian Onyx & Champagne Gold Palette**: Inspired by haute horlogerie, Swiss private banking portals, and bespoke luxury interfaces.
- **Glassmorphism & Depth Physics**: Multi-layered backdrop blurs (`BackdropFilter`), hairline metallic borders (`0.8px` to `1.2px`), and subtle living ambient auras.
- **Micro-Animations & Zero-Jank**: 60fps virtualization, custom draggable titlebars, responsive navigation rail collapsing, and fluid spring transitions.

---

## Core Capabilities

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                            HiTech Core Ecosystem                            │
├───────────────────┬───────────────────┬───────────────────┬─────────────────┤
│ Executive Chat    │ Daily Briefing    │ Cognitive Memory  │ Private Vault   │
│ • Stream AI State │ • Global Markets  │ • Context Graph   │ • AES-256-GCM   │
│ • Rich Markdown   │ • Macro Signals   │ • BLUF Relevance  │ • PBKDF2 Salted │
│ • Executive Plans │ • Agenda Priority │ • Instant Pinning │ • Biometrics    │
│ • Voice Overlay   │ • Audio Briefing  │ • JSON Portability│ • Zero Escrow   │
└───────────────────┴───────────────────┴───────────────────┴─────────────────┘
```

1. **Executive Consultation & Voice Interface**:
   - Real-time token streaming with simulated thinking phases and high-contrast typographic rendering.
   - Interactive Executive Daily Plan cards with actionable task toggles and focus countdown timers.
   - Pulsing concentric gold audio visualizer with multi-speed pitch and voice persona selections.
2. **Cognitive Memory & Knowledge Vault**:
   - Long-term memory repository with weighted keyword scoring and BLUF (Bottom Line Up Front) contextual injection.
   - Private Vault isolated in Drift SQLite and encrypted with on-device AES-256-GCM.
   - Local biometric authentication (Face ID, Touch ID, Windows Hello) and salted master PIN protection.
3. **Strategic Daily Briefings**:
   - Real-time macro market summaries (S&P 500, NASDAQ, Gold, Bitcoin, 10Y Yields).
   - Intelligence signals curated by category with one-tap executive talking points.
4. **Desktop Native Sovereign Integration**:
   - Custom draggable luxury title bar with minimize, maximize, and custom close buttons.
   - System tray integration with silent background residency and window restore.
   - Global native hotkey (`Ctrl + Space`) to summon the Quick Ask floating modal from anywhere.
   - High-throughput virtualization stress-tested with 2,000 continuous messages at 60fps.
5. **Document Q&A ("Ask your files" — Phase 8 Module A)**:
   - **On-Device Text Extraction**: Pure-Dart zero-dependency text extraction for PDF, DOCX, TXT, MD, JSON, and CSV.
   - **Drag & Drop and File Picker**: Native desktop file staging and picker integration.
   - **Adaptive Context Engine**: Short documents (≤3,200 chars) are injected directly into context; long documents are automatically window-chunked (600 chars, 100-char overlap) and indexed via pure-Dart **Okapi BM25**.
   - **Strict Grounding & Citation Highlighting**: Answers cite verified sources (`[Page X]`); tapping a citation opens the gold `CitationExcerptSheet` verification modal displaying the exact source passage.
   - **Executive Quick Actions**: One-tap triggers for Executive Summary, Action Items, Plain English Explanation, and Flashcards.
   - **Sovereign Vault Isolation**: Files attached within Private Vault sessions are locked to local AI execution and are mathematically blocked from cloud transmission.

---

## Data Sovereignty & Security

HiTech adheres to a zero-compromise privacy charter:
- **Zero Cloud Transmission**: All chats, memories, and configurations remain strictly on your physical device.
- **Zero Telemetry**: No third-party analytics trackers, crash reporters, or advertising beacons.
- **Irreversible Cryptographic Purge**: Instantly wipe all databases, encryption keys, and cached state with a single confirmed action.
- See full [Privacy Policy Charter](docs/PRIVACY_POLICY.md).

---

## Getting Started

### Prerequisites
- **Flutter SDK**: 3.47.7 or later (Channel stable)
- **Dart SDK**: 3.4.0 or later
- **Supported Platforms**: Windows 10/11 (x64), Web (All modern browsers), macOS (Sonoma+), Linux (Debian/Ubuntu), Android (API 21+), iOS (15+).

### Installation & Run

```bash
# 1. Clone the repository
git clone https://github.com/your-org/hitech.git
cd hitech

# 2. Install dependencies
flutter pub get

# 3. Run development web server
flutter run -d chrome

# 4. Run tests
flutter test
```

---

## Release Builds & CI/CD Matrix

HiTech includes an automated GitHub Actions CI/CD matrix supporting release builds for all six platforms without manual intervention:

| Platform | Build Command / Pipeline | Output Artifact |
| :--- | :--- | :--- |
| **Web** | `flutter build web --release` | `build/web/` (CanvasKit + WASM SQLite) |
| **Windows** | `.github/workflows/release.yml` | `HiTech_Setup_v1.0.0.exe` (Inno Setup) |
| **Android** | `.github/workflows/release.yml` | `app-release.apk` / `app-release.aab` |
| **Linux** | `.github/workflows/release.yml` | `HiTech_v1.0.0_amd64.deb` & Portable tar.gz |
| **macOS** | `.github/workflows/release.yml` | `HiTech-macOS-Release.zip` |
| **iOS** | `.github/workflows/release.yml` | Archive / TestFlight IPA |

See [CI Secrets Configuration Guide](docs/CI_SECRETS.md) for setting up repository keys.

---

## Phase 7 Roadmap: Real AI Integration

Phase 6 marks the completion of all local architecture, quality assurance, branding assets, and release build workflows. 

Phase 7 will introduce real API handoffs:
- [Phase 7 API Integration Plan](docs/PHASE7_API_PLAN.md)
- Claude 3.5 Sonnet / OpenAI GPT-4o / Gemini 1.5 Pro API connectors.
- ElevenLabs neural voice synthesis.
- Real-time financial feeds (AlphaVantage / Polygon.io).

---

## Executive Theme System & Adding a 7th Theme

HiTech features a sovereign multi-theme token architecture supporting 6 executive color themes. Color themes operate independently from Dark/Light mode and feature dynamic accent intensity scaling, persona accent blending, and live web `<meta name="theme-color">` synchronization.

### The 6 Curated Themes
1. **Aurora Midnight (Default)**: Royal deep indigo (`#07080F`) with violet (`#7C5CFF`) & electric cyan (`#22D3EE`).
2. **Emerald Mind**: Cyber emerald (`#06100D`) with mint green (`#10B981`) & electric lime (`#A3E635`).
3. **Ocean Pulse**: Deep oceanic navy (`#050B16`) with cobalt blue (`#3B82F6`) & aqua cyan (`#06B6D4`).
4. **Rose Neon**: Dark velvet plum (`#0C0710`) with rose crimson (`#F43F5E`) & neon purple (`#A855F7`).
5. **Royal Gold**: Obsidian black (`#0A0A0C`) with imperial gold (`#D4AF37`) & soft champagne (`#F5E6B8`).
6. **Sunset Ember**: Warm espresso ember (`#0E0806`) with sunset tangerine (`#FB923C`) & neon rose (`#F472B6`).

### How to Add a 7th Theme in 3 Easy Steps

The theme system is fully declarative. To add a new theme (e.g. `Amethyst Sovereign`):

1. **Register the Enum Value** in [`lib/core/theme/app_theme_id.dart`](file:///lib/core/theme/app_theme_id.dart):
   ```dart
   enum AppThemeId {
     auroraMidnight,
     emeraldMind,
     oceanPulse,
     roseNeon,
     royalGold,
     sunsetEmber,
     amethystSovereign, // 1. Add your new theme enum
   }
   ```
   Add metadata to `displayName`, `description`, and `icon`:
   ```dart
   case AppThemeId.amethystSovereign:
     return 'Amethyst Sovereign';
   ```

2. **Define Dark & Light Palettes** in [`lib/core/theme/app_palette.dart`](file:///lib/core/theme/app_palette.dart):
   ```dart
   static const AppPalette _amethystDark = AppPalette(
     themeId: AppThemeId.amethystSovereign,
     brightness: Brightness.dark,
     bg: Color(0xFF090611),
     surface: Color(0xFF130E22),
     surfaceHigh: Color(0xFF1D1633),
     glassFill: Color(0xB8151026),
     primary: Color(0xFF9333EA),
     secondary: Color(0xFFC084FC),
     glowColor: Color(0xFF9333EA),
     orbColors: [Color(0xFF9333EA), Color(0xFFC084FC)],
     border: Color(0x389333EA),
     borderMuted: Color(0x1F9333EA),
     text: Color(0xFFFAF5FF),
     mutedText: Color(0xFFA855F7),
     success: Color(0xFF10B981),
     warning: Color(0xFFF59E0B),
     error: Color(0xFFF43F5E),
   );
   ```
   *(Ensure WCAG AA contrast ratio `AppPalette.contrastRatio(palette.text, palette.bg) >= 4.5:1`).*

3. **Map the Theme in `AppPalette.forTheme`**:
   ```dart
   case AppThemeId.amethystSovereign:
     return isDark ? _amethystDark : _amethystLight;
   ```

**That's it!** The Settings appearance grid, theme preview card, live persistence, syntax highlighting, and widget cross-fades automatically pick up your new theme.

---

## License

© 2026 HiTech Intelligence Systems Inc. All rights reserved.  
Open-source third-party dependencies are acknowledged in the in-app Licenses directory.

