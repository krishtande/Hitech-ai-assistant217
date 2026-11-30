import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Test override so widget tests can intercept external URL launches deterministically.
@visibleForTesting
Future<bool> Function(Uri uri)? debugSignalLinkLauncherOverride;

/// Returns true strictly for safe external HTTP/HTTPS URLs.
bool isSafeHttpUrl(String? rawUrl) {
  final trimmed = (rawUrl ?? '').trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return false;
  final scheme = uri.scheme.toLowerCase();
  return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
}

/// Extracts a concise publisher host string (e.g. `bbci.co.uk`) for compact UI links.
String formatSignalUrlDomain(String? rawUrl) {
  if (!isSafeHttpUrl(rawUrl)) return '';
  final uri = Uri.parse(rawUrl!.trim());
  final host = uri.host.toLowerCase();
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// Opens a verified external article link, falling back gracefully to clipboard
/// copy with user feedback when running inside restricted sandboxes or tests.
Future<bool> openExternalSignalUrl(
  BuildContext context,
  String? rawUrl,
) async {
  final trimmed = (rawUrl ?? '').trim();
  if (!isSafeHttpUrl(trimmed)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Original source link is unavailable for this signal.'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
    return false;
  }

  final uri = Uri.parse(trimmed);
  bool launched = false;
  try {
    final launcher = debugSignalLinkLauncherOverride ??
        (Uri target) => launchUrl(target, mode: LaunchMode.externalApplication);
    launched = await launcher(uri);
  } catch (_) {
    launched = false;
  }

  if (!launched && context.mounted) {
    try {
      await Clipboard.setData(ClipboardData(text: trimmed));
    } catch (_) {}
    if (context.mounted) {
      final domain = formatSignalUrlDomain(trimmed);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Link copied to clipboard ($domain)'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
  return launched;
}
