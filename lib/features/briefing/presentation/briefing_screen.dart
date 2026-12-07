import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/greeting_helper.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/presentation/widgets/agenda_timeline.dart';
import 'package:hitech/features/briefing/presentation/widgets/briefing_export_sheet.dart';
import 'package:hitech/features/briefing/presentation/widgets/briefing_loading_skeleton.dart';
import 'package:hitech/features/briefing/presentation/widgets/daily_ai_briefing_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/executive_summary_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/intelligence_signals_section.dart';
import 'package:hitech/features/briefing/presentation/widgets/macro_markets_strip.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_pulse_bento_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/notifications_panel.dart';
import 'package:hitech/features/briefing/presentation/widgets/pending_tasks_sheet.dart';
import 'package:hitech/features/briefing/presentation/widgets/priority_signals_bento_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/quick_actions_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/smart_widgets_sheet.dart';
import 'package:hitech/features/briefing/presentation/widgets/todays_meetings_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/briefing/state/calendar_meetings_controller.dart';
import 'package:hitech/features/briefing/state/notifications_controller.dart';
import 'package:hitech/features/markets/models/market_quote.dart';
import 'package:hitech/features/markets/presentation/widgets/market_detail_sheet.dart';
import 'package:hitech/features/markets/state/markets_controller.dart';
import 'package:hitech/features/chat/presentation/widgets/quick_ask_dialog.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/shared/widgets/floating_stats_capsule.dart';
import 'package:hitech/shared/widgets/geometric_clover_logo.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/staggered_entrance.dart';
import 'package:hitech/shared/widgets/wave_sparkline.dart';

/// Flagship Executive Intelligence Bento Dashboard.
/// Adapts dynamically to the active user theme, supports drag-reorderable & toggleable
/// smart widgets, voice morning digest, interactive signals & tasks, and pull-to-refresh.
class BriefingScreen extends ConsumerWidget {
  const BriefingScreen({super.key});

  ({bool isUnlocked, int count}) _safeVaultSnapshot(WidgetRef ref, {bool watch = true}) {
    try {
      final vs = watch
          ? ref.watch(vaultControllerProvider)
          : ref.read(vaultControllerProvider);
      return (isUnlocked: vs.isUnlocked, count: vs.conversations.length);
    } catch (_) {
      return (isUnlocked: false, count: 0);
    }
  }

  List<MacroMarketItem> _buildUnifiedMacroItems(
    MarketsState marketsState,
    List<MacroMarketItem> fallback,
  ) {
    const preferredOrder = [
      'BTC',
      'ETH',
      'SP500',
      'NASDAQ100',
      'XAUUSD',
      'WTI',
      'USDINR',
      'NIFTY50',
      'US10Y',
    ];
    final bySymbol = marketsState.quotesBySymbol;
    if (bySymbol.isNotEmpty) {
      final items = <MacroMarketItem>[];
      for (final sym in preferredOrder) {
        final q = bySymbol[sym];
        if (q != null) {
          items.add(
            MacroMarketItem(
              symbol: q.symbol,
              name: q.name,
              price: q.displayPrice,
              changePercent: q.formattedChangePercent,
              isPositive: q.changePercent >= 0,
              note: '${q.source} · ${q.effectiveState().badgeText(q.delayedMinutes)}',
            ),
          );
        }
      }
      if (items.isNotEmpty) return items;
      return bySymbol.values
          .take(8)
          .map(
            (q) => MacroMarketItem(
              symbol: q.symbol,
              name: q.name,
              price: q.displayPrice,
              changePercent: q.formattedChangePercent,
              isPositive: q.changePercent >= 0,
              note: '${q.source} · ${q.effectiveState().badgeText(q.delayedMinutes)}',
            ),
          )
          .toList();
    }
    return fallback;
  }

