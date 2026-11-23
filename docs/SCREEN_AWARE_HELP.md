# Screen-Aware Help Architecture & Sovereign Privacy Guide

## 1. Overview & Architectural Philosophy

**Screen-Aware Help** empowers HiTech users to capture an instantaneous desktop snapshot, crop to a region of interest, and redact sensitive personal credentials, financial figures, or passwords directly on-device before passing the context to Gemini Vision for strategic executive analysis.

```
       [User Trigger: Ctrl+Shift+S / Tray / /screen]
                           │
             ┌─────────────┴─────────────┐
             ▼                           ▼
    [Private Vault Active?]     [Feature Enabled in Settings?]
             │                                   │
       (YES) └─► [Hard Block & Alert]      (NO) └─► [Block & Alert]
             │                                   │
             └─────────────┬─────────────────────┘
                           │ (Both Passed)
                           ▼
              [One-Shot Snapshot Engine]
        (PowerShell GDI / macOS screencapture / Linux grim)
                           │
                           ▼
          [Interactive Redaction Canvas Dialog]
       - Drag-to-Crop Bounding Box
       - Drag-to-Redact Noir Masks ([REDACTED])
       - Clear / Undo Redaction Stack
       - Executive Directive & Vision Presets
                           │
             ┌─────────────┴─────────────┐
             ▼                           ▼
     [Discard Action]            [Analyze in HiTech]
   (0 Bytes Kept, Zeroed)                │
                                         ▼
                            [On-Device Rasterization]
                      (Hardware-Accelerated PNG Crop & Redact)
                                         │
                                         ▼
                             [Augmented Prompt Delivery]
                            (Gemini 1.5 Flash Vision / SSE)
```

---

## 2. Platform Capture Matrix & System Permissions

| Platform | Primary Implementation | Fallback Mechanism | Permissions Required |
|---|---|---|---|
| **Windows 10/11** | PowerShell .NET GDI `CopyFromScreen` | Synthetic Executive Desktop Frame | Standard user privileges; zero administrator prompt. |
| **macOS** | `/usr/sbin/screencapture -x` (Silent) | Synthetic Executive Desktop Frame | macOS System Settings > Privacy & Security > Screen Recording. |
| **Linux (Wayland)** | `grim <temp_path>` | `scrot` / `import` (X11) | Standard compositor screencopy protocol permissions. |
| **Linux (X11)** | `scrot <temp_path>` | ImageMagick `import` | X11 display access. |
| **Web / Headless Tests** | Synthetic High-Res Executive Desktop Generator | Instant vector demo frame | None (pure in-memory `dart:ui`). |

---

## 3. Sovereign Privacy & Safety Safeguards

1. **Strictly One-Shot Execution**:
   - Zero background video or continuous streaming capture.
   - Screen capture occurs only on deliberate user trigger (`Ctrl + Shift + S`, Tray action, or slash command `/screen`).
2. **Private Vault Sovereign Isolation**:
   - If a Private Vault session is unlocked or active, screen capture is immediately blocked with an un-bypassable security alert.
3. **On-Device Pixel Redaction**:
   - Redactions are drawn and composited in local memory using `dart:ui.Canvas`.
   - The obscured pixels are replaced with noir blackout blocks (`#0A0A0C`) with gold borders and `[REDACTED]` text before the image ever leaves the device.
4. **Transparent Gemini Free-Tier Disclosures**:
   - The redaction dialog displays a mandatory privacy banner:
     *"Sovereign Guard: Redacted regions are masked in local memory before network transmission. Visual payload will be processed via Gemini Vision. Vault exclusion enforced."*
5. **Developer Kill-Switch**:
   - Screen-Aware Help is guarded by `enableScreenAwareHelp` in `SettingsState` and `SettingsScreen` (defaults to **OFF**).

---

## 4. Keybindings & User Ingress Points

- **Global Desktop Shortcut**: `Ctrl + Shift + S` (Windows/Linux) or `Cmd + Shift + S` (macOS).
- **Desktop System Tray**: Right-click tray icon $\rightarrow$ **Analyze Screen (Screen-Aware Help)**.
- **Slash Commands**: `/screen`, `/vision`, or `/screenhelp` in the chat input bar.
- **Cheatsheet Reference**: Documented inside `ShortcutsCheatSheetDialog` (`Ctrl + /`).
