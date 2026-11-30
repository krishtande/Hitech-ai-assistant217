/// Utility helpers for scrubbing API keys, bearer tokens, and query secrets
/// before writing diagnostics to console logs or user-visible error messages.
String redactSecrets(String raw) {
  if (raw.isEmpty) return raw;
  var masked = raw;
  masked = masked.replaceAll(
    RegExp(r'([?&](?:key|api_key|apikey|token)=)[^&\s]+', caseSensitive: false),
    r'$1[REDACTED]',
  );
  masked = masked.replaceAll(
    RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
    'Bearer [REDACTED]',
  );
  masked = masked.replaceAll(
    RegExp(r'\bAIza[0-9A-Za-z\-_]{12,}'),
    'AIza[REDACTED]',
  );
  masked = masked.replaceAll(
    RegExp(r'\bsk-[A-Za-z0-9\-_]{12,}'),
    'sk-[REDACTED]',
  );
  return masked;
}
