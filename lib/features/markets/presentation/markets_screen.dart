import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/markets/models/market_quote.dart';
import 'package:hitech/features/markets/presentation/widgets/market_detail_sheet.dart';
import 'package:hitech/features/markets/presentation/widgets/market_state_badge.dart';
import 'package:hitech/features/markets/presentation/widgets/sparkline_painter.dart';
import 'package:hitech/features/markets/state/markets_controller.dart';

class MarketsScreen extends ConsumerStatefulWidget {
  const MarketsScreen({super.key});

  @override
  ConsumerState<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends ConsumerState<MarketsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(marketsControllerProvider);
    final notifier = ref.read(marketsControllerProvider.notifier);
    final appTheme = context.appTheme;
    final compact = MediaQuery.of(context).size.width < 680;
    final hPad = compact ? 14.0 : 24.0;

    final tabSymbols = state.symbolsForTab(state.selectedTab);
    final tabQuotes = state.quotesForSymbols(tabSymbols);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: () => notifier.retry(),
        color: appTheme.primary,
        backgroundColor: appTheme.surfaceHigh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(hPad, 20.0, hPad, 48.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context, state, notifier, appTheme),
                  const SizedBox(height: 14.0),

                  if (state.lastTriggeredAlertMessage != null) ...[
                    _buildTriggeredAlertBanner(state, notifier, appTheme),
                    const SizedBox(height: 12.0),
                  ],

                  // Symbol Search Box (/v1/market/search)
                  _buildSearchBar(context, state, notifier, appTheme),
                  const SizedBox(height: 14.0),

                  if (state.searchQuery.isNotEmpty) ...[
                    _buildSearchResultsPanel(context, state, notifier, appTheme),
                    const SizedBox(height: 16.0),
                  ],

                  // 7 Category Tabs
                  _buildCategoryTabs(state, notifier, appTheme),
                  const SizedBox(height: 16.0),

