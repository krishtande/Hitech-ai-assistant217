import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Interactive management console for AI Intelligence, Backend Proxy,
/// Memory usage permissions, Quota guards, and Data Sovereignty.
class AiProviderCard extends ConsumerStatefulWidget {
  const AiProviderCard({super.key});

  @override
  ConsumerState<AiProviderCard> createState() => _AiProviderCardState();
}

class _AiProviderCardState extends ConsumerState<AiProviderCard> {
  final TextEditingController _backendUrlController = TextEditingController();
  final TextEditingController _geminiKeyController = TextEditingController();
  bool _isTesting = false;
  String? _testResult;
  bool? _testSuccess;
  int? _testLatency;
  String? _backendUrlError;
  String? _backendUrlSaveMessage;
  bool _hasLocalUrlEdit = false;

  bool _obscureKey = true;
  bool _isSavingKey = false;
  String? _keySaveMessage;
  bool? _keySaveSuccess;
  bool _hasActiveKey = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsControllerProvider);
    _backendUrlController.text = settings.backendUrlOverride;
    _probeKeyStatus();
  }

  @override
  void dispose() {
    _backendUrlController.dispose();
    _geminiKeyController.dispose();
    super.dispose();
  }

  Future<void> _probeKeyStatus() async {
    // 1. Check local settings state & secure key vault
    final settings = ref.read(settingsControllerProvider);
    if (settings.geminiApiKey.trim().isNotEmpty) {
      if (mounted) setState(() => _hasActiveKey = true);
      return;
    }
    try {
      final keyVault = ref.read(apiKeyVaultServiceProvider);
      final hasLocal = await keyVault.hasApiKey(AiProviderType.gemini);
      if (hasLocal && mounted) {
        setState(() => _hasActiveKey = true);
        return;
      }
    } catch (_) {}

    // 2. Also probe backend if available
    final url = _effectiveBackendUrl();
    if (url.isEmpty) return;
    try {
      final res = await http.get(Uri.parse('$url/v1/settings/key-status')).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() {
          _hasActiveKey = data['has_key'] == true;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveGeminiApiKey() async {
    final key = _geminiKeyController.text.trim();
    if (key.isEmpty) return;

    final url = _effectiveBackendUrl();
    setState(() {
      _isSavingKey = true;
      _keySaveMessage = null;
      _keySaveSuccess = null;
    });

    // 1. Always persist locally in AES-256-GCM encrypted key vault (never plaintext prefs)
    try {
      await ref.read(settingsControllerProvider.notifier).setGeminiApiKey(key);
    } catch (e) {
      debugPrint('[AiProviderCard] Local key persist error: ${redactSecrets('$e')}');
    }

    // 2. Sync to backend proxy only over HTTPS or loopback with Bearer token auth
    bool backendSynced = false;
    bool skippedInsecureTransport = false;
    if (url.isNotEmpty) {
      if (!AppBackendConfig.isSecureForSecrets(url)) {
        skippedInsecureTransport = true;
      } else {
        try {
          final authRes = await http.post(
            Uri.parse('$url/v1/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({}),
          ).timeout(const Duration(seconds: 4));

          if (authRes.statusCode == 200) {
            final authData = jsonDecode(authRes.body) as Map<String, dynamic>;
            final token = (authData['token'] as String?) ?? '';
            if (token.isNotEmpty) {
              final res = await http.post(
                Uri.parse('$url/v1/settings/gemini-key'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $token',
                },
                body: jsonEncode({'api_key': key}),
              ).timeout(const Duration(seconds: 5));
              backendSynced = res.statusCode == 200;
            }
          }
        } catch (_) {
          backendSynced = false;
        }
      }
    }

    if (mounted) {
      setState(() {
        _isSavingKey = false;
        _keySaveSuccess = true;
        _hasActiveKey = true;
        _keySaveMessage = backendSynced
            ? '✅ Gemini API Key encrypted locally & synced with backend proxy!'
            : skippedInsecureTransport
                ? '✅ Gemini API Key encrypted locally! (Skipped remote HTTP sync — use HTTPS for remote backend.)'
                : '✅ Gemini API Key activated & encrypted locally!';
      });
      _geminiKeyController.clear();
    }
  }

  String _effectiveBackendUrl() {
    final typed = _backendUrlController.text.trim();
    if (typed.isNotEmpty) {
      return AppBackendConfig.normalizeAndValidateUrl(typed) ?? '';
    }
    return ref.read(settingsControllerProvider).backendUrl;
  }

  Future<bool> _saveBackendUrl([String? rawValue]) async {
    final raw = (rawValue ?? _backendUrlController.text).trim();
    final err = await ref.read(settingsControllerProvider.notifier).setBackendUrl(raw);
    if (!mounted) return err == null;
    if (err != null) {
      setState(() {
        _backendUrlError = err;
        _backendUrlSaveMessage = null;
      });
      return false;
    }

    _hasLocalUrlEdit = false;
    final updated = ref.read(settingsControllerProvider);
    _backendUrlController.text = updated.backendUrlOverride;
    setState(() {
      _backendUrlError = null;
      _backendUrlSaveMessage = updated.backendUrlOverride.isEmpty
          ? (updated.backendUrl.isEmpty
              ? 'Override cleared — Offline/Demo mode active.'
              : 'Override cleared — using default (${updated.backendUrl}).')
          : 'Saved Backend URL override: ${updated.backendUrlOverride}';
    });
    await ref.read(backendHealthProvider.notifier).checkHealth(
          overrideUrl: updated.backendUrl,
        );
    return true;
  }

  Future<void> _runConnectionProbe() async {
    final typed = _backendUrlController.text.trim();
    if (typed.isNotEmpty) {
      final validationError = AppBackendConfig.validateOverrideInput(typed);
      if (validationError != null) {
        setState(() {
          _backendUrlError = validationError;
          _testSuccess = false;
          _testResult = validationError;
        });
        return;
      }
    }

    final url = _effectiveBackendUrl();
    if (url.isEmpty) {
      setState(() {
        _isTesting = false;
        _testSuccess = false;
        _testLatency = 0;
        _testResult = 'No backend URL configured — using Offline/Demo mode.';
      });
      return;
    }

    if (ref.read(connectivityProvider).isOffline) {
      setState(() {
        _isTesting = false;
        _testSuccess = false;
        _testLatency = 0;
        _testResult = 'Offline Mode — Live connection probe requires internet access.';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = null;
      _testSuccess = null;
      _testLatency = null;
    });

    final stopwatch = Stopwatch()..start();
    try {
      final response = await http.get(Uri.parse('$url/health')).timeout(
        const Duration(seconds: 6),
      );
      stopwatch.stop();

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final provider = data['provider'] ?? 'unknown';
        final model = data['chat_model'] ?? 'default';

        if (mounted) {
          setState(() {
            _isTesting = false;
            _testSuccess = true;
            _testLatency = stopwatch.elapsedMilliseconds;
            _testResult = 'Online ($provider: $model) • ${_testLatency}ms latency';
          });
          if (_backendUrlController.text.trim().isNotEmpty) {
            await _saveBackendUrl(_backendUrlController.text);
          } else {
            await ref.read(backendHealthProvider.notifier).checkHealth(
                  overrideUrl: url,
                );
          }
          _probeKeyStatus();
        }
      } else {
        if (mounted) {
          setState(() {
            _isTesting = false;
            _testSuccess = false;
            _testLatency = stopwatch.elapsedMilliseconds;
            _testResult = 'Server returned HTTP ${response.statusCode}';
          });
        }
      }
    } catch (e) {
      stopwatch.stop();
      if (mounted) {
        setState(() {
          _isTesting = false;
          _testSuccess = false;
          _testLatency = stopwatch.elapsedMilliseconds;
          _testResult = 'Connection failed: Cannot reach proxy at $url';
        });
      }
    }
  }

  void _showWhatLeavesYourDeviceDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
        ),
        title: Row(
          children: [
            Icon(Icons.shield_outlined, color: goldColor, size: 24.0),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'What Leaves Your Device?',
              style: GoogleFonts.playfairDisplay(
                fontWeight: FontWeight.w700,
                fontSize: 18.0,
                color: textColor,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'HiTech strictly enforces local-first privacy boundaries. Here is how your data flows:',
                  style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                ),
                const SizedBox(height: AppSpacing.md),

                // Data Sent
                _buildInfoTile(
                  icon: Icons.cloud_upload_outlined,
                  color: Colors.amber,
                  title: 'Transmitted to Backend Proxy (Only during active chat):',
                  items: [
                    'User message prompt & conversation turns',
                    'Active style hint (e.g. "Friendly Advisor")',
                    'Selected Memory snippets (ONLY if memory toggle is ON)',
                    'Audio recordings (ONLY when server STT transcription is requested)',
                  ],
                  textColor: textColor,
                  subtextColor: subtextColor,
                ),
                const SizedBox(height: AppSpacing.md),

                // Data Kept Local
                _buildInfoTile(
                  icon: Icons.lock_outline_rounded,
                  color: AppColors.champagneGold,
                  title: 'Never Leaves Your Device (100% Local):',
                  items: [
                    'Private Vault conversations (Zero cloud transmission allowed)',
                    'Vault AES-256 encrypted documents & notes',
                    'Biometric data, PINs, and hardware encryption keys',
                    'Local SQLite Drift database files',
                    'Full historical memory archive',
                  ],
                  textColor: textColor,
                  subtextColor: subtextColor,
                ),
              ],
            ),
          ),
        ),
        actions: [
          GoldButton(
            text: 'Understood',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required Color color,
    required String title,
    required List<String> items,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18.0),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(fontSize: 13.0, fontWeight: FontWeight.w700, color: textColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(left: 24.0, top: 4.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Text(item, style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    final settings = ref.watch(settingsControllerProvider);
    final notifier = ref.read(settingsControllerProvider.notifier);

    ref.listen<String>(
      settingsControllerProvider.select((s) => s.backendUrlOverride),
      (prev, next) {
        if (!_hasLocalUrlEdit && next != _backendUrlController.text) {
          _backendUrlController.text = next;
        }
      },
    );

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(Icons.psychology_rounded, color: goldColor, size: 24.0),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'AI Brain & Intelligence Engine',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Select your intelligence engine. All API keys live securely inside the backend proxy environment.',
            style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 1. Brain Selector
          Text(
            'Active Assistant Brain:',
            style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w600, color: textColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: const Text('Cloud (Gemini Free)'),
                selected: settings.aiBrain == 'gemini',
                onSelected: (val) {
                  if (val) notifier.setAiBrain('gemini');
                },
                selectedColor: goldColor.withValues(alpha: 0.25),
              ),
              ChoiceChip(
                label: const Text('Local (Ollama)'),
                selected: settings.aiBrain == 'ollama',
                onSelected: (val) {
                  if (val) notifier.setAiBrain('ollama');
                },
                selectedColor: goldColor.withValues(alpha: 0.25),
              ),
              ChoiceChip(
                label: const Text('Mock (Offline Demo)'),
                selected: settings.aiBrain == 'mock' || settings.useMockAi,
                onSelected: (val) {
                  if (val) notifier.setAiBrain('mock');
                },
                selectedColor: goldColor.withValues(alpha: 0.25),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 2. Backend Proxy Configuration (Optional Validated Override)
          Row(
            children: [
              Expanded(
                child: Text(
                  'Backend URL (Optional Override):',
                  style: GoogleFonts.inter(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: (settings.backendUrl.isNotEmpty ? Colors.green : Colors.amber)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6.0),
                ),
                child: Text(
                  settings.backendUrlOverride.isNotEmpty
                      ? 'CUSTOM'
                      : (settings.backendUrl.isNotEmpty ? 'DEFAULT' : 'OFFLINE/DEMO'),
                  style: GoogleFonts.inter(
                    fontSize: 10.0,
                    fontWeight: FontWeight.w700,
                    color: settings.backendUrl.isNotEmpty ? Colors.green : Colors.amber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            settings.backendUrl.isEmpty
                ? 'Active endpoint: Offline/Demo (leave blank or enter your FastAPI URL)'
                : 'Active endpoint: ${settings.backendUrl}',
            style: GoogleFonts.inter(fontSize: 11.5, color: subtextColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            key: const Key('backend_url_override_field'),
            controller: _backendUrlController,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: AppBackendConfig.defaultBackendUrl.isNotEmpty
                  ? 'Default: ${AppBackendConfig.defaultBackendUrl}'
                  : 'https://your-backend.onrender.com (optional)',
              errorText: _backendUrlError,
              isDense: true,
              prefixIcon: const Icon(Icons.dns_rounded, size: 18),
              border: OutlineInputBorder(
                borderRadius: AppRadius.mdBorderRadius,
                borderSide: BorderSide(
                  color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                ),
              ),
            ),
            onChanged: (_) {
              _hasLocalUrlEdit = true;
              if (_backendUrlError != null || _backendUrlSaveMessage != null) {
                setState(() {
                  _backendUrlError = null;
                  _backendUrlSaveMessage = null;
                });
              }
            },
            onSubmitted: (val) => _saveBackendUrl(val),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              GoldButton(
                key: const Key('save_backend_url_button'),
                text: 'Save URL',
                icon: Icons.check_rounded,
                onPressed: () => _saveBackendUrl(),
              ),
              if (settings.backendUrlOverride.isNotEmpty ||
                  _backendUrlController.text.trim().isNotEmpty)
                GhostButton(
                  key: const Key('reset_backend_url_button'),
                  text: 'Reset Override',
                  icon: Icons.restart_alt_rounded,
                  onPressed: () => _saveBackendUrl(''),
                ),
              GoldButton(
                text: _isTesting ? 'Testing...' : 'Test Connection',
                icon: Icons.wifi_tethering_rounded,
                onPressed: _isTesting ? null : _runConnectionProbe,
              ),
              GhostButton(
                key: const Key('ai_card_open_status_button'),
                text: 'Full AI Status',
                icon: Icons.monitor_heart_outlined,
                onPressed: () => GoRouter.maybeOf(context)?.go('/settings/ai-status'),
              ),
            ],
          ),
          if (_backendUrlSaveMessage != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _backendUrlSaveMessage!,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.green,
              ),
            ),
          ],

          // Test Feedback
          if (_testResult != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  _testSuccess == true ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                  size: 16.0,
                  color: _testSuccess == true ? Colors.green : Colors.amber,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    _testResult!,
                    style: GoogleFonts.firaCode(
                      fontSize: 11.5,
                      color: _testSuccess == true ? Colors.green : Colors.amber,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),

          // 2.1 Gemini API Key Configuration
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF16161E) : const Color(0xFFF7F7F9),
              borderRadius: AppRadius.mdBorderRadius,
              border: Border.all(
                color: _hasActiveKey ? Colors.green.withValues(alpha: 0.4) : goldColor.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _hasActiveKey ? Icons.check_circle_rounded : Icons.key_rounded,
                      color: _hasActiveKey ? Colors.green : goldColor,
                      size: 18.0,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Google Gemini API Key (100% Free)',
                        style: GoogleFonts.inter(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        color: _hasActiveKey ? Colors.green.withValues(alpha: 0.15) : Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6.0),
                      ),
                      child: Text(
                        _hasActiveKey ? 'ACTIVE' : 'LOCAL FALLBACK',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: _hasActiveKey ? Colors.green : Colors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Get your free key in 10 seconds at https://aistudio.google.com/ (no credit card required). '
                  'Enables real-time, high-accuracy answers to every question.',
                  style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _geminiKeyController,
                        obscureText: _obscureKey,
                        decoration: InputDecoration(
                          hintText: _hasActiveKey ? '•••••••••••••••••••• (Key Configured)' : 'Paste AIzaSy... API key here',
                          isDense: true,
                          prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureKey ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              size: 18,
                            ),
                            onPressed: () => setState(() => _obscureKey = !_obscureKey),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.mdBorderRadius,
                            borderSide: BorderSide(
                              color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    GoldButton(
                      text: _isSavingKey ? 'Saving...' : 'Save Key',
                      icon: Icons.save_rounded,
                      onPressed: _isSavingKey ? null : _saveGeminiApiKey,
                    ),
                  ],
                ),
                if (_keySaveMessage != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _keySaveMessage!,
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w600,
                      color: _keySaveSuccess == true ? Colors.green : Colors.redAccent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),

          // 3. Memory Toggle
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Let HiTech use my memories in replies',
                      style: GoogleFonts.inter(fontSize: 14.0, fontWeight: FontWeight.w600, color: textColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Injects top relevant preferences and context from local storage into prompts.',
                      style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Switch(
                value: settings.useMemoriesInReplies,
                activeThumbColor: goldColor,
                activeTrackColor: goldColor.withValues(alpha: 0.3),
                onChanged: (val) => notifier.setUseMemoriesInReplies(val),
              ),
            ],
          ),

          // 4. Usage Guard & Quota Cap
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Free Quota Guard',
                      style: GoogleFonts.inter(fontSize: 14.0, fontWeight: FontWeight.w600, color: textColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      settings.dailyMessageCap > 0
                          ? 'Limit: ${settings.dailyMessageCount} / ${settings.dailyMessageCap} sent today'
                          : 'Unlimited (${settings.dailyMessageCount} sent today)',
                      style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                    ),
                  ],
                ),
              ),
              DropdownButton<int>(
                value: settings.dailyMessageCap,
                dropdownColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('No Cap')),
                  DropdownMenuItem(value: 25, child: Text('25 / day')),
                  DropdownMenuItem(value: 50, child: Text('50 / day')),
                  DropdownMenuItem(value: 100, child: Text('100 / day')),
                ],
                onChanged: (val) {
                  if (val != null) notifier.setDailyMessageCap(val);
                },
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),

          // 5. Privacy Notice & Data Transparency Action
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.08),
              borderRadius: AppRadius.mdBorderRadius,
              border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 18.0),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Free Tier Data Transparency Notice',
                        style: GoogleFonts.inter(fontSize: 13.0, fontWeight: FontWeight.w700, color: textColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'On the free Gemini tier, Google may sample conversations to improve products. '
                  'Never transmit passwords, confidential credentials, or proprietary trade secrets. '
                  'Private Vault conversations are strictly restricted to local models or offline processing.',
                  style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                ),
                const SizedBox(height: AppSpacing.sm),
                GhostButton(
                  text: 'Inspect What Leaves Your Device',
                  icon: Icons.policy_outlined,
                  onPressed: () => _showWhatLeavesYourDeviceDialog(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
