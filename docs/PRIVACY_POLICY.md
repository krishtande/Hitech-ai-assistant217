# HiTech Privacy Policy & Data Sovereignty Charter

> [!IMPORTANT]
> **LEGAL REVIEW NOTICE**: This document represents an architectural privacy specification and template reflecting the current implementation of the HiTech Sovereign Assistant. Prior to distributing this application commercially or in enterprise environments, you MUST conduct your own independent legal review to comply with applicable data protection laws (e.g., GDPR, CCPA, HIPAA).

**Effective Date**: October 2026  
**Revision**: 1.1.0 (Phase 7 Real Cloud & Local AI Edition)  
**Governing Principle**: Zero-Knowledge, Zero-Telemetry, Total On-Device Sovereignty

---

## 1. Introduction

HiTech Intelligence Systems ("HiTech", "we", "our") is engineered exclusively for executives, strategic operators, and high-performance individuals who require uncompromised privacy. 

HiTech operates under a **local-first, privacy-preserving paradigm**. This charter explains how your personal data, queries, knowledge vaults, and external proxy requests are handled.

---

## 2. Core Privacy Principles & Cloud AI Realities

### 2.1 Free-Tier Cloud AI Processing (Google Gemini API)
* When you configure and enable the Google Gemini Free Tier, your chat prompts and conversation turns are sent via direct TLS connection through your designated backend proxy directly to Google AI Studio APIs.
* **Free-Tier Disclosure**: Under Google's standard Free Tier Terms of Service, Google may sample, review, and utilize conversation data to train and improve its generative models.
* **User Obligation**: You should **never** transmit sensitive corporate trade secrets, personally identifiable health information, or confidential passwords over the free tier.
* **Full Data Transparency**: At any time, you may view the exact payload leaving your device via **Settings > AI Brain > Inspect What Leaves Your Device**.

### 2.2 Strict Private Vault Isolation (Zero Cloud Ingestion)
* **Hard Architectural Block**: Conversations and documents stored in the **Private Knowledge Vault** are strictly forbidden from transmitting data to any cloud provider.
* In the Vault, the system permits **only**:
  1. 100% on-device Local Models (Ollama) running on your local machine, or
  2. Local Offline Mock Engine (No AI).
* There is no consent bypass or override permitting cloud ingestion of Vault data.

### 2.3 Military-Grade Local Vault Encryption
* **Algorithm**: Records and notes in the Private Knowledge Vault are encrypted on-device using **AES-256-GCM** (Advanced Encryption Standard in Galois/Counter Mode).
* **Key Derivation**: Keys are derived locally using a cryptographically random salt and **PBKDF2 / SHA-256** key derivation functions.
* **Hardware Enclave Backing**: On supported devices, master secrets are anchored within the native OS hardware keystore (Apple Keychain, Android EncryptedSharedPreferences, or Windows DPAPI).
* **Zero Cloud Escrow**: We hold no decryption keys or escrow backdoors.

### 2.4 Local SQLite Persistence
* Conversational records, cognitive memories, and daily agendas are stored within a sandboxed **Drift SQLite** database on your physical device filesystem.
* All data remains on-device unless explicitly purged or exported by you.

---

## 3. Data Control & Portability

You retain total sovereignty over your application state:
1. **Memory Control**: You can toggle *"Let HiTech use my memories in replies"* off at any time in Settings.
2. **Quota Guards**: Set daily message caps to prevent accidental cloud quota exhaustion.
3. **Instant JSON Corpus Export**: Export your entire conversational corpus and memory graph to a portable JSON file.
4. **Cryptographic Purge**: Permanently wipe all databases, stored keys, cache files, and settings at any time.

---

## 4. Hardware Permissions

HiTech requests only the minimum OS permissions required for core user-initiated features:
* **Microphone**: Accessed solely during Voice Consultation mode. On platforms without native STT, audio is recorded locally and sent directly to your self-hosted backend proxy (`/v1/transcribe`) using `faster-whisper`.
* **Biometrics (Face ID / Touch ID / Windows Hello)**: Used exclusively to unlock the Private Vault on-device.
* **System Tray & Window Management**: Used for desktop residency and global quick-access hotkeys (`Ctrl+Space`).

---

## 5. Contact & Auditing

For independent security inquiries, cryptographic audits, or source verification, contact:  
`security@hitech-intelligence.internal`
