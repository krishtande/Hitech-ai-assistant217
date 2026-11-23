# HiTech Sovereign Assistant: Go-Live Checklist

Use this checklist before distributing or deploying HiTech to production or client hardware.

---

## 1. Environment & Secrets Hygiene
- [ ] **No Hardcoded Keys**: Verified that zero API keys (`AIza...`, `sk-ant...`, `sk-proj...`) exist in git history, Dart files, assets, or logs.
- [ ] **`.env` File Safety**: Ensure `backend/.env` is listed in `.gitignore` and has file permissions set to `600`.
- [ ] **JWT Signing Secret**: `JWT_SECRET` in `backend/.env` changed from default placeholder to a strong random 256-bit secret.
- [ ] **Placeholder Verification**: `backend/.env.example` contains only placeholder values.

---

## 2. Backend Proxy Deployment
- [ ] **Python / Docker Environment**: Python 3.10+ or Docker running with dependencies installed from `backend/requirements.txt`.
- [ ] **Health Check Verification**: `curl http://localhost:8000/health` returns `200 OK` with active provider and model info.
- [ ] **CORS Restrictions**: `ALLOWED_ORIGINS` locked to trusted domains/ports in `backend/config.py`.
- [ ] **Payload Limits**: Max 1MB for chat JSON and 10MB for audio uploads enforced by middleware.
- [ ] **Zero Logging**: Confirmed logs contain only HTTP method, status, and duration (no message bodies or memories).

---

## 3. Privacy & Sovereign Vault Isolation
- [ ] **Vault Cloud Block**: Verified that Vault sessions strictly route to Local Ollama or offline mock engine, never to Google Gemini or external cloud proxies.
- [ ] **Free Tier Disclosure**: In-app disclosure visible in Settings under "Free Tier Data Transparency Notice".
- [ ] **Data Transparency Dialog**: "What Leaves Your Device" dialog renders accurately.
- [ ] **Legal Review**: User has reviewed `docs/PRIVACY_POLICY.md` with their legal counsel.

---

## 4. Voice, Memory & Quota Controls
- [ ] **Memory Injection Toggle**: "Let HiTech use my memories in replies" toggle correctly enables/disables memory snippets in outgoing prompts.
- [ ] **Daily Quota Cap**: Configurable limit (25, 50, 100, or unlimited) enforced and tracked across daily boundaries.
- [ ] **Voice Input / Output**: Voice Consultation dialog successfully transcribes audio and drives the living acoustic orb.
- [ ] **Developer Fallback**: Single switch in Settings > Developer plus `--dart-define=FORCE_MOCK_AI=true` immediately reverts app to 100% offline Mock engine.

---

## 5. Build Verification
- [ ] `flutter analyze` reports 0 errors and 0 warnings.
- [ ] `flutter test` reports 100% test pass rate across all suites.
- [ ] Release builds compile cleanly:
  * Web: `flutter build web --release`
  * Windows: `flutter build windows --release` (or platform equivalent)
