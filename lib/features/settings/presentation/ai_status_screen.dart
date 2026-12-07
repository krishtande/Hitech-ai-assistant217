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
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Diagnostic screen displaying live AI key status, active models,
/// connection test controls, fallback chains, and links to free API keys.
class AiStatusScreen extends ConsumerStatefulWidget {
  final http.Client? httpClient;

  const AiStatusScreen({super.key, this.httpClient});

  @override
  ConsumerState<AiStatusScreen> createState() => _AiStatusScreenState();
}

class _AiStatusScreenState extends ConsumerState<AiStatusScreen> {
  static const List<String> _chatFallbackChain = [
    'gemini-3.8-flash (primary)',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
    'gemini-2.5-flash-lite (search & fallback)',
    'On-Device Offline AI',
  ];

  static const List<String> _defaultImageFallbackOrder = [
    'gemini',
    'cloudflare',
    'pollinations',
    'aihorde',
  ];

  bool _isLoading = false;
  String? _probeError;
  bool? _backendHasKey;
  String? _backendProvider;
  String? _backendChatModel;
  bool _hasLocalVaultKey = false;
  List<ImageProviderInfo> _imageProviders = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_refreshStatus);
  }

  Future<void> _refreshStatus({bool runHealthCheck = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _probeError = null;
    });

    final settings = ref.read(settingsControllerProvider);
    final url = AppBackendConfig.resolveEffectiveUrl(settings.backendUrlOverride);

    bool localVaultKey = settings.geminiApiKey.trim().isNotEmpty;
    if (!localVaultKey) {
      try {
        localVaultKey =
            await ref.read(apiKeyVaultServiceProvider).hasApiKey(AiProviderType.gemini);
      } catch (_) {}
    }

    if (runHealthCheck) {
      await ref.read(backendHealthProvider.notifier).checkHealth(overrideUrl: url);
    }

    bool? backendKey;
    String? backendProvider;
    String? backendChatModel;
    List<ImageProviderInfo> providers = const [];
    String? errorMsg;

    if (url.isNotEmpty) {
      final client = widget.httpClient ?? http.Client();
      final ownsClient = widget.httpClient == null;
      try {
        final keyRes = await client
            .get(Uri.parse('$url/v1/settings/key-status'))
            .timeout(const Duration(seconds: 4));
        if (keyRes.statusCode == 200) {
          final json = jsonDecode(keyRes.body) as Map<String, dynamic>;
          backendKey = json['has_key'] == true;
          backendProvider = json['provider']?.toString();
          backendChatModel = json['chat_model']?.toString();
        } else {
          errorMsg = 'Backend status check returned HTTP ${keyRes.statusCode}.';
        }

        final apiClient = ImageStudioApiClient(baseUrl: url, client: client);
        providers = await apiClient.getProviders();
      } catch (e) {
        errorMsg = 'Could not reach backend at $url. Using on-device fallback.';
      } finally {
        if (ownsClient) {
          client.close();
        }
      }
    } else {
      errorMsg = 'No backend URL configured. Using on-device fallback mode.';
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _probeError = errorMsg;
      _hasLocalVaultKey = localVaultKey;
      _backendHasKey = backendKey;
      _backendProvider = backendProvider;
      _backendChatModel = backendChatModel;
      _imageProviders = providers;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final settings = ref.watch(settingsControllerProvider);
    final health = ref.watch(backendHealthProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final isNarrow = MediaQuery.of(context).size.width < 600;

    final resolvedUrl = AppBackendConfig.resolveEffectiveUrl(settings.backendUrlOverride);
    final geminiKeyConfigured =
        _hasLocalVaultKey || (_backendHasKey ?? false) || (health.keyPresent ?? false);
    final activeModel = _backendChatModel?.trim().isNotEmpty == true
        ? _backendChatModel!
        : (health.activeChatModel?.trim().isNotEmpty == true
            ? health.activeChatModel!
            : 'gemini-3.8-flash');

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isNarrow ? AppSpacing.md : AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header card
                GlassCard(
                  padding: EdgeInsets.all(isNarrow ? AppSpacing.lg : AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          GhostButton(
                            key: const Key('ai_status_back_to_settings'),
                            text: 'Back to Settings',
                            icon: Icons.arrow_back_rounded,
                            height: 36.0,
                            onPressed: () => GoRouter.maybeOf(context)?.go('/settings'),
                          ),
                          GoldButton(
                            key: const Key('ai_status_test_connection'),
                            text: (_isLoading || health.isChecking)
                                ? 'Testing...'
                                : 'Test Connection',
                            icon: Icons.wifi_tethering_rounded,
                            height: 38.0,
                            onPressed: (_isLoading || health.isChecking)
                                ? null
                                : () => _refreshStatus(runHealthCheck: true),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'AI STATUS & DIAGNOSTICS',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: gold,
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        'HiTech AI Status',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: isNarrow ? 22.0 : 26.0,
                          fontWeight: FontWeight.w700,
                          color: appTheme.text,
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        'Check your API key state, active chat & image models, live connection test, and fallback order.',
                        style: GoogleFonts.inter(
                          fontSize: 13.0,
                          color: appTheme.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Loading Indicator
                if (_isLoading || health.isChecking) ...[
                  GlassCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18.0,
                          height: 18.0,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: gold,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            'Testing AI connection and checking available models...',
                            style: GoogleFonts.inter(
                              fontSize: 13.0,
                              color: appTheme.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Error / Offline Banner with Retry
                if (!_isLoading && (_probeError != null || health.isOfflineDemo)) ...[
                  GlassCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.cloud_off_rounded,
                              color: Colors.amber.shade700,
                              size: 20.0,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                _probeError ??
                                    health.message ??
                                    'Backend offline. Using local AI fallback.',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  color: appTheme.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        GhostButton(
                          key: const Key('ai_status_retry_button'),
                          text: 'Retry Check',
                          icon: Icons.refresh_rounded,
                          height: 34.0,
                          onPressed: () => _refreshStatus(runHealthCheck: true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Key & Connection Summary Card
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'KEY STATUS & ACTIVE MODEL',
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: gold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _StatusRow(
                        label: 'Gemini API Key',
                        value: geminiKeyConfigured ? 'Configured' : 'Not configured',
                        badgeColor: geminiKeyConfigured
                            ? const Color(0xFF10B981)
                            : Colors.amber.shade700,
                        appTheme: appTheme,
                      ),
                      const Divider(height: 18.0),
                      _StatusRow(
                        label: 'Backend Connection',
                        value: health.isOnline
                            ? (health.isDegraded ? 'Connected (Key Missing)' : 'Live Online')
                            : (health.isWaking ? 'Server is waking up...' : 'Offline / Local'),
                        badgeColor: health.isOnline && !health.isDegraded
                            ? const Color(0xFF10B981)
                            : (health.isOnline ? Colors.amber.shade700 : appTheme.error),
                        appTheme: appTheme,
                      ),
                      const Divider(height: 18.0),
                      _StatusRow(
                        label: 'Active Chat Model',
                        value: settings.useMockAi
                            ? 'On-Device Fallback'
                            : activeModel,
                        badgeColor: gold,
                        appTheme: appTheme,
                      ),
                      const Divider(height: 18.0),
                      _StatusRow(
                        label: 'Active Provider',
                        value: _backendProvider ?? settings.aiBrain.toUpperCase(),
                        badgeColor: gold,
                        appTheme: appTheme,
                      ),
                      const Divider(height: 18.0),
                      _StatusRow(
                        label: 'Backend Endpoint',
                        value: resolvedUrl.isEmpty ? 'None configured' : resolvedUrl,
                        badgeColor: resolvedUrl.isEmpty ? appTheme.mutedText : gold,
                        appTheme: appTheme,
                      ),
                      const Divider(height: 18.0),
                      _StatusRow(
                        label: 'Vault Privacy Mode',
                        value: 'Strictly Local Only (No Cloud)',
                        badgeColor: const Color(0xFF10B981),
                        appTheme: appTheme,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Fallback Chains Card
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FALLBACK CHAINS',
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: gold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Chat Model Order',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: appTheme.text,
                        ),
                      ),
                      const SizedBox(height: 8.0),
                      Wrap(
                        spacing: 8.0,
                        runSpacing: 8.0,
                        children: List.generate(_chatFallbackChain.length, (i) {
                          return _ChainChip(
                            order: i + 1,
                            label: _chatFallbackChain[i],
                            configured: i < _chatFallbackChain.length - 1
                                ? geminiKeyConfigured
                                : true,
                            gold: gold,
                            appTheme: appTheme,
                          );
                        }),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Image Generation Fallback Order',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: appTheme.text,
                        ),
                      ),
                      const SizedBox(height: 8.0),
                      if (_imageProviders.isEmpty)
                        Wrap(
                          spacing: 8.0,
                          runSpacing: 8.0,
                          children: List.generate(_defaultImageFallbackOrder.length, (i) {
                            final name = _defaultImageFallbackOrder[i];
                            return _ChainChip(
                              order: i + 1,
                              label: name == 'gemini'
                                  ? 'Gemini (gemini-3.1-flash-lite-image)'
                                  : name == 'cloudflare'
                                      ? 'Cloudflare (flux-1-schnell)'
                                      : name == 'pollinations'
                                          ? 'Pollinations'
                                          : 'AI Horde (last resort)',
                              configured: name == 'gemini' ? geminiKeyConfigured : false,
                              gold: gold,
                              appTheme: appTheme,
                            );
                          }),
                        )
                      else
                        Wrap(
                          spacing: 8.0,
                          runSpacing: 8.0,
                          children: List.generate(_imageProviders.length, (i) {
                            final p = _imageProviders[i];
                            return _ChainChip(
                              order: i + 1,
                              label: p.name,
                              configured: p.configured,
                              gold: gold,
                              appTheme: appTheme,
                            );
                          }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Free Keys & Links Card
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GET FREE API KEYS',
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: gold,
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      Text(
                        'All of these services offer free tiers you can add in Settings or backend/.env:',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: appTheme.mutedText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _FreeKeyTile(
                        title: 'Google AI Studio (Free Gemini API Key)',
                        subtitle: 'Powers Chat, Search Grounding, Title suggestions & Gemini Images',
                        url: 'https://aistudio.google.com/apikey',
                        gold: gold,
                        appTheme: appTheme,
                        onOpen: () => openExternalSignalUrl(
                          context,
                          'https://aistudio.google.com/apikey',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _FreeKeyTile(
                        title: 'Cloudflare Workers AI (Free 10,000 Neurons/day)',
                        subtitle: 'Powers Flux-1-Schnell fallback for Image Studio',
                        url: 'https://dash.cloudflare.com/',
                        gold: gold,
                        appTheme: appTheme,
                        onOpen: () => openExternalSignalUrl(
                          context,
                          'https://dash.cloudflare.com/',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _FreeKeyTile(
                        title: 'FRED Economic Data (Free API Key)',
                        subtitle: 'Attaches latest official CPI, NFP & Fed rates to Forex Calendar',
                        url: 'https://fred.stlouisfed.org/docs/api/api_key.html',
                        gold: gold,
                        appTheme: appTheme,
                        onOpen: () => openExternalSignalUrl(
                          context,
                          'https://fred.stlouisfed.org/docs/api/api_key.html',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final String value;
  final Color badgeColor;
  final AppThemeExtension appTheme;

  const _StatusRow({
    required this.label,
    required this.value,
    required this.badgeColor,
    required this.appTheme,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: 6.0,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13.0,
            fontWeight: FontWeight.w600,
            color: appTheme.text,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.14),
            borderRadius: AppRadius.pillBorderRadius,
            border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
          ),
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ),
        ],
      ),
    );
  }
}

class _ChainChip extends StatelessWidget {
  final int order;
  final String label;
  final bool configured;
  final Color gold;
  final AppThemeExtension appTheme;

  const _ChainChip({
    required this.order,
    required this.label,
    required this.configured,
    required this.gold,
    required this.appTheme,
  });

  @override
  Widget build(BuildContext context) {
    final accent = configured ? const Color(0xFF10B981) : appTheme.mutedText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: appTheme.surface,
        borderRadius: AppRadius.smBorderRadius,
        border: Border.all(
          color: configured ? gold.withValues(alpha: 0.4) : appTheme.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18.0,
            height: 18.0,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$order',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.0,
                fontWeight: FontWeight.w600,
                color: appTheme.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FreeKeyTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String url;
  final Color gold;
  final AppThemeExtension appTheme;
  final VoidCallback onOpen;

  const _FreeKeyTile({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.gold,
    required this.appTheme,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      borderRadius: AppRadius.mdBorderRadius,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: appTheme.surface,
          borderRadius: AppRadius.mdBorderRadius,
          border: Border.all(color: appTheme.border),
        ),
        child: Row(
          children: [
            Icon(Icons.vpn_key_outlined, color: gold, size: 18.0),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: appTheme.text,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: appTheme.mutedText,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    url,
                    style: GoogleFonts.firaCode(
                      fontSize: 11.0,
                      color: gold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8.0),
            Icon(Icons.open_in_new_rounded, size: 16.0, color: gold),
          ],
        ),
      ),
    );
  }
}
