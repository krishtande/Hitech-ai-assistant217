# GitHub Actions CI/CD Secrets & Production Signing Configuration

**Project**: HiTech Luxury Cross-Platform AI Assistant  
**Repository Settings Path**: `Settings` > `Secrets and variables` > `Actions` > `Repository secrets`  
**Security Policy**: Zero plaintext secrets or private keystores in version control.

---

## 1. Android Release Signing Secrets (Optional for CI APK Signing)

If you wish for GitHub Actions to produce signed Google Play / production release APKs and App Bundles:

| Secret Name | Description | Example / Format |
| :--- | :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded string of your `hitech_release.jks` keystore file | `base64 -w 0 hitech_release.jks` or `[Convert]::ToBase64String([IO.File]::ReadAllBytes('hitech_release.jks'))` |
| `ANDROID_KEY_ALIAS` | Alias name of the release key inside the keystore | `hitech_release_key` |
| `ANDROID_KEY_PASSWORD` | Password for the key alias | `****************` |
| `ANDROID_STORE_PASSWORD` | Master password for the keystore file | `****************` |

> [!NOTE]
> If these secrets are not configured in your GitHub repository, the GitHub Actions release workflow automatically falls back to generating a debug-signed build so the pipeline never breaks.

---

## 2. Apple iOS / macOS Code Signing (Optional for App Store / Notarization)

For automated iOS IPA and macOS notarization:

| Secret Name | Description | Example / Format |
| :--- | :--- | :--- |
| `APPLE_CERTIFICATE_BASE64` | Base64-encoded Apple Distribution `.p12` certificate | Base64 string |
| `APPLE_CERTIFICATE_PASSWORD` | Password protecting the `.p12` export | Plain text |
| `APPLE_PROVISIONING_PROFILE_BASE64` | Base64-encoded `.mobileprovision` or `.provisionprofile` | Base64 string |
| `APPLE_APP_STORE_CONNECT_KEY` | App Store Connect API Key (`.p8`) | Base64 or multiline string |
| `APPLE_API_KEY_ID` | 10-character Key ID from App Store Connect | `2X9R4HXF34` |
| `APPLE_API_ISSUER_ID` | Issuer UUID from App Store Connect | `57246542-96fe-1a63-e053-0824d011072a` |

---

## 3. Windows Authenticode Code Signing (Optional)

For automated Windows `.exe` and Inno Setup installer signing to prevent SmartScreen prompts:

| Secret Name | Description | Example / Format |
| :--- | :--- | :--- |
| `WINDOWS_CERTIFICATE_BASE64` | Base64-encoded `.pfx` code-signing certificate | Base64 string |
| `WINDOWS_CERTIFICATE_PASSWORD` | Password protecting the `.pfx` certificate | Plain text |

---

## 4. GitHub Token Authentication

The `GITHUB_TOKEN` secret is automatically provided by GitHub Actions runner environment with `contents: write` permissions to draft releases and upload distribution artifacts. No manual token creation is required.
