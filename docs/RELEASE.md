# HiTech v1.0.0 Release & Build Guide

**Version:** `1.0.0+1`  
**App Display Name:** `HiTech`

> **Zero-Secret Build Policy:** Never embed API keys, `.env` files, `key.properties`, or `.jks`/`.keystore` files into source control or release binaries. Cloud AI provider keys are supplied by end users at runtime in **Settings** (stored locally via platform secure storage) or kept inside git-ignored `backend/.env` when running the optional FastAPI proxy.

---

## 1. Pre-Release Verification

Run static analysis, tests, and launcher icon checks from the repository root before cutting a release build:

```bash
flutter pub get
flutter analyze --fatal-infos --fatal-warnings
flutter test
```

*(Optional — regenerate platform icons from `assets/branding/` monogram assets)*:

```bash
dart run flutter_launcher_icons
```

---

## 2. Android Release Build (APK & App Bundle)

### Signing Configuration (`android/key.properties`)
`android/app/build.gradle.kts` reads signing credentials from `android/key.properties` (both `android/key.properties`, `key.properties`, `*.jks`, and `*.keystore` are excluded in `.gitignore` and `android/.gitignore`).

- **With production keystore:**
  1. Generate a keystore (one time, stored safely outside Git):
     ```bash
     keytool -genkey -v -keystore android/hitech_release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias hitech_release_key
     ```
  2. Copy `android/key.properties.example` to `android/key.properties` and fill in your passwords/alias:
     ```properties
     keyAlias=hitech_release_key
     keyPassword=YOUR_KEY_PASSWORD
     storeFile=../hitech_release.jks
     storePassword=YOUR_STORE_PASSWORD
     ```
     *(Both `storeFile=../hitech_release.jks` and `storeFile=hitech_release.jks` pointing to `android/hitech_release.jks` are resolved safely.)*
- **Without `android/key.properties` (fallback):**
  If `android/key.properties` or the referenced keystore file does not exist or is incomplete, Gradle cleanly falls back to **debug signing** without crashing so local and CI release builds succeed.

### Build Commands & Exact Output Paths

**Universal Release APK:**
```bash
flutter build apk --release
```
- **Output:** `build/app/outputs/flutter-apk/app-release.apk`

**Split-per-ABI Release APKs (smaller downloads for distribution):**
```bash
flutter build apk --release --split-per-abi
```
- **Outputs:**
  - `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
  - `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
  - `build/app/outputs/flutter-apk/app-x86_64-release.apk`

**Android App Bundle (Google Play):**
```bash
flutter build appbundle --release
```
- **Output:** `build/app/outputs/bundle/release/app-release.aab`

---

## 3. Windows Release Build (x64 Executable & Installer)

### Prerequisites
- Windows 10/11 (x64)
- **Windows Developer Mode enabled** (`start ms-settings:developers`) — required by Flutter on Windows for plugin symlinks
- Visual Studio with **Desktop development with C++** workload (MSVC + Windows SDK + CMake)
- Flutter Windows desktop support (`flutter config --enable-windows-desktop`)

### Build Commands & Exact Output Paths

**Windows Release Bundle & Executable:**
```powershell
flutter build windows --release
```
- **Primary Executable:** `build/windows/x64/runner/Release/hitech.exe`
- **Distributable Bundle Directory:** `build/windows/x64/runner/Release/`  
  *(Ship the entire `Release/` folder together — it contains `hitech.exe`, `flutter_windows.dll`, plugin DLLs, and `data/`.)*

**Optional Standalone Installer (Inno Setup):**
If [Inno Setup](https://jrsoftware.org/isinfo.php) (`iscc`) is installed, package the `Release/` bundle into a Windows installer using `windows/installer/hitech_installer.iss`:
```powershell
iscc windows/installer/hitech_installer.iss
```
- **Output:** `build/windows/installer/HiTech_Setup_v1.0.0.exe`

---

## 4. Web Release Build (Reference)

```bash
flutter build web --release
```
- **Output Directory:** `build/web/`

---

## 5. Security Checklist Before Distributing

Confirm no untracked secrets, keystores, or `.env` files exist in the repository before tagging or publishing:

```bash
git status
```
Ensure `android/key.properties`, `*.jks`, `*.keystore`, `.env`, and `backend/.env` never appear as tracked or staged files. See `docs/CI_SECRETS.md` for GitHub Actions secret names used by `.github/workflows/release.yml`.
