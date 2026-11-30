import 'package:flutter/foundation.dart';

/// Central backend endpoint resolver.
///
/// Adapts seamlessly between local development (`localhost:8000`),
/// single-port web serving (`:8000`), LAN mobile testing, and remote Cloud /
/// Cloudflare tunnel URLs without requiring manual reconfiguration.
class AppBackendConfig {
  AppBackendConfig._();

  static const String localFallbackUrl = 'http://localhost:8000';

  /// Determines the default backend origin for the active runtime platform.
  static String get defaultBackendUrl {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty) {
        final isLoopback = host == 'localhost' || host == '127.0.0.1';
        if (!isLoopback || Uri.base.port == 8000) {
          return _stripTrailingSlash(Uri.base.origin);
        }
      }
    }
    return localFallbackUrl;
  }

  /// Resolves a stored or configured backend URL, upgrading stale localhost
  /// defaults when the web app is opened over a remote or mobile origin.
  static String resolveEffectiveUrl(String? configuredUrl) {
    final trimmed = _stripTrailingSlash((configuredUrl ?? '').trim());
    if (trimmed.isEmpty) {
      return defaultBackendUrl;
    }

    if (kIsWeb &&
        (trimmed == 'http://localhost:8000' ||
            trimmed == 'http://127.0.0.1:8000') &&
        defaultBackendUrl != localFallbackUrl) {
      return defaultBackendUrl;
    }

    return trimmed;
  }

  /// Resolves relative media/API URLs returned in chat markdown (such as
  /// `/api/image/generate?...`) so images load on both local and cloud origins.
  static String resolveMediaUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('/')) {
      return '$defaultBackendUrl$trimmed';
    }
    if (trimmed.startsWith('http://localhost:8000') &&
        defaultBackendUrl != localFallbackUrl) {
      return trimmed.replaceFirst('http://localhost:8000', defaultBackendUrl);
    }
    return trimmed;
  }

  static String _stripTrailingSlash(String url) {
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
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