                  // Body: Loading skeleton / Error / Empty / Quote Rows
                  _buildBody(
                    context: context,
                    state: state,
                    notifier: notifier,
                    appTheme: appTheme,
                    tabSymbols: tabSymbols,
                    tabQuotes: tabQuotes,
                    compact: compact,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    MarketsState state,
    MarketsController notifier,
    AppThemeExtension appTheme,
  ) {
    final String statusLabel;
    final Color statusColor;
    if (state.error != null && state.quotesBySymbol.isEmpty) {
      statusLabel = 'Offline';
      statusColor = const Color(0xFFEF4444);
    } else if (state.isStreaming) {
      statusLabel = 'Live SSE';
      statusColor = const Color(0xFF10B981);
    } else if (state.isPollingFallback) {
      statusLabel = '15s Poll';
      statusColor = const Color(0xFFF59E0B);
    } else {
      statusLabel = 'Connecting...';
      statusColor = appTheme.mutedText;
    }

    return Wrap(
      spacing: 12.0,
      runSpacing: 10.0,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Live Markets',
              style: GoogleFonts.playfairDisplay(
                fontSize: 24.0,
                fontWeight: FontWeight.w700,
                color: appTheme.text,
              ),
            ),
            Text(
              'Real-time Crypto, Forex, Commodities, Indices & Global Equities',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: appTheme.mutedText,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(color: statusColor.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6.5,
                    height: 6.5,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    statusLabel,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8.0),
            IconButton(
              tooltip: 'Refresh Live Prices',
              onPressed: state.isLoading ? null : () => notifier.retry(),
              icon: state.isLoading
                  ? const SizedBox(
                      width: 18.0,
                      height: 18.0,
                      child: CircularProgressIndicator(strokeWidth: 2.0),
                    )
                  : Icon(Icons.refresh_rounded, color: appTheme.primary),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTriggeredAlertBanner(
    MarketsState state,
    MarketsController notifier,
    AppThemeExtension appTheme,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_rounded,
              color: Color(0xFF10B981), size: 18.0),
          const SizedBox(width: 10.0),
          Expanded(
            child: Text(
              state.lastTriggeredAlertMessage!,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: appTheme.text,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: notifier.dismissAlertBanner,
            icon: Icon(Icons.close_rounded, size: 17.0, color: appTheme.mutedText),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(
    BuildContext context,
    MarketsState state,
    MarketsController notifier,
    AppThemeExtension appTheme,
  ) {
    return TextField(
      key: const Key('markets_search_field'),
      controller: _searchCtrl,
      onSubmitted: notifier.search,
      onChanged: (val) {
        if (val.trim().isEmpty) {
          notifier.clearSearch();
        }
      },
      decoration: InputDecoration(
        hintText: 'Search any ticker or name (e.g. reliance, sona, apple, btc)...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_searchCtrl.text.isNotEmpty || state.searchQuery.isNotEmpty)
              IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchCtrl.clear();
                  notifier.clearSearch();
                },
                icon: const Icon(Icons.clear_rounded),
              ),
            IconButton(
              key: const Key('markets_search_submit'),
              tooltip: 'Search symbols',
              onPressed: () => notifier.search(_searchCtrl.text),
              icon: state.isSearching
                  ? const SizedBox(
                      width: 16.0,
                      height: 16.0,
                      child: CircularProgressIndicator(strokeWidth: 2.0),
                    )
                  : Icon(Icons.arrow_forward_rounded, color: appTheme.primary),
            ),
          ],
        ),
        filled: true,
        fillColor: appTheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.0),
          borderSide: BorderSide(color: appTheme.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.0),
          borderSide: BorderSide(color: appTheme.border),
        ),
      ),
    );
  }

  Widget _buildSearchResultsPanel(
    BuildContext context,
    MarketsState state,
    MarketsController notifier,
    AppThemeExtension appTheme,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: appTheme.surface,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: appTheme.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Search Results for "${state.searchQuery}"',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: appTheme.mutedText,
            ),
          ),
          const SizedBox(height: 8.0),
          if (state.isSearching)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12.0),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.0)),
            )
          else if (state.searchResults.isEmpty)
            Text(
              'No matching symbols found.',
              style: GoogleFonts.inter(fontSize: 13.0, color: appTheme.mutedText),
            )
          else
            ...state.searchResults.map((res) {
              final saved = notifier.isInWatchlist(res.symbol);
              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4.0),
                title: Text(
                  '${res.symbol} · ${res.name}',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: appTheme.text,
                  ),
                ),
                subtitle: Text(
                  '${res.category.toUpperCase()}${res.exchange.isNotEmpty ? ' · ${res.exchange}' : ''}',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: appTheme.mutedText,
                  ),
                ),
                trailing: OutlinedButton.icon(
                  onPressed: saved
                      ? () => notifier.removeFromWatchlist(res.symbol)
                      : () => notifier.addToWatchlist(res.symbol),
                  icon: Icon(
                    saved ? Icons.check_rounded : Icons.add_rounded,
                    size: 16.0,
                  ),
                  label: Text(saved ? 'Saved' : 'Watchlist'),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildCategoryTabs(
    MarketsState state,
    MarketsController notifier,
    AppThemeExtension appTheme,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: MarketCategoryTab.values.map((tab) {
          final active = state.selectedTab == tab;
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              key: Key('markets_tab_${tab.name}'),
              avatar: Icon(
                tab.icon,
                size: 16.0,
                color: active ? appTheme.primary : appTheme.mutedText,
              ),
              label: Text(
                tab == MarketCategoryTab.watchlist
                    ? '${tab.label} (${state.watchlist.length})'
                    : tab.label,
              ),
              selected: active,
              onSelected: (_) => notifier.selectTab(tab),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required MarketsState state,
    required MarketsController notifier,
    required AppThemeExtension appTheme,
    required List<String> tabSymbols,
    required List<LiveMarketQuote> tabQuotes,
    required bool compact,
  }) {
    if (state.isLoading && tabQuotes.isEmpty) {
      return Column(
        children: List.generate(
          5,
          (_) => Container(
            height: 74.0,
            margin: const EdgeInsets.only(bottom: 10.0),
            decoration: BoxDecoration(
              color: appTheme.surface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(16.0),
              border: Border.all(color: appTheme.border),
            ),
          ),
        ),
      );
    }

    if (state.error != null && tabQuotes.isEmpty) {
      return Container(
        key: const Key('markets_error_card'),
        width: double.infinity,
        padding: const EdgeInsets.all(24.0),
        decoration: BoxDecoration(
          color: appTheme.surface,
          borderRadius: BorderRadius.circular(18.0),
          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.38)),
        ),
        child: Column(
          children: [
            const Icon(Icons.cloud_off_rounded, size: 34.0, color: Color(0xFFEF4444)),
            const SizedBox(height: 10.0),
            Text(
              'Live prices unavailable',
              style: GoogleFonts.inter(
                fontSize: 16.0,
                fontWeight: FontWeight.w700,
                color: appTheme.text,
              ),
            ),
            const SizedBox(height: 4.0),
            Text(
              'Could not reach live market feeds. No cached or old numbers are shown as live.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 12.5, color: appTheme.mutedText),
            ),
            const SizedBox(height: 14.0),
            FilledButton.icon(
              key: const Key('markets_retry_button'),
              onPressed: () => notifier.retry(),
              icon: const Icon(Icons.refresh_rounded, size: 17.0),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (state.selectedTab == MarketCategoryTab.watchlist && tabSymbols.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28.0),
        decoration: BoxDecoration(
          color: appTheme.surface,
          borderRadius: BorderRadius.circular(18.0),
          border: Border.all(color: appTheme.border),
        ),
        child: Column(
          children: [
            Icon(Icons.star_border_rounded, size: 36.0, color: appTheme.mutedText),
            const SizedBox(height: 10.0),
            Text(
              'Your Watchlist is empty',
              style: GoogleFonts.inter(
                fontSize: 15.0,
                fontWeight: FontWeight.w700,
                color: appTheme.text,
              ),
            ),
            const SizedBox(height: 4.0),
            Text(
              'Use the search bar above to find any stock, commodity, currency, or coin and add it here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 12.5, color: appTheme.mutedText),
            ),
          ],
        ),
      );
    }

    if (tabQuotes.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24.0),
        decoration: BoxDecoration(
          color: appTheme.surface,
          borderRadius: BorderRadius.circular(18.0),
          border: Border.all(color: appTheme.border),
        ),
        child: Center(
          child: Text(
            'Live prices unavailable',
            style: GoogleFonts.inter(fontSize: 13.5, color: appTheme.mutedText),
          ),
        ),
      );
    }

    return Column(
      children: tabQuotes.map((q) {
        final flash = state.flashBySymbol[q.symbol] ?? PriceFlashDirection.none;
        final spark = state.sparklinesBySymbol[q.symbol] ?? const <double>[];
        return _MarketRowCard(
          quote: q,
          flash: flash,
          sparkline: spark,
          compact: compact,
          inWatchlist: state.watchlist.contains(q.symbol),
          hasAlert: state.alerts.any((a) => a.symbol == q.symbol && a.enabled),
          onTap: () => showMarketDetailSheet(context: context, quote: q),
          onToggleWatchlist: () {
            if (state.watchlist.contains(q.symbol)) {
              notifier.removeFromWatchlist(q.symbol);
            } else {
              notifier.addToWatchlist(q.symbol);
            }
          },
        );
      }).toList(),
    );
  }
}

