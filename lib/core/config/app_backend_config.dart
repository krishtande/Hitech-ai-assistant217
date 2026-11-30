import 'package:flutter/foundation.dart';

/// Central backend endpoint resolver.
///
/// Adapts seamlessly between local development (`localhost:8000`),
/// single-port web serving (`:8000`), LAN mobile testing, and remote Cloud /
/// Cloudflare tunnel URLs without requiring manual reconfiguration.
class AppBackendConfig {
  AppBackendConfig._();

  /// Compile-time backend URL supplied via `--dart-define=BACKEND_URL=https://...`.
  static const String envBackendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: '',
  );

  static const String localFallbackUrl = 'http://localhost:8000';

  /// Test-only overrides for `--dart-define=BACKEND_URL` and debug/release checks.
  @visibleForTesting
  static String? debugEnvBackendUrlOverride;

  @visibleForTesting
  static bool? debugIsDebugModeOverride;

  @visibleForTesting
  static bool? debugIsWebOverride;

  @visibleForTesting
  static Uri? debugBaseUriOverride;

  static String get _envBackendUrl => debugEnvBackendUrlOverride ?? envBackendUrl;
  static bool get _isDebugMode => debugIsDebugModeOverride ?? kDebugMode;
  static bool get _isWeb => debugIsWebOverride ?? kIsWeb;
  static Uri get _baseUri => debugBaseUriOverride ?? Uri.base;

  /// Validates and normalizes an explicit backend URL (`http://` or `https://`).
  /// Returns `null` if the string is empty, malformed, has a non-HTTP scheme,
  /// contains whitespace/query/fragment, or lacks a valid host.
  static String? normalizeAndValidateUrl(String? rawUrl) {
    final trimmed = (rawUrl ?? '').trim();
    if (trimmed.isEmpty || RegExp(r'\s').hasMatch(trimmed)) {
      return null;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) {
      return null;
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return null;
    }

    if (uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }

    if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
      return null;
    }

    final stripped = _stripTrailingSlash(trimmed);
    return stripped.isEmpty ? null : stripped;
  }

  /// Validates optional Settings override input. Empty input is allowed because
  /// clearing the field resets to the build/default backend URL.
  static String? validateOverrideInput(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (normalizeAndValidateUrl(trimmed) == null) {
      return 'Enter a valid http:// or https:// URL (e.g. https://api.example.com)';
    }
    return null;
  }

  /// Normalized `--dart-define=BACKEND_URL` value, or `''` if unset or invalid.
  static String get configuredEnvBackendUrl =>
      normalizeAndValidateUrl(_envBackendUrl) ?? '';

  /// Determines the default backend origin for the active build & runtime:
  /// 1. Valid `--dart-define=BACKEND_URL` if provided.
  /// 2. In debug mode: same-origin `:8000` on Web, otherwise `http://localhost:8000`.
  /// 3. In release/profile mode without `BACKEND_URL`: same-origin only when
  ///    served directly from port `8000` (single-port FastAPI hosting); otherwise
  ///    `''` so the app enters local/demo fallback cleanly unless overridden.
  static String get defaultBackendUrl {
    final envUrl = configuredEnvBackendUrl;
    if (envUrl.isNotEmpty) {
      return envUrl;
    }

    if (_isWeb) {
      final base = _baseUri;
      if (base.host.isNotEmpty && base.port == 8000) {
        return _stripTrailingSlash(base.origin);
      }
    }

    if (_isDebugMode) {
      return localFallbackUrl;
    }

    return '';
  }

  /// Resolves an optional user override URL, falling back to [defaultBackendUrl]
  /// when empty or invalid. Also upgrades legacy stored `localhost:8000`
  /// defaults when a non-loopback build default (`BACKEND_URL`) is active.
  static String resolveEffectiveUrl(String? configuredUrl) {
    final valid = normalizeAndValidateUrl(configuredUrl);
    if (valid == null) {
      return defaultBackendUrl;
    }

    final buildDefault = defaultBackendUrl;
    if (_isWeb &&
        buildDefault.isNotEmpty &&
        buildDefault != localFallbackUrl &&
        (valid == 'http://localhost:8000' || valid == 'http://127.0.0.1:8000')) {
      return buildDefault;
    }

    return valid;
  }

  /// Resolves relative media/API URLs returned in chat markdown (such as
  /// `/api/image/generate?...`) using the active backend URL.
  static String resolveMediaUrl(String rawUrl, {String? backendUrl}) {
    final trimmed = rawUrl.trim();
    final activeBase = resolveEffectiveUrl(backendUrl);
    if (trimmed.startsWith('/')) {
      return activeBase.isNotEmpty ? '$activeBase$trimmed' : trimmed;
    }
    if (trimmed.startsWith('http://localhost:8000') &&
        activeBase.isNotEmpty &&
        activeBase != localFallbackUrl) {
      return trimmed.replaceFirst('http://localhost:8000', activeBase);
    }
    return trimmed;
  }

  static String _stripTrailingSlash(String url) {
    return url.replaceAll(RegExp(r'/+$'), '');
  }

  /// Returns true only when transmitting sensitive credentials over [rawUrl]
  /// is protected by HTTPS or stays strictly on loopback (`localhost`/`127.0.0.1`).
  static bool isSecureForSecrets(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https') return true;
    if (scheme == 'http') {
      final host = uri.host.toLowerCase();
      return host == 'localhost' || host == '127.0.0.1' || host == '::1';
    }
    return false;
  }
}

