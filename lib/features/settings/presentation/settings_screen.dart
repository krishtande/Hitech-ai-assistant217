import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/theme/app_palette.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/features/security/presentation/widgets/security_pin_dialog.dart';
import 'package:hitech/features/security/state/app_lock_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/features/voice/services/voice_service.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';
import 'package:hitech/shared/widgets/section_header.dart';
import 'package:hitech/features/settings/presentation/widgets/ai_provider_card.dart';

final themeCategoryFilterProvider = StateProvider<String>((ref) => 'All');

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _showExportDialog(BuildContext context, WidgetRef ref) async {
    final jsonStr = await ref.read(settingsControllerProvider.notifier).exportDataAsJsonString();
    if (!context.mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
        ),
        insetPadding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620.0, maxHeight: 600.0),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Exported Data (JSON)',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 20.0,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Zero-knowledge compliance: Encrypted Private Vault conversations are excluded from plaintext export.',
                  style: GoogleFonts.inter(
                    fontSize: 12.0,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black45 : Colors.black12,
                      borderRadius: AppRadius.mdBorderRadius,
                      border: Border.all(
                        color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        jsonStr,
                        style: GoogleFonts.firaCode(
                          fontSize: 11.5,
                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    GhostButton(
                      text: 'Close',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    GoldButton(
                      text: 'Copy JSON',
                      icon: Icons.copy_rounded,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: jsonStr));
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Exported JSON copied to clipboard'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showClearHistoryDialog(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
        ),
        title: Text(
          'Clear Chat History?',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
          ),
        ),
        content: Text(
          'This will permanently delete all public conversations and messages. Encrypted Private Vault sessions will remain untouched.',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(settingsControllerProvider.notifier).clearChatHistory();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chat history cleared'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Clear All Chats'),
          ),
        ],
      ),
    );
  }

  void _showPurgeDataDialog(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final isConfirmed = textController.text.trim().toUpperCase() == 'DELETE';

          return AlertDialog(
            backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadius.lgBorderRadius,
              side: BorderSide(color: Color(0xFFC62828), width: 1.5),
            ),
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Color(0xFFC62828), size: 28.0),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Strict Data Purge',
                  style: GoogleFonts.playfairDisplay(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFC62828),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This action is irreversible. All conversations, cognitive memories, briefing tasks, workflows, and vault keys will be permanently destroyed.',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Type "DELETE" below to confirm purge:',
                  style: GoogleFonts.inter(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFC62828),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: textController,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'DELETE',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.smBorderRadius,
                      borderSide: BorderSide(color: Color(0xFFC62828)),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isConfirmed ? const Color(0xFFC62828) : Colors.grey,
                  foregroundColor: Colors.white,
                ),
                onPressed: isConfirmed
                    ? () async {
                        Navigator.of(ctx).pop();
                        await ref.read(settingsControllerProvider.notifier).purgeAllApplicationData();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('All local application data has been permanently purged.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    : null,
                child: const Text('Confirm Destruction'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showPrivacyPolicyDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(color: AppColors.champagneGold, width: 1.0),
        ),
        title: Row(
          children: [
            Icon(Icons.shield_rounded, color: goldColor, size: 24.0),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'On-Device Privacy',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18.0,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '1. Zero Cloud Transmission\n'
                  'All conversational history, personal knowledge graphs, cognitive memories, and daily agendas remain strictly in your device\'s local storage.\n\n'
                  '2. Military-Grade On-Device Vault\n'
                  'Confidential documents and sensitive chats are encrypted using AES-256-GCM authenticated encryption with PBKDF2 salted keys.\n\n'
                  '3. Complete Data Ownership\n'
                  'You may export your complete data corpus at any time in standard JSON format, or execute an irreversible instantaneous purge.\n\n'
                  '4. Zero Advertising & Zero Telemetry\n'
                  'HiTech does not include analytics SDKs, third-party trackers, behavioral telemetry, or remote crash reporters.',
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    height: 1.5,
                    color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          GoldButton(
            text: 'Acknowledged',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final themeCtrl = ref.read(themeControllerProvider.notifier);
    final settings = ref.watch(settingsControllerProvider);
    final notifier = ref.read(settingsControllerProvider.notifier);
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final goldColor = appTheme.primary;
    final textColor = appTheme.text;
    final subtextColor = appTheme.mutedText;
    final loc = AppLocalizations.of(context, settingCode: settings.language);

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final availW = outerConstraints.maxWidth.isFinite
            ? outerConstraints.maxWidth
            : MediaQuery.of(context).size.width;
        final outerPad = availW < 520 ? AppSpacing.md : AppSpacing.lg;
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: outerPad, vertical: AppSpacing.xl),
          child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: loc.tr('settings_title'),
                subtitle: loc.tr('settings_subtitle'),
              ),
              const SizedBox(height: AppSpacing.lg),

              // 0. Profile Name & AI Status Shortcut Card
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_outline_rounded, color: goldColor, size: 22.0),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                'Your HiTech Profile & AI Status',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        GoldButton(
                          key: const Key('open_ai_status_button'),
                          text: 'Open AI Status',
                          icon: Icons.monitor_heart_outlined,
                          onPressed: () {
                            final router = GoRouter.maybeOf(context);
                            router?.go('/settings/ai-status');
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Set your name so HiTech greets you by name on the dashboard, or inspect keys, models, and fallback routing in AI Status.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('settings_user_name_field'),
                      initialValue: settings.userName,
                      style: GoogleFonts.inter(fontSize: 13.5, color: textColor),
                      decoration: InputDecoration(
                        labelText: 'Your Name (Optional)',
                        hintText: 'e.g., Krish',
                        isDense: true,
                        prefixIcon: const Icon(Icons.badge_outlined, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.mdBorderRadius,
                          borderSide: BorderSide(
                            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                          ),
                        ),
                      ),
                      onChanged: (val) => notifier.setUserName(val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // 1. Theme & Aesthetic Atmosphere
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.palette_outlined, color: goldColor, size: 22.0),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                'Aesthetic Theme & Atmosphere',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        // Reset to default button
                        TextButton.icon(
                          onPressed: () {
                            themeCtrl.resetToDefaults();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Theme settings reset to Aurora Midnight defaults.'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          icon: Icon(Icons.restore_rounded, size: 16.0, color: appTheme.mutedText),
                          label: Text(
                            'Reset to default',
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w600,
                              color: appTheme.mutedText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Select from 16 color themes across 4 curated collections. Each theme adapts cleanly across Dark, Light, and System modes with WCAG AA contrast.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Mode Selector: Dark / Light / System
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'APPEARANCE MODE',
                          style: GoogleFonts.inter(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: goldColor,
                          ),
                        ),
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            _ChoicePill(
                              label: 'Dark',
                              isSelected: themeState.mode == ThemeMode.dark,
                              onTap: () => themeCtrl.setMode(ThemeMode.dark),
                            ),
                            _ChoicePill(
                              label: 'Light',
                              isSelected: themeState.mode == ThemeMode.light,
                              onTap: () => themeCtrl.setMode(ThemeMode.light),
                            ),
                            _ChoicePill(
                              label: 'System',
                              isSelected: themeState.mode == ThemeMode.system,
                              onTap: () => themeCtrl.setMode(ThemeMode.system),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Reduce Motion (60fps & Low-End Device Optimization)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.motion_photos_off_rounded, size: 17.0, color: goldColor),
                                  const SizedBox(width: 6.0),
                                  Expanded(
                                    child: Text(
                                      'Reduce Motion',
                                      style: GoogleFonts.inter(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'Disables heavy transitions, ambient orbs & chart animations for battery & low-end devices.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('reduce_motion_switch'),
                          value: settings.reduceMotion,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleReduceMotion(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Category Filter Tabs
                    Consumer(
                      builder: (context, ref, _) {
                        final selectedCategory = ref.watch(themeCategoryFilterProvider);
                        final categories = [
                          'All',
                          'Royal & Sovereign',
                          'Cyber & Neon',
                          'Nature & Oceanic',
                          'Cosmic & Radiant',
                        ];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AESTHETIC COLLECTIONS (16 THEMES)',
                              style: GoogleFonts.inter(
                                fontSize: 11.0,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                                color: goldColor,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              children: categories.map((cat) {
                                final isSelected = selectedCategory == cat;
                                final count = cat == 'All'
                                    ? AppThemeId.values.length
                                    : AppThemeId.values.where((t) => t.category == cat).length;
                                return ChoiceChip(
                                  label: Text('$cat ($count)'),
                                  selected: isSelected,
                                  selectedColor: goldColor.withValues(alpha: 0.18),
                                  backgroundColor: isDark ? const Color(0xFF141624) : const Color(0xFFF1F3F9),
                                  side: BorderSide(
                                    color: isSelected ? goldColor : appTheme.borderMuted,
                                    width: isSelected ? 1.5 : 1.0,
                                  ),
                                  labelStyle: GoogleFonts.inter(
                                    fontSize: 12.0,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected ? goldColor : subtextColor,
                                  ),
                                  onSelected: (_) {
                                    ref.read(themeCategoryFilterProvider.notifier).state = cat;
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Responsive 16-Theme Preview Grid
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final filteredThemes = selectedCategory == 'All'
                                    ? AppThemeId.values
                                    : AppThemeId.values.where((t) => t.category == selectedCategory).toList();

                                final isWide = constraints.maxWidth >= 640;
                                final crossAxisCount = isWide
                                    ? 3
                                    : (constraints.maxWidth >= 290 ? 2 : 1);
                                final itemWidth = (constraints.maxWidth - ((crossAxisCount - 1) * AppSpacing.md)) / crossAxisCount;

                                return Wrap(
                                  spacing: AppSpacing.md,
                                  runSpacing: AppSpacing.md,
                                  children: filteredThemes.map((themeId) {
                                    final palette = AppPalette.forTheme(
                                      themeId,
                                      themeState.mode == ThemeMode.light ? Brightness.light : Brightness.dark,
                                    );
                                    final isSelected = themeState.themeId == themeId;

                                    return SizedBox(
                                      width: itemWidth,
                                      child: _ThemePreviewCard(
                                        palette: palette,
                                        isSelected: isSelected,
                                        onTap: () => themeCtrl.setThemeId(themeId),
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Active Theme Live Token Spec Banner
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: appTheme.surfaceHigh,
                                borderRadius: AppRadius.mdBorderRadius,
                                border: Border.all(color: appTheme.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: appTheme.brandGradient,
                                      boxShadow: [
                                        BoxShadow(
                                          color: appTheme.primary.withValues(alpha: 0.4),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 18),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              'Active Theme: ${themeState.themeId.displayName}',
                                              style: GoogleFonts.inter(
                                                fontSize: 13.0,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: goldColor.withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                themeState.themeId.category,
                                                style: GoogleFonts.inter(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: goldColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          themeState.themeId.description,
                                          style: GoogleFonts.inter(fontSize: 11.5, color: subtextColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 14),
                                        const SizedBox(width: 4),
                                        Text(
                                          'WCAG AA',
                                          style: GoogleFonts.firaCode(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF10B981),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // Accent intensity slider (subtle -> vivid)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ACCENT INTENSITY',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                  color: goldColor,
                                ),
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'Scales brand gradient vibrancy and glow aura radius (subtle ➔ vivid)',
                                style: GoogleFonts.inter(fontSize: 11.5, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text(
                          '${(themeState.accentIntensity * 100).toInt()}%',
                          style: GoogleFonts.firaCode(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: themeState.accentIntensity,
                      min: 0.8,
                      max: 1.2,
                      divisions: 8,
                      activeColor: goldColor,
                      inactiveColor: isDark ? Colors.white12 : Colors.black12,
                      onChanged: (val) => themeCtrl.setAccentIntensity(val),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: appTheme.border, height: 1),
                    const SizedBox(height: AppSpacing.md),

                    // Toggle: Persona Tint
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Persona Accent Tinting',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'When enabled, assistant styles blend their signature hue into the voice orb.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          value: themeState.personaTint,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.35),
                          onChanged: (val) => themeCtrl.setPersonaTint(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: appTheme.border, height: 1),
                    const SizedBox(height: AppSpacing.md),

                    // Toggle: Atmospheric Living Glow
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ambient Background Glow',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Living radial luminance that gently pulses behind surfaces using the active theme palette.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          value: settings.ambientGlowEnabled,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.35),
                          onChanged: (val) => notifier.toggleAmbientGlow(val),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // Desktop & System Integration
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.desktop_windows_outlined, color: goldColor, size: 22.0),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Desktop & System Integration',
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
                      'System tray residency, automatic boot startup, and global hotkey consultation.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // Close to Tray Toggle
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Close to System Tray',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Keeps HiTech resident in the system tray for instant global hotkey access.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          value: settings.closeToTray,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.setCloseToTray(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Launch at Startup
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Launch at System Startup',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Automatically boots HiTech in the background upon user login.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          value: settings.launchAtStartup,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.setLaunchAtStartup(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Global Hotkey Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Quick Ask Sentinel Shortcut',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Summon floating on-device intelligence from any native application.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black45 : Colors.black12,
                            borderRadius: AppRadius.smBorderRadius,
                            border: Border.all(
                              color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                            ),
                          ),
                          child: Text(
                            settings.quickAskHotkey,
                            style: GoogleFonts.firaCode(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w600,
                              color: goldColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 1B. Real AI Engine & Multi-Provider Integration (Phase 7)
              const AiProviderCard(),

              const SizedBox(height: AppSpacing.xl),

              // 2. Language & Localization
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.translate_rounded, color: goldColor, size: 22.0),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            loc.tr('settings_language_title'),
                            style: AppTheme.withDevanagariFallback(
                              GoogleFonts.playfairDisplay(
                                fontSize: 18.0,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      loc.tr('settings_language_subtitle'),
                      style: AppTheme.withDevanagariFallback(
                        GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'नमस्ते! HiTech हिन्दी (Noto Sans Devanagari) और Hinglish में तैयार है।',
                      style: GoogleFonts.notoSansDevanagari(
                        fontSize: 12.5,
                        color: goldColor.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _ChoicePill(
                          label: 'Auto (Hindi / Hinglish / EN)',
                          isSelected: settings.language == 'auto',
                          onTap: () => notifier.setLanguage('auto'),
                        ),
                        _ChoicePill(
                          label: 'English (UK / US)',
                          isSelected: settings.language == 'en',
                          onTap: () => notifier.setLanguage('en'),
                        ),
                        _ChoicePill(
                          label: 'हिन्दी (Hindi)',
                          isSelected: settings.language == 'hi',
                          onTap: () => notifier.setLanguage('hi'),
                        ),
                        _ChoicePill(
                          label: 'Hinglish (Natural Mix)',
                          isSelected: settings.language == 'hinglish',
                          onTap: () => notifier.setLanguage('hinglish'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 3. Voice & Speech Synthesis
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.record_voice_over_outlined, color: goldColor, size: 22.0),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            loc.tr('settings_voice_title'),
                            style: AppTheme.withDevanagariFallback(
                              GoogleFonts.playfairDisplay(
                                fontSize: 18.0,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Configure the speech profile for audio briefings and simulated verbal consultations.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'NEURAL VOICE PROFILE',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: goldColor,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _ChoicePill(
                          label: 'Aura (Velvet Female)',
                          isSelected: settings.selectedVoice == 'Aura',
                          onTap: () => notifier.setSelectedVoice('Aura'),
                        ),
                        _ChoicePill(
                          label: 'Orion (Clear Male)',
                          isSelected: settings.selectedVoice == 'Orion',
                          onTap: () => notifier.setSelectedVoice('Orion'),
                        ),
                        _ChoicePill(
                          label: 'Vesper (Neutral Resonant)',
                          isSelected: settings.selectedVoice == 'Vesper',
                          onTap: () => notifier.setSelectedVoice('Vesper'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'SPEECH CADENCE / RATE',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: goldColor,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [0.75, 1.0, 1.25, 1.5].map((rate) {
                        return _ChoicePill(
                          label: '${rate}x',
                          isSelected: settings.speechRate == rate,
                          onTap: () => notifier.setSpeechRate(rate),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GhostButton(
                      text: 'Test Voice Audio Sample',
                      icon: Icons.volume_up_rounded,
                      onPressed: () {
                        final locale = LanguageService.resolveSpeechLocale(
                          settingCode: settings.language,
                        );
                        final sampleLine = settings.language == 'hi'
                            ? 'नमस्ते, मैं हाईटेक हूँ। आपकी सहायता के लिए तैयार हूँ।'
                            : settings.language == 'hinglish'
                                ? 'Namaste! HiTech aapki madad ke liye ready hai.'
                                : 'Good morning! HiTech is ready to help.';
                        ref.read(voiceServiceProvider.notifier).speak(
                              sampleLine,
                              localeOverride: locale,
                              rateOverride: settings.speechRate,
                            );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Sample speech playing: [${settings.selectedVoice} @ ${settings.speechRate}x · $locale] - "$sampleLine"',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 4. Assistant Personas
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.psychology_outlined, color: goldColor, size: 22.0),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Assistant Style & Tone',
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
                      'Choose the baseline tone and response style for HiTech.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _PersonaCard(
                      title: 'Friendly Advisor',
                      badge: 'BALANCED & HELPFUL',
                      description:
                          'Warm, practical guidance with clear summaries and balanced analysis.',
                      isSelected: settings.selectedPersona == 'Friendly Advisor' ||
                          settings.selectedPersona == 'Executive Advisor',
                      onTap: () => notifier.setSelectedPersona('Friendly Advisor'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _PersonaCard(
                      title: 'Tech Strategist',
                      badge: 'ARCHITECTURAL & RIGOROUS',
                      description:
                          'Specializes in systems engineering, distributed architecture, and software tradeoffs. Code-first solutions with benchmarks.',
                      isSelected: settings.selectedPersona == 'Tech Strategist',
                      onTap: () => notifier.setSelectedPersona('Tech Strategist'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _PersonaCard(
                      title: 'Concise Helper',
                      badge: 'BULLET-DRIVEN & FAST',
                      description:
                          'Short answers with fast bullet points and clear checklists.',
                      isSelected: settings.selectedPersona == 'Concise Helper' ||
                          settings.selectedPersona == 'Concise Operator',
                      onTap: () => notifier.setSelectedPersona('Concise Helper'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 5. Workflows & Templates Link
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44.0,
                            height: 44.0,
                            decoration: BoxDecoration(
                              color: goldColor.withValues(alpha: 0.15),
                              borderRadius: AppRadius.mdBorderRadius,
                              border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                            ),
                            child: Icon(Icons.bolt_rounded, color: goldColor, size: 24.0),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'HITECH WORKFLOWS',
                                  style: GoogleFonts.inter(
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                    color: goldColor,
                                  ),
                                ),
                                Text(
                                  'Workflows & Ready Templates',
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: 17.0,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  'Use ready templates (Morning brief, Forex pre-market check, Interview prep) or custom routines.',
                                  style: GoogleFonts.inter(fontSize: 12.5, color: subtextColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    GoldButton(
                      text: 'Manage Workflows',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () => context.go('/workflows'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 6. Privacy & Data Security
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_outlined, color: goldColor, size: 22.0),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Privacy & Local Security',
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
                      'All intelligence is processed and retained strictly on-device. Zero cloud telemetry.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _SecurityControlsBlock(
                      goldColor: goldColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      borderColor: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'APP & VAULT AUTO-LOCK TIMEOUT',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: goldColor,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: const [
                        (sec: 0, label: 'Immediately'),
                        (sec: 30, label: '30 sec'),
                        (sec: 60, label: '1 min'),
                        (sec: 300, label: '5 min'),
                      ].map((opt) {
                        return _ChoicePill(
                          label: opt.label,
                          isSelected: settings.autoLockSeconds == opt.sec,
                          onTap: () => notifier.setAutoLockSeconds(opt.sec),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.md,
                      children: [
                        GhostButton(
                          text: 'Export Data (JSON)',
                          icon: Icons.download_rounded,
                          onPressed: () => _showExportDialog(context, ref),
                        ),
                        GhostButton(
                          text: 'Clear Chat History',
                          icon: Icons.cleaning_services_rounded,
                          onPressed: () => _showClearHistoryDialog(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // Crimson Danger Zone
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC62828).withValues(alpha: 0.08),
                        borderRadius: AppRadius.mdBorderRadius,
                        border: Border.all(color: const Color(0xFFC62828).withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.delete_forever_rounded, color: Color(0xFFC62828), size: 24.0),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DANGER ZONE: PURGE ALL LOCAL DATA',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                    color: const Color(0xFFC62828),
                                  ),
                                ),
                                Text(
                                  'Irreversibly delete all chats, cognitive memories, briefing tasks, and vault sessions.',
                                  style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFC62828),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppRadius.pillBorderRadius,
                              ),
                            ),
                            onPressed: () => _showPurgeDataDialog(context, ref),
                            child: const Text('Purge All'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 7. Developer & System Diagnostics
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.terminal_rounded, color: goldColor, size: 22.0),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Developer & System Diagnostics',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18.0,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Simulate AI Streaming Error',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Forces the next chat reply to throw a test error state in the UI.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('simulate_ai_error_switch'),
                          value: settings.simulateAiError,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleSimulateAiError(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Document Q&A Feature Flag (Phase 8 Module A)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: 4.0,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Document Q&A ("Ask your files")',
                                    style: GoogleFonts.inter(
                                      fontSize: 14.0,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                                    decoration: BoxDecoration(
                                      color: goldColor.withValues(alpha: 0.12),
                                      borderRadius: AppRadius.pillBorderRadius,
                                    ),
                                    child: Text(
                                      'LOCAL FIRST',
                                      style: GoogleFonts.inter(
                                        fontSize: 9.0,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: goldColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'On-device text extraction (PDF, DOCX, TXT, MD), local BM25 ranking, and source citation highlighting.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('enable_document_qa_switch'),
                          value: settings.enableDocumentQa,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleEnableDocumentQa(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // Allow cloud AI for documents Privacy Toggle (OFF by default)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Allow cloud AI for documents',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'OFF by default: keeps attached document contents strictly on-device (local BM25 or local Ollama) instead of sending excerpts to cloud models.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('allow_cloud_ai_for_documents_switch'),
                          value: settings.allowCloudAiForDocuments,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleAllowCloudAiForDocuments(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Smart Tools & Quick Commands Feature Switch (Module B)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.bolt_rounded, size: 16.0, color: goldColor),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      'Smart Tools & Quick Commands',
                                      style: GoogleFonts.inter(
                                        fontSize: 14.0,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'Instant zero-quota on-device math/units/dates/timers, executive prompt library, and publication-grade PDF/MD export.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('enable_smart_tools_switch'),
                          value: settings.enableSmartTools,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleEnableSmartTools(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Universal Capture & Smart Widgets Feature Switch (Module C)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.content_paste_go_rounded, size: 16.0, color: goldColor),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      'Universal Capture & Smart Widgets',
                                      style: GoogleFonts.inter(
                                        fontSize: 14.0,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'Instant clipboard / share-sheet capture, executive scratchpad, and homescreen smart widget state sync.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('enable_universal_capture_switch'),
                          value: settings.enableUniversalCapture,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleEnableUniversalCapture(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Screen-Aware Help (Desktop Vision) Toggle
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.screenshot_monitor_rounded, size: 16.0, color: goldColor),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      'Screen-Aware Help (Desktop Vision)',
                                      style: GoogleFonts.inter(
                                        fontSize: 14.0,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'Opt-in one-shot screen analysis with mandatory on-device redaction studio. Hard disabled in Private Vault.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Switch(
                          key: const Key('enable_screen_aware_help_switch'),
                          value: settings.enableScreenAwareHelp,
                          activeThumbColor: goldColor,
                          activeTrackColor: goldColor.withValues(alpha: 0.3),
                          onChanged: (val) => notifier.toggleEnableScreenAwareHelp(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Stress-Test Generator
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Generate 2,000 Stress-Test Messages',
                                style: GoogleFonts.inter(
                                  fontSize: 14.0,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Seeds a high-density conversation with 2,000 messages to verify 60fps ListView virtualization & zero memory leaks.',
                                style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        GoldButton(
                          text: 'Seed 2,000 Msgs',
                          icon: Icons.speed_rounded,
                          onPressed: () async {
                            final repo = ref.read(conversationRepositoryProvider);
                            final convId = await repo.generateStressTestMessages(count: 2000);
                            ref.read(conversationListControllerProvider.notifier).selectConversation(convId);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Successfully generated 2,000 messages in conversation "Stress Test Benchmark (2000 Msgs)"'),
                                  behavior: SnackBarBehavior.floating,
                                  duration: Duration(seconds: 3),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    // Telemetry pills
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _TelemetryBadge(label: 'BRAIN: ${settings.aiBrain.toUpperCase()}'),
                        const _TelemetryBadge(label: 'STORAGE: DRIFT SQLITE V2'),
                        const _TelemetryBadge(label: 'CRYPTO: AES-256-GCM + PBKDF2'),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 8. About HiTech
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const HMonogramLogo(size: 44.0, showGlow: true),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'HiTech',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Version 1.0.0 · HiTech Release',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: goldColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Local-first personal AI workspace designed for fast daily answers, live market calendars, cited document Q&A, image creation, and private encrypted notes.',
                      style: GoogleFonts.inter(fontSize: 13.0, color: subtextColor, height: 1.5),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Divider(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight, height: 1),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Text(
                          '© 2026 HiTech. All rights reserved.',
                          style: GoogleFonts.inter(fontSize: 11.5, color: subtextColor),
                        ),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            GhostButton(
                              key: const Key('replay_onboarding_button'),
                              text: 'Replay Onboarding',
                              icon: Icons.play_circle_outline_rounded,
                              onPressed: () async {
                                await notifier.resetOnboarding();
                                if (context.mounted) {
                                  GoRouter.maybeOf(context)?.go('/onboarding');
                                }
                              },
                            ),
                            GhostButton(
                              text: 'Licenses',
                              icon: Icons.gavel_rounded,
                              onPressed: () {
                                showLicensePage(
                                  context: context,
                                  applicationName: 'HiTech',
                                  applicationVersion: '1.0.0+1',
                                  applicationIcon: const Padding(
                                    padding: EdgeInsets.all(12.0),
                                    child: HMonogramLogo(size: 54.0, showGlow: false),
                                  ),
                                  applicationLegalese: '© 2026 HiTech.',
                                );
                              },
                            ),
                            GhostButton(
                              text: 'Privacy Policy',
                              icon: Icons.shield_outlined,
                              onPressed: () => _showPrivacyPolicyDialog(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChoicePill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.pillBorderRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 7.0),
        decoration: BoxDecoration(
          color: isSelected
              ? gold.withValues(alpha: isDark ? 0.20 : 0.15)
              : (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated),
          borderRadius: AppRadius.pillBorderRadius,
          border: Border.all(
            color: isSelected
                ? gold
                : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? gold : textColor,
          ),
        ),
      ),
    );
  }
}

class _PersonaCard extends StatelessWidget {
  final String title;
  final String badge;
  final String description;
  final bool isSelected;
  final VoidCallback onTap;

  const _PersonaCard({
    required this.title,
    required this.badge,
    required this.description,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdBorderRadius,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected
              ? gold.withValues(alpha: isDark ? 0.14 : 0.10)
              : Colors.transparent,
          borderRadius: AppRadius.mdBorderRadius,
          border: Border.all(
            color: isSelected
                ? gold
                : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 18.0,
              height: 18.0,
              margin: const EdgeInsets.only(top: 2.0, left: 4.0, right: AppSpacing.sm),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? gold : (isDark ? Colors.white30 : Colors.black26),
                  width: isSelected ? 5.0 : 1.5,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: 4.0,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                        decoration: BoxDecoration(
                          color: gold.withValues(alpha: 0.12),
                          borderRadius: AppRadius.pillBorderRadius,
                        ),
                        child: Text(
                          badge,
                          style: GoogleFonts.inter(
                            fontSize: 9.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: gold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    description,
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryBadge extends StatelessWidget {
  final String label;

  const _TelemetryBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.08),
        borderRadius: AppRadius.pillBorderRadius,
        border: Border.all(color: gold.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: GoogleFonts.firaCode(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: gold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  final AppPalette palette;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThemePreviewCard({
    required this.palette,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.normal,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: AppRadius.mdBorderRadius,
          border: Border.all(
            color: isSelected ? palette.primary : palette.border,
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: palette.glowColor.withValues(alpha: 0.35),
                    blurRadius: 18.0,
                    spreadRadius: 1.5,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Name & Selection Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    palette.themeId.displayName,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? palette.primary : palette.text,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: palette.primary,
                    size: 18.0,
                  ),
              ],
            ),
            const SizedBox(height: 2.0),
            Text(
              palette.themeId.category,
              style: GoogleFonts.inter(
                fontSize: 10.0,
                fontWeight: FontWeight.w600,
                color: palette.primary.withValues(alpha: 0.85),
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // Mini Mockup Frame
            Container(
              height: 72.0,
              width: double.infinity,
              padding: const EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                color: palette.bg,
                borderRadius: AppRadius.smBorderRadius,
                border: Border.all(color: palette.borderMuted),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 135deg Brand gradient strip
                  Container(
                    height: 4.0,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: palette.brandGradient,
                      borderRadius: AppRadius.pillBorderRadius,
                    ),
                  ),

                  // Mini Chat Bubble (User message preview)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.5),
                      decoration: BoxDecoration(
                        gradient: palette.subtleSurfaceGradient,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
                          bottomLeft: Radius.circular(8),
                          bottomRight: Radius.circular(2),
                        ),
                        border: Border.all(
                          color: palette.primary.withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 22.0,
                            height: 3.0,
                            decoration: BoxDecoration(
                              color: palette.text.withValues(alpha: 0.7),
                              borderRadius: AppRadius.pillBorderRadius,
                            ),
                          ),
                          const SizedBox(width: 4.0),
                          Container(
                            width: 12.0,
                            height: 3.0,
                            decoration: BoxDecoration(
                              color: palette.primary,
                              borderRadius: AppRadius.pillBorderRadius,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Mini Button Preview
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        height: 14.0,
                        width: 30.0,
                        decoration: BoxDecoration(
                          gradient: palette.brandGradient,
                          borderRadius: AppRadius.pillBorderRadius,
                          boxShadow: [
                            BoxShadow(
                              color: palette.glowColor.withValues(alpha: 0.35),
                              blurRadius: 4.0,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Container(
                            width: 16.0,
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: palette.brightness == Brightness.dark ? Colors.black : Colors.white,
                              borderRadius: AppRadius.pillBorderRadius,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4.0),
                      Flexible(
                        child: Text(
                          palette.isDark ? 'DARK' : 'LIGHT',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.firaCode(
                            fontSize: 8.0,
                            fontWeight: FontWeight.w700,
                            color: palette.mutedText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6.0),
            Text(
              palette.themeId.description,
              style: GoogleFonts.inter(
                fontSize: 10.5,
                color: palette.mutedText,
                height: 1.25,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _SecurityControlsBlock extends ConsumerWidget {
  final Color goldColor;
  final Color textColor;
  final Color subtextColor;
  final Color borderColor;

  const _SecurityControlsBlock({
    required this.goldColor,
    required this.textColor,
    required this.subtextColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final settingsNotifier = ref.read(settingsControllerProvider.notifier);
    final vaultState = ref.watch(vaultControllerProvider);
    final appLockState = ref.watch(appLockControllerProvider);
    final appLockNotifier = ref.read(appLockControllerProvider.notifier);

    final hasPin = vaultState.isPinConfigured || appLockState.isPinConfigured;
    final hasBiometricSensor = vaultState.canBiometrics || appLockState.canBiometrics;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: goldColor.withValues(alpha: 0.04),
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Biometric Unlock Toggle
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.fingerprint_rounded, size: 17.0, color: goldColor),
                        const SizedBox(width: 6.0),
                        Expanded(
                          child: Text(
                            'Biometric unlock',
                            style: GoogleFonts.inter(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      hasBiometricSensor
                          ? 'Fingerprint / Face unlock enabled for Vault & App Lock (PIN always kept as backup).'
                          : 'Biometrics unavailable on this device — PIN fallback activates automatically.',
                      style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Switch(
                key: const Key('biometric_unlock_switch'),
                value: settings.biometricUnlockEnabled,
                activeThumbColor: goldColor,
                activeTrackColor: goldColor.withValues(alpha: 0.3),
                onChanged: (val) => settingsNotifier.toggleBiometricUnlock(val),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: AppSpacing.md),

          // 2. App-Wide Security Lock Toggle
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.phonelink_lock_rounded, size: 17.0, color: goldColor),
                        const SizedBox(width: 6.0),
                        Expanded(
                          child: Text(
                            'App Security Lock (PIN / Biometrics)',
                            style: GoogleFonts.inter(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      'Automatically lock entire HiTech app when backgrounded or after inactivity.',
                      style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Switch(
                key: const Key('app_lock_enabled_switch'),
                value: settings.appLockEnabled,
                activeThumbColor: goldColor,
                activeTrackColor: goldColor.withValues(alpha: 0.3),
                onChanged: (val) async {
                  if (val && !hasPin) {
                    final created = await SecurityPinDialog.show(
                      context,
                      mode: PinDialogMode.setup,
                    );
                    if (created) {
                      await settingsNotifier.toggleAppLockEnabled(true);
                    }
                    return;
                  }
                  await settingsNotifier.toggleAppLockEnabled(val);
                },
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: AppSpacing.md),

          // 3. 4-6 Digit PIN Management
          Text(
            'PIN LOCK MANAGEMENT (4-6 DIGITS · SALTED SECURE HASH)',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: goldColor,
            ),
          ),
          const SizedBox(height: 8.0),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (!hasPin)
                GhostButton(
                  text: 'Set PIN',
                  icon: Icons.password_rounded,
                  onPressed: () => SecurityPinDialog.show(
                    context,
                    mode: PinDialogMode.setup,
                  ),
                )
              else ...[
                GhostButton(
                  text: 'Change PIN',
                  icon: Icons.edit_rounded,
                  onPressed: () => SecurityPinDialog.show(
                    context,
                    mode: PinDialogMode.change,
                  ),
                ),
                GhostButton(
                  text: 'Remove PIN',
                  icon: Icons.lock_open_rounded,
                  onPressed: () => SecurityPinDialog.show(
                    context,
                    mode: PinDialogMode.remove,
                  ),
                ),
                if (settings.appLockEnabled)
                  GhostButton(
                    text: 'Lock App Now',
                    icon: Icons.lock_rounded,
                    onPressed: () => appLockNotifier.lockApp(),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