class _MarketRowCard extends StatelessWidget {
  final LiveMarketQuote quote;
  final PriceFlashDirection flash;
  final List<double> sparkline;
  final bool compact;
  final bool inWatchlist;
  final bool hasAlert;
  final VoidCallback onTap;
  final VoidCallback onToggleWatchlist;

  const _MarketRowCard({
    required this.quote,
    required this.flash,
    required this.sparkline,
    required this.compact,
    required this.inWatchlist,
    required this.hasAlert,
    required this.onTap,
    required this.onToggleWatchlist,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isUp = quote.changePercent >= 0;
    final deltaColor = isUp ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    final Color flashBg;
    if (flash == PriceFlashDirection.up) {
      flashBg = const Color(0xFF10B981).withValues(alpha: 0.16);
    } else if (flash == PriceFlashDirection.down) {
      flashBg = const Color(0xFFEF4444).withValues(alpha: 0.16);
    } else {
      flashBg = appTheme.surface;
    }

    final effectiveState = quote.effectiveState();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      margin: const EdgeInsets.only(bottom: 10.0),
      decoration: BoxDecoration(
        color: flashBg,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: flash != PriceFlashDirection.none
              ? (flash == PriceFlashDirection.up
                  ? const Color(0xFF10B981).withValues(alpha: 0.5)
                  : const Color(0xFFEF4444).withValues(alpha: 0.5))
              : appTheme.border,
        ),
      ),
      child: InkWell(
        key: Key('market_row_${quote.symbol}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16.0),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12.0 : 16.0,
            vertical: 12.0,
          ),
          child: Row(
            children: [
              // Name & Symbol
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            quote.symbol,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: appTheme.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6.0),
                        if (hasAlert)
                          const Padding(
                            padding: EdgeInsets.only(right: 4.0),
                            child: Icon(
                              Icons.notifications_active_rounded,
                              size: 13.0,
                              color: Color(0xFFF59E0B),
                            ),
                          ),
                        InkWell(
                          onTap: onToggleWatchlist,
                          child: Icon(
                            inWatchlist
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 16.0,
                            color: inWatchlist
                                ? const Color(0xFFF59E0B)
                                : appTheme.mutedText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      quote.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        color: appTheme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),

              // Intraday Sparkline
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 6.0 : 14.0),
                child: MarketSparkline(
                  points: sparkline,
                  color: deltaColor,
                  width: compact ? 52.0 : 82.0,
                  height: 28.0,
                ),
              ),

              // Live Price, Change & %, Status Badge
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    quote.displayPrice,
                    style: GoogleFonts.inter(
                      fontSize: compact ? 14.0 : 15.5,
                      fontWeight: FontWeight.w800,
                      color: appTheme.text,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    '${quote.formattedChange} (${quote.formattedChangePercent})',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: deltaColor,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  MarketStateBadge(
                    state: effectiveState,
                    delayedMinutes: quote.delayedMinutes,
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