  void _consultAssistant(
    BuildContext context,
    WidgetRef ref,
    BriefingState state, {
    IntelligenceSignal? focusedSignal,
  }) {
    final digest = state.digest;
    final vault = _safeVaultSnapshot(ref, watch: false);
    final pendingTasks = state.tasks.where((t) => !t.isCompleted).toList();
    final marketsState = ref.read(marketsControllerProvider);
    final unifiedMarkets = _buildUnifiedMacroItems(
      marketsState,
      digest?.markets ?? const <MacroMarketItem>[],
    );
    final marketHighlight = unifiedMarkets.isNotEmpty
        ? unifiedMarkets
            .take(4)
            .map((m) => '${m.symbol}: ${m.price} (${m.changePercent})')
            .join(', ')
        : 'Live prices unavailable';

    final ctx = BriefingChatContext(
      headline: focusedSignal?.headline ?? 'HiTech Daily Brief',
      executiveSummary: digest?.executiveSummary ?? '',
      pendingTasksCount: pendingTasks.length,
      topPendingTasks: pendingTasks.take(5).map((t) => '${t.title} [${t.priority}]').toList(),
      activeSignals: (digest?.signals ?? [])
          .take(5)
          .map((s) => '${s.headline} (${s.impactLevel} Impact)')
          .toList(),
      pinnedSignals: (digest?.signals ?? [])
          .where((s) => state.pinnedSignalIds.contains(s.id))
          .map((s) => s.headline)
          .toList(),
      marketSnapshot: marketHighlight,
      vaultStatus: vault.isUnlocked
          ? 'Unlocked (${vault.count} confidential items)'
          : 'Encrypted & Locked (${vault.count} confidential items)',
      focusedSignalHeadline: focusedSignal?.headline,
      focusedSignalSummary: focusedSignal?.summary,
      attachedAt: DateTime.now(),
    );

    ref.read(activeBriefingContextProvider.notifier).state = ctx;
    try {
      ref.read(chatControllerProvider.notifier).newChat();
    } catch (_) {}
    context.go('/chat');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    if ((state.status == BriefingStatus.loading && state.digest == null) ||
        state.isManualRefreshing) {
      return const BriefingLoadingSkeleton();
    }

    if (state.status == BriefingStatus.error && state.digest == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480.0),
          child: GlassCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded, color: appTheme.error, size: 36.0),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Synthesis Disrupted',
                  style: GoogleFonts.inter(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    color: appTheme.text,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  state.errorMessage ?? 'Unable to connect to intelligence engine.',
                  style: GoogleFonts.inter(fontSize: 13.0, color: appTheme.mutedText),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                GoldButton(
                  text: 'Retry Synthesis',
                  icon: Icons.refresh_rounded,
                  onPressed: () => notifier.refreshBriefing(userInitiated: true),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final digest = state.digest!;
    final visibleWidgets = state.widgetConfigs.where((w) => w.isVisible).toList();

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final availW = outerConstraints.maxWidth.isFinite
            ? outerConstraints.maxWidth
            : MediaQuery.of(context).size.width;
        final isCompactScreen = availW < 680;
        final horizontalPad = isCompactScreen ? 14.0 : 28.0;

        return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
      ),
      child: RefreshIndicator(
        onRefresh: () => notifier.refreshBriefing(userInitiated: true),
        color: appTheme.primary,
        backgroundColor: appTheme.surfaceHigh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(horizontalPad, 20.0, horizontalPad, 48.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1380.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopHeader(context, ref, state, notifier, unreadCount, appTheme),
                  const SizedBox(height: 22.0),

                  if (visibleWidgets.isEmpty)
                    _buildAllHiddenCard(context, notifier, appTheme)
                  else
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: visibleWidgets.length,
                      onReorderItem: (oldIndex, newIndex) => notifier.reorderVisibleWidgets(
                        oldIndex,
                        newIndex,
                        indexAlreadyAdjusted: true,
                      ),
                      proxyDecorator: (child, index, animation) => Material(
                        color: Colors.transparent,
                        elevation: 6.0,
                        child: child,
                      ),
                      itemBuilder: (context, idx) {
                        final cfg = visibleWidgets[idx];
                        return Container(
                          key: ValueKey('smart-widget-${cfg.id.name}'),
                          margin: const EdgeInsets.only(bottom: 14.0),
                          child: StaggeredEntrance(
                            index: idx,
                            child: _wrapSmartWidgetCard(
                              context: context,
                              index: idx,
                              config: cfg,
                              appTheme: appTheme,
                              onHide: () => notifier.toggleWidgetVisibility(cfg.id),
                              child: _buildWidgetBody(
                                context,
                                ref,
                                cfg.id,
                                digest,
                                state,
                                notifier,
                                appTheme,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildTopHeader(
    BuildContext context,
    WidgetRef ref,
    BriefingState state,
    BriefingController notifier,
    int unreadCount,
    AppThemeExtension appTheme,
  ) {
    return LayoutBuilder(
      builder: (context, headerConstraints) {
        final availW = headerConstraints.maxWidth.isFinite
            ? headerConstraints.maxWidth
            : MediaQuery.of(context).size.width;
        final compact = availW < 860;
        final badgeFg = appTheme.primary.computeLuminance() > 0.45
            ? const Color(0xFF0A0A0C)
            : Colors.white;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HiTech Dashboard',
          style: GoogleFonts.inter(
            fontSize: compact ? 22.0 : 26.0,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: appTheme.text,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          'Daily brief, live markets, signals & tasks',
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
            color: appTheme.mutedText,
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _headerPillButton(
          appTheme: appTheme,
          icon: Icons.bar_chart_rounded,
          label: 'Weekly Report',
          isPrimary: false,
          onTap: () => context.go('/briefing/weekly'),
        ),
        _headerPillButton(
          appTheme: appTheme,
          icon: Icons.picture_as_pdf_rounded,
          label: 'Export',
          isPrimary: true,
          onTap: () {
            final digest = state.digest;
            if (digest == null) return;
            final vault = _safeVaultSnapshot(ref, watch: false);
            final vaultSummary = vault.isUnlocked
                ? 'Private Vault is unlocked with ${vault.count} confidential items.'
                : 'Private Vault is encrypted & locked with ${vault.count} items.';
            BriefingExportSheet.showDaily(
              context,
              digest: digest,
              tasks: state.tasks,
              meetings: ref.read(calendarMeetingsProvider).meetings,
              vaultSummary: vaultSummary,
              pinnedSignalIds: state.pinnedSignalIds,
            );
          },
        ),
        _headerIconButton(
          appTheme: appTheme,
          icon: Icons.search_rounded,
          tooltip: 'Quick Ask AI (Ctrl+Space)',
          onTap: () => QuickAskDialog.show(context),
        ),
        _headerIconButton(
          appTheme: appTheme,
          icon: Icons.dashboard_customize_outlined,
          tooltip: 'Customize Smart Widgets',
          onTap: () => SmartWidgetsSheet.show(context),
        ),
        _headerIconButton(
          appTheme: appTheme,
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh Live Intelligence',
          isSpinning: state.status == BriefingStatus.refreshing,
          onTap: () => notifier.refreshBriefing(userInitiated: true),
        ),
        _headerIconButton(
          appTheme: appTheme,
          icon: Icons.notifications_none_rounded,
          tooltip: unreadCount > 0
              ? 'Intelligence Alerts ($unreadCount unread)'
              : 'Intelligence Alerts',
          badgeCount: unreadCount,
          onTap: () => NotificationsPanel.show(context),
        ),
        Container(
          width: 38.0,
          height: 38.0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: appTheme.brandGradient,
            border: Border.all(
              color: appTheme.border,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: appTheme.primary.withValues(alpha: 0.35),
                blurRadius: 10.0,
              ),
            ],
          ),
          child: Center(
            child: Icon(Icons.shield_outlined, color: badgeFg, size: 19.0),
          ),
        ),
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 12.0),
          actions,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: titleBlock),
        actions,
      ],
    );
      },
    );
  }

  Widget _headerPillButton({
    required AppThemeExtension appTheme,
    required IconData icon,
    required String label,
    required bool isPrimary,
    required VoidCallback onTap,
  }) {
    final fg = isPrimary
        ? (appTheme.primary.computeLuminance() > 0.45
            ? const Color(0xFF0A0A0C)
            : Colors.white)
        : appTheme.text;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11.0),
        child: Container(
          height: 38.0,
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          decoration: BoxDecoration(
            color: isPrimary ? appTheme.primary : appTheme.surfaceHigh,
            borderRadius: BorderRadius.circular(11.0),
            border: Border.all(
              color: isPrimary ? appTheme.primary : appTheme.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16.0, color: fg),
              const SizedBox(width: 6.0),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: fg,
                  fontSize: 12.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerIconButton({
    required AppThemeExtension appTheme,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    int badgeCount = 0,
    bool isSpinning = false,
  }) {
    final badgeFg = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14.0),
          child: Container(
            width: 38.0,
            height: 38.0,
            decoration: BoxDecoration(
              color: appTheme.surfaceHigh.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(color: appTheme.border, width: 1.0),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (isSpinning)
                  SizedBox(
                    width: 16.0,
                    height: 16.0,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.0,
                      valueColor: AlwaysStoppedAnimation<Color>(appTheme.primary),
                    ),
                  )
                else
                  Icon(icon, color: appTheme.mutedText, size: 19.0),
                if (badgeCount > 0)
                  Positioned(
                    top: 5.0,
                    right: 5.0,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.0),
                        decoration: BoxDecoration(
                          color: appTheme.primary,
                          borderRadius: BorderRadius.circular(9.0),
                        ),
                        child: Text(
                          badgeCount > 9 ? '9+' : '$badgeCount',
                          style: GoogleFonts.inter(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            color: badgeFg,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _wrapSmartWidgetCard({
    required BuildContext context,
    required int index,
    required BriefingWidgetConfig config,
    required AppThemeExtension appTheme,
    required VoidCallback onHide,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4.0, right: 4.0, bottom: 6.0),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Tooltip(
                  message: 'Drag to reorder widget',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 16.0,
                        color: appTheme.mutedText.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4.0),
              Flexible(
                child: Text(
                  config.title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10.0,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: appTheme.mutedText.withValues(alpha: 0.75),
                  ),
                ),
              ),
              const SizedBox(width: 6.0),
              Tooltip(
                message: 'Hide ${config.title}',
                child: InkWell(
                  onTap: onHide,
                  borderRadius: BorderRadius.circular(8.0),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                    child: Icon(
                      Icons.visibility_off_outlined,
                      size: 15.0,
                      color: appTheme.mutedText.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }

  Widget _buildWidgetBody(
    BuildContext context,
    WidgetRef ref,
    BriefingWidgetId id,
    BriefingDigest digest,
    BriefingState state,
    BriefingController notifier,
    AppThemeExtension appTheme,
  ) {
    final vault = _safeVaultSnapshot(ref);

    switch (id) {
      case BriefingWidgetId.commandOverview:
        return _buildBentoHeroCard(context, ref, digest, state, vault.isUnlocked, appTheme);

      case BriefingWidgetId.dailyAiBriefing:
        final vaultSummary = vault.isUnlocked
            ? 'Your encrypted Vault is unlocked with ${vault.count} confidential items.'
            : 'Your Private Vault is locked with ${vault.count} encrypted conversations.';
        final meetingsSummary = ref.watch(calendarMeetingsProvider).buildSpeechSummary();
        return DailyAiBriefingCard(
          digest: digest,
          tasks: state.tasks,
          pinnedSignalsCount: state.pinnedSignalIds.length,
          isVaultUnlocked: vault.isUnlocked,
          vaultConversationsCount: vault.count,
          isPlaying: state.isAudioPlaying,
          playbackRate: state.audioRate,
          onTogglePlay: () => notifier.toggleAudioPlayer(
            notifier.buildMorningSpeechText(
              vaultSummary: vaultSummary,
              meetingsSummary: meetingsSummary,
            ),
          ),
          onCycleSpeed: () => notifier.cycleAudioSpeed(),
          onTapTasks: () => PendingTasksSheet.show(context),
          onTapSignals: () => notifier.toggleShowPinnedOnly(),
          onTapVault: () => context.go('/vault'),
        );

      case BriefingWidgetId.todaysMeetings:
        return const TodaysMeetingsCard();

      case BriefingWidgetId.marketPulse:
        final marketsState = ref.watch(marketsControllerProvider);
        final marketsNotifier = ref.read(marketsControllerProvider.notifier);
        final unifiedMarkets = _buildUnifiedMacroItems(
          marketsState,
          digest.markets,
        );
        return MarketPulseBentoCard(
          markets: unifiedMarkets,
          isDemoData: marketsState.quotesBySymbol.isEmpty && digest.marketsUsingDemoData,
          errorMessage: unifiedMarkets.isEmpty
              ? (marketsState.error ?? 'Live prices unavailable')
              : null,
          onRetry: () {
            marketsNotifier.retry();
            notifier.refreshBriefing(userInitiated: true);
          },
        );

      case BriefingWidgetId.sovereignVault:
        return _buildSovereignVaultCard(
          context,
          vault.isUnlocked,
          vault.count,
          appTheme,
        );

      case BriefingWidgetId.prioritySignals:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PrioritySignalsBentoCard(
              signals: state.filteredSignals,
              pinnedIds: state.pinnedSignalIds,
              selectedImpact: state.selectedImpact,
              searchQuery: state.signalSearchQuery,
              showPinnedOnly: state.showPinnedOnly,
              isLoading: state.isSignalsLoading,
              isDemoData: state.signalsUsingDemoData,
              isFromOfflineCache: state.signalsFromOfflineCache,
              errorMessage: state.signalsErrorMessage,
              onRetry: () => notifier.refreshSignals(userInitiated: true),
              onSelectImpact: notifier.selectImpact,
              onSearchChanged: notifier.setSignalSearchQuery,
              onToggleShowPinned: notifier.toggleShowPinnedOnly,
              onTogglePin: notifier.togglePinSignal,
              onConsultSignal: (sig) =>
                  _consultAssistant(context, ref, state, focusedSignal: sig),
            ),
            const SizedBox(height: 20.0),
            IntelligenceSignalsSection(
              signals: digest.signals,
              selectedCategory: state.selectedCategory,
              onSelectCategory: notifier.selectCategory,
              pinnedIds: state.pinnedSignalIds,
              isLoading: state.isSignalsLoading,
              isDemoData: state.signalsUsingDemoData,
              isFromOfflineCache: state.signalsFromOfflineCache,
              errorMessage: state.signalsErrorMessage,
              onRetry: () => notifier.refreshSignals(userInitiated: true),
              onTogglePin: notifier.togglePinSignal,
              onConsultSignal: (sig) =>
                  _consultAssistant(context, ref, state, focusedSignal: sig),
            ),
          ],
        );

      case BriefingWidgetId.executiveSynthesis:
        return ExecutiveSummaryCard(
          summary: digest.executiveSummary,
          takeaways: digest.keyTakeaways,
          isDemoData: digest.summaryUsingDemoData,
          onConsultChat: () => _consultAssistant(context, ref, state),
        );

      case BriefingWidgetId.macroMarkets:
        final marketsState = ref.watch(marketsControllerProvider);
        final marketsNotifier = ref.read(marketsControllerProvider.notifier);
        final unifiedMarkets = _buildUnifiedMacroItems(
          marketsState,
          digest.markets,
        );
        return MacroMarketsStrip(
          markets: unifiedMarkets,
          isDemoData: marketsState.quotesBySymbol.isEmpty && digest.marketsUsingDemoData,
          errorMessage: unifiedMarkets.isEmpty
              ? (marketsState.error ?? 'Live prices unavailable')
              : null,
          onRetry: () {
            marketsNotifier.retry();
            notifier.refreshBriefing(userInitiated: true);
          },
          onOpenAll: () => context.go('/markets'),
          onTapItem: (item) {
            final liveQuote = marketsState.quotesBySymbol[item.symbol.toUpperCase()];
            if (liveQuote != null) {
              showMarketDetailSheet(context: context, quote: liveQuote);
            } else {
              context.go('/markets');
            }
          },
          onRefresh: () {
            marketsNotifier.retry();
            notifier.refreshBriefing(userInitiated: true);
          },
          isRefreshing: state.status == BriefingStatus.refreshing || marketsState.isLoading,
        );

      case BriefingWidgetId.strategicAgenda:
        return AgendaTimeline(
          agenda: digest.agenda,
          isDemoData: digest.agendaUsingDemoData,
          onToggleItem: notifier.toggleAgendaItem,
        );

      case BriefingWidgetId.recommendedActions:
        return QuickActionsCard(actions: digest.recommendedActions);
    }
  }

  Widget _buildAllHiddenCard(
    BuildContext context,
    BriefingController notifier,
    AppThemeExtension appTheme,
  ) {
    return GlassCard(
      padding: const EdgeInsets.all(28.0),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.widgets_outlined, size: 36.0, color: appTheme.primary),
            const SizedBox(height: 12.0),
            Text(
              'All Smart Widgets are hidden',
              style: GoogleFonts.inter(
                fontSize: 16.0,
                fontWeight: FontWeight.w700,
                color: appTheme.text,
              ),
            ),
            const SizedBox(height: 6.0),
            Text(
              'Open Customize Widgets or restore default dashboard layout.',
              style: GoogleFonts.inter(fontSize: 13.0, color: appTheme.mutedText),
            ),
            const SizedBox(height: 16.0),
            Wrap(
              spacing: 12.0,
              children: [
                GoldButton(
                  text: 'Restore Default Layout',
                  icon: Icons.restart_alt_rounded,
                  onPressed: () => notifier.resetWidgetsLayout(),
                ),
                OutlinedButton(
                  onPressed: () => SmartWidgetsSheet.show(context),
                  child: const Text('Customize Widgets'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Hero Bento Card: Theme-adapted frosted glass + Consult Assistant w/ context + clickable Tasks metric
  Widget _buildBentoHeroCard(
    BuildContext context,
    WidgetRef ref,
    BriefingDigest digest,
    BriefingState state,
    bool vaultUnlocked,
    AppThemeExtension appTheme,
  ) {
    return LayoutBuilder(
      builder: (context, heroConstraints) {
        final availW = heroConstraints.maxWidth.isFinite
            ? heroConstraints.maxWidth
            : MediaQuery.of(context).size.width;
        final compact = availW < 680;
    final ctaFg = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;
    final orbPrimary = appTheme.orbColors.isNotEmpty ? appTheme.orbColors.first : appTheme.primary;
    final userName = ref.watch(settingsControllerProvider.select((s) => s.userName));
    final health = ref.watch(backendHealthProvider);
    final greetingText = GreetingHelper.greetingFor(userName: userName);

    String backendValue;
    Color backendDot;
    switch (health.status) {
      case BackendHealthStatus.online:
        backendValue = health.isDegraded ? 'Limited AI' : 'Online';
        backendDot = health.isDegraded ? appTheme.warning : appTheme.success;
        break;
      case BackendHealthStatus.waking:
        backendValue = 'Waking up...';
        backendDot = appTheme.warning;
        break;
      case BackendHealthStatus.checking:
      case BackendHealthStatus.idle:
        backendValue = 'Checking...';
        backendDot = appTheme.mutedText;
        break;
      case BackendHealthStatus.offlineDemo:
        backendValue = 'Offline';
        backendDot = appTheme.error;
        break;
    }

    return GlassCard(
      borderRadius: BorderRadius.circular(appTheme.isDark ? 24.0 : 18.0),
      padding: EdgeInsets.all(compact ? 20.0 : 26.0),
      child: Stack(
        children: [
          if (appTheme.isDark)
            Positioned(
              top: -30.0,
              right: 40.0,
              child: Container(
                width: 240.0,
                height: 240.0,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      orbPrimary.withValues(alpha: 0.18),
                      appTheme.secondary.withValues(alpha: 0.06),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: appTheme.surfaceHigh,
                  borderRadius: BorderRadius.circular(8.0),
                  border: Border.all(color: appTheme.border, width: 1.0),
                ),
                child: Text(
                  'HITECH • ${digest.dateString}',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: appTheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 14.0),

              Text(
                greetingText,
                style: GoogleFonts.inter(
                  fontSize: compact ? 24.0 : 30.0,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  letterSpacing: -0.7,
                  color: appTheme.text,
                ),
              ),
              const SizedBox(height: 8.0),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540.0),
                child: Text(
                  'Welcome back to HiTech. Review live market quotes, real-time news signals, tasks, and your private workspace.',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    height: 1.45,
                    color: appTheme.mutedText,
                  ),
                ),
              ),
              const SizedBox(height: 18.0),

              Wrap(
                spacing: 12.0,
                runSpacing: 10.0,
                children: [
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => _consultAssistant(context, ref, state),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 12.0),
                        decoration: BoxDecoration(
                          color: !appTheme.isDark ? appTheme.primary : null,
                          gradient: appTheme.isDark ? appTheme.brandGradient : null,
                          borderRadius: BorderRadius.circular(12.0),
                          boxShadow: [
                            BoxShadow(
                              color: appTheme.primary.withValues(
                                alpha: appTheme.isDark ? 0.24 : 0.14,
                              ),
                              blurRadius: 10.0,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome_rounded, size: 16.0, color: ctaFg),
                            const SizedBox(width: 8.0),
                            Flexible(
                              child: Text(
                                'Consult Assistant',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.1,
                                  color: ctaFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => PendingTasksSheet.show(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appTheme.text,
                      backgroundColor: appTheme.isDark ? Colors.transparent : appTheme.surface,
                      side: BorderSide(color: appTheme.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    ),
                    icon: Icon(Icons.checklist_rounded, size: 17.0, color: appTheme.primary),
                    label: Text(
                      'Tasks (${state.pendingTasksCount})',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13.0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20.0),

              // Interactive Floating Stats Capsule Bar
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: FloatingStatsCapsule(
                  metrics: [
                    CapsuleMetric(
                      value: backendValue,
                      label: 'Backend',
                      dotColor: backendDot,
                      onTap: () => context.go('/settings/ai-status'),
                      tooltip: 'View HiTech AI Status & Connection',
                    ),
                    CapsuleMetric(
                      value: state.signalsUsingDemoData
                          ? '${digest.signals.length} Demo'
                          : '${digest.signals.length} Live',
                      label: 'Signals',
                      dotColor: state.signalsUsingDemoData
                          ? appTheme.warning
                          : appTheme.primary,
                      onTap: () => NotificationsPanel.show(context),
                      tooltip: 'Open Signal Alerts',
                    ),
                    CapsuleMetric(
                      value: vaultUnlocked ? 'Unlocked' : 'Locked',
                      label: 'Vault',
                      dotColor: vaultUnlocked ? appTheme.primary : appTheme.success,
                      onTap: () => context.go('/vault'),
                      tooltip: 'Open Private Vault',
                    ),
                    CapsuleMetric(
                      value: '${state.pendingTasksCount}',
                      label: AppLocalizations.of(
                        context,
                        settingCode: ref.watch(
                            settingsControllerProvider.select((s) => s.language)),
                      ).tr('briefing_pending_tasks'),
                      dotColor: appTheme.warning,
                      onTap: () => PendingTasksSheet.show(context),
                      tooltip: 'Manage Pending Tasks',
                    ),
                  ],
                  tooltip: 'Ask HiTech about today\'s overview',
                  onActionTap: () => _consultAssistant(context, ref, state),
                ),
              ),
            ],
          ),
        ],
      ),
    );
      },
    );
  }

  Widget _buildSovereignVaultCard(
    BuildContext context,
    bool isUnlocked,
    int storedCount,
    AppThemeExtension appTheme,
  ) {
    return GlassCard(
      onTap: () => context.go('/vault'),
      padding: const EdgeInsets.all(22.0),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HiTech Private Vault',
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w600,
                    color: appTheme.mutedText,
                  ),
                ),
                const SizedBox(height: 10.0),
                Row(
                  children: [
                    WaveSparkline(
                      width: 58.0,
                      height: 20.0,
                      color: appTheme.success,
                      strokeWidth: 2.0,
                    ),
                    const SizedBox(width: 8.0),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                      decoration: BoxDecoration(
                        color: appTheme.success.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      child: Text(
                        isUnlocked ? 'UNLOCKED' : 'AES-256 LOCKED',
                        style: GoogleFonts.inter(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w700,
                          color: appTheme.success,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12.0),
                Text(
                  '$storedCount Protected Threads',
                  style: GoogleFonts.inter(
                    fontSize: 22.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: appTheme.text,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  'Zero-knowledge biometric & PIN isolation',
                  style: GoogleFonts.inter(fontSize: 11.5, color: appTheme.mutedText),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Center(
              child: Container(
                width: 80.0,
                height: 80.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22.0),
                  color: appTheme.surfaceHigh,
                  border: Border.all(color: appTheme.border, width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: appTheme.success.withValues(alpha: 0.15),
                      blurRadius: 18.0,
                    ),
                  ],
                ),
                child: Center(
                  child: GeometricCloverLogo(size: 38.0, color: appTheme.success),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
