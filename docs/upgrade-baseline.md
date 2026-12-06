# Upgrade Baseline (`upgrade/chat-forex-image`)

- **Date:** 2026-12-06
- **Branch:** `upgrade/chat-forex-image` (created from `main` at `943f782`)
- **App Code Changes:** None (documentation-only baseline step)
- **Toolchain Observed:** Flutter `3.47.7` (`stable`), Dart `3.13.5`, Python `3.12.10` (`backend/venv`), pytest `9.1.1`

---

## Summary Table

| Check | Command | Working Directory | Result | Notes |
| :--- | :--- | :--- | :--- | :--- |
| Dependencies | `flutter pub get` | Repo root | **PASS** | Resolved dependencies (`Got dependencies!`). Discontinued notice for `flutter_markdown 0.7.7+1`; 78 newer versions available. |
| Static Analysis | `flutter analyze` | Repo root | **PASS** | `No issues found! (ran in 79.9s)` |
| Flutter Tests | `flutter test -j 1 --timeout=30s` | Repo root | **PASS** | **214 / 214 passed** (10m11s test runner time / 11m12s wall duration; non-fatal debug log warnings on Drift multiple-DB instances in widget tests and Helvetica Unicode notice in PDF tests). |
| Backend Tests (inside `backend/`) | `.\venv\Scripts\python.exe -m pytest -v` | `backend/` | **FAIL (Collection Error)** | **0 collected, 5 collection errors in 15.35s**: `ModuleNotFoundError: No module named 'backend'` across all 5 test files when `cwd=backend/` without `PYTHONPATH=..`. |
| Backend Tests (repo root) | `.\backend\venv\Scripts\python.exe -m pytest backend/tests/ -v` | Repo root | **PASS** | **31 / 31 passed** in `56.96s`. |

---

## Detailed Breakdown

### 1. What Passed

- **`flutter pub get`**: Resolved cleanly (`exit code 0`).
- **`flutter analyze`**: Clean across `lib/` and `test/` with `No issues found!`.
- **`flutter test` (`214` passed, `0` failed)**:
  - All 25 test files ran cleanly sequentially (`-j 1 --timeout=30s`), including `test/ai_features_test.dart`, `test/ai_providers_test.dart`, `test/backend_config_and_health_test.dart`, `test/briefing_enhancements_test.dart`, `test/briefing_new_features_test.dart`, `test/briefing_test.dart`, `test/capture_test.dart`, `test/core_logic_coverage_test.dart`, `test/desktop_test.dart`, `test/documents_test.dart`, `test/features_polish_test.dart`, `test/forex_market_calendar_test.dart`, `test/image_studio_test.dart`, `test/memory_test.dart`, `test/polish_features_test.dart`, `test/proxy_ai_test.dart`, `test/screen_help_test.dart`, `test/settings_test.dart`, `test/signals_feed_test.dart`, `test/smart_tools_test.dart`, `test/theme_system_test.dart`, `test/vault_security_test.dart`, `test/vault_test.dart`, `test/widget_test.dart`, and `test/workflows_test.dart`.
- **`backend/tests/` from repository root (`31` passed, `0` failed in `56.96s`)**:
  - `backend/tests/test_backend.py`: **7 passed** (`test_health_endpoint`, `test_auth_register`, `test_unauthorized_access`, `test_chat_stream_mocked_gemini`, `test_429_upstream_backoff_handling`, `test_title_generation`, `test_security_jwt_and_gemini_key_endpoint`)
  - `backend/tests/test_image_service.py`: **7 passed** (`test_detect_language`, `test_clean_conversational_prompt`, `test_magic_prompt_expansion_subject_fidelity`, `test_intent_classification`, `test_mock_provider_watermark`, `test_router_fallback`, `test_fastapi_endpoints`)
  - `backend/tests/test_production_hardening.py`: **6 passed** (`test_cors_settings_comma_separated_and_no_wildcard`, `test_cors_middleware_rejects_disallowed_origin`, `test_per_ip_separate_ai_and_image_rate_limits`, `test_request_body_size_limits_and_pydantic_validation`, `test_missing_api_keys_safe_errors_no_crash`, `test_log_redaction_strips_secrets_and_query_prompts`)
  - `backend/tests/test_signals.py`: **4 passed** (`test_signals_feed_config_has_categories_and_valid_ttl`, `test_parse_rss_and_atom_classifies_impact_and_filters_unsafe_links`, `test_fetch_signals_deduplicates_caches_and_survives_partial_feed_failures`, `test_get_signals_endpoint_success_and_503_on_total_failure`)
  - `backend/tests/test_sovereign_intelligence.py`: **7 passed** (`test_sovereign_math_response`, `test_sovereign_percentage_response`, `test_sovereign_date_response`, `test_sovereign_hindi_guidance_response`, `test_sovereign_coding_response`, `test_sovereign_dynamic_topic_response`, `test_sovereign_knowledge_base`)

### 2. What Failed / Baseline Quirk Observed

- **Running `pytest` from inside `backend/` fails test collection (`5 errors`)**:
  - Every backend test module imports `from backend.* import ...` (e.g. `from backend.config import get_settings`), while `backend/` does not yet configure `pythonpath = ..` or a root `conftest.py` entry.
  - Affected modules when `cwd=backend/` without `PYTHONPATH=..`:
    - `tests/test_backend.py` (`ModuleNotFoundError: No module named 'backend'`)
    - `tests/test_image_service.py` (`ModuleNotFoundError: No module named 'backend'`)
    - `tests/test_production_hardening.py` (`ModuleNotFoundError: No module named 'backend'`)
    - `tests/test_signals.py` (`ModuleNotFoundError: No module named 'backend'`)
    - `tests/test_sovereign_intelligence.py` (`ModuleNotFoundError: No module named 'backend'`)
  - Workaround until addressed: run pytest from the repository root (`.\backend\venv\Scripts\python.exe -m pytest backend/tests/ -v`).

### 3. Non-Blocking Warnings Observed During Passing Runs

- `flutter pub get`: `flutter_markdown 0.7.7+1` is marked discontinued (`replaced by flutter_markdown_plus`).
- `flutter test`: Several widget tests log Drift debug warnings (`AppDatabase` instantiated multiple times) where `appDatabaseProvider` is not overridden, `dart_pdf` logs `Helvetica has no Unicode support`, and Windows desktop tests log `[DesktopService] launchAtStartup error: Unsupported operation: enable`.
