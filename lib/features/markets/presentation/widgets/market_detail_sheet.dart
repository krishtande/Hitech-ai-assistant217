import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/markets/models/market_quote.dart';
import 'package:hitech/features/markets/presentation/widgets/market_state_badge.dart';
import 'package:hitech/features/markets/state/markets_controller.dart';

/// Opens a rich detail bottom sheet for any tapped [LiveMarketQuote]:
/// - 1D / 1W / 1M interactive chart
/// - Day range, Open, Previous close, Source, and `as of HH:MM:SS IST`
/// - Watchlist toggle & optional Price Alert rules (Above / Below)
/// - 'Ask HiTech about this' chat pre-fill CTA
Future<void> showMarketDetailSheet({
  required BuildContext context,
  required LiveMarketQuote quote,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MarketDetailSheet(initialQuote: quote),
  );
}

class MarketDetailSheet extends ConsumerStatefulWidget {
  final LiveMarketQuote initialQuote;

  const MarketDetailSheet({
    super.key,
    required this.initialQuote,
  });

  @override
  ConsumerState<MarketDetailSheet> createState() => _MarketDetailSheetState();
}

class _MarketDetailSheetState extends ConsumerState<MarketDetailSheet> {
  String _selectedRange = '1D'; // '1D' | '1W' | '1M'
  MarketHistorySeries? _series;
  bool _loadingChart = true;
  String? _chartError;
  String _alertCondition = 'above';
  late final TextEditingController _alertTargetCtrl;

  @override
  void initState() {
    super.initState();
    _alertTargetCtrl = TextEditingController(
      text: widget.initialQuote.price.toStringAsFixed(
        widget.initialQuote.price >= 10 ? 2 : 4,
      ),
    );
    _loadChart('1D');
  }

  @override
  void dispose() {
    _alertTargetCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadChart(String range) async {
    setState(() {
      _selectedRange = range;
      _loadingChart = true;
      _chartError = null;
    });
    try {
      final fetched = await ref
          .read(marketsControllerProvider.notifier)
          .fetchChartHistory(widget.initialQuote.symbol, range: range);
      if (!mounted) return;
      setState(() {
        _series = fetched;
        _loadingChart = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _chartError = 'Chart history unavailable';
        _loadingChart = false;
      });
    }
  }

  void _askHiTechAboutQuote(LiveMarketQuote quote) {
    final istTime = quote.asOfIstClock;
    final stateLabel = quote.effectiveState().badgeText(quote.delayedMinutes);
    final dayRange = (quote.dayLow != null && quote.dayHigh != null)
        ? '${quote.dayLow} – ${quote.dayHigh}'
        : 'Unavailable';

    ref.read(activeBriefingContextProvider.notifier).state = BriefingChatContext(
      headline: '${quote.name} (${quote.symbol})',
      executiveSummary:
          '${quote.symbol} live price ${quote.displayPrice} (${quote.formattedChangePercent}) as of $istTime via ${quote.source}.',
      pendingTasksCount: 0,
      topPendingTasks: const [],
      activeSignals: [
        '${quote.symbol}: ${quote.displayPrice} (${quote.formattedChangePercent}) [$stateLabel]',
      ],
      pinnedSignals: const [],
      marketSnapshot:
          '${quote.symbol} (${quote.name}): ${quote.displayPrice}, 24h/1d: ${quote.formattedChange} (${quote.formattedChangePercent}), Day Range: $dayRange, Open: ${quote.open ?? "N/A"}, Prev Close: ${quote.prevClose ?? "N/A"}, As of: $istTime, Source: ${quote.source}',
      vaultStatus: 'Not attached',
      focusedSignalHeadline: '${quote.symbol} Market Quote',
      focusedSignalSummary:
          '${quote.displayPrice} (${quote.formattedChangePercent}) as of $istTime · Source: ${quote.source}',
      attachedAt: DateTime.now(),
    );

    ref.read(pendingChatDraftProvider.notifier).state =
        'Tell me about ${quote.name} (${quote.symbol}) currently at ${quote.displayPrice} '
        '(${quote.formattedChangePercent}, as of $istTime via ${quote.source}) — key drivers and outlook?';

    try {
      ref.read(chatControllerProvider.notifier).newChat();
    } catch (_) {}

    Navigator.of(context).pop();
    context.go('/chat');
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final state = ref.watch(marketsControllerProvider);
    final notifier = ref.read(marketsControllerProvider.notifier);
    final quote = state.quotesBySymbol[widget.initialQuote.symbol] ?? widget.initialQuote;
    final inWatchlist = state.watchlist.contains(quote.symbol);
    final symbolAlerts = state.alerts
        .where((a) => a.symbol == quote.symbol)
        .toList();

    final isUp = quote.changePercent >= 0;
    final deltaColor = isUp ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final effectiveState = quote.effectiveState();

    final maxHeight = MediaQuery.of(context).size.height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 680.0),
      margin: const EdgeInsets.symmetric(horizontal: 8.0),
      decoration: BoxDecoration(
        color: appTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
        border: Border.all(color: appTheme.border),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20.0,
          14.0,
          20.0,
          20.0 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: appTheme.mutedText.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4.0),
                ),
              ),
            ),
            const SizedBox(height: 16.0),

            // Header row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8.0,
                        runSpacing: 6.0,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            quote.symbol,
                            style: GoogleFonts.inter(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w800,
                              color: appTheme.text,
                            ),
                          ),
                          MarketStateBadge(
                            state: effectiveState,
                            delayedMinutes: quote.delayedMinutes,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3.0),
                      Text(
                        '${quote.name} · ${quote.ticker}',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: appTheme.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: inWatchlist ? 'Remove from Watchlist' : 'Add to Watchlist',
                  onPressed: () {
                    if (inWatchlist) {
                      notifier.removeFromWatchlist(quote.symbol);
                    } else {
                      notifier.addToWatchlist(quote.symbol);
                    }
                  },
                  icon: Icon(
                    inWatchlist ? Icons.star_rounded : Icons.star_border_rounded,
                    color: inWatchlist ? const Color(0xFFF59E0B) : appTheme.mutedText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),

            // Live Price + Change
            Wrap(
              spacing: 12.0,
              runSpacing: 6.0,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Text(
                  quote.displayPrice,
                  style: GoogleFonts.inter(
                    fontSize: 28.0,
                    fontWeight: FontWeight.w800,
                    color: appTheme.text,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: deltaColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  child: Text(
                    '${quote.formattedChange} (${quote.formattedChangePercent})',
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: deltaColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4.0),
            Text(
              'as of ${quote.asOfIstClock} · Source: ${quote.source}',
              style: GoogleFonts.inter(
                fontSize: 12.0,
                color: appTheme.mutedText,
              ),
            ),
            if (quote.attribution != null && quote.attribution!.isNotEmpty) ...[
              const SizedBox(height: 2.0),
              Text(
                quote.attribution!,
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontStyle: FontStyle.italic,
                  color: appTheme.mutedText,
                ),
              ),
            ],
            const SizedBox(height: 16.0),

            // 1D / 1W / 1M Chart Selector + Chart
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Price Chart',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: appTheme.text,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3.0),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: appTheme.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ['1D', '1W', '1M'].map((rng) {
                      final active = _selectedRange == rng;
                      return InkWell(
                        key: Key('market_chart_range_$rng'),
                        onTap: () => _loadChart(rng),
                        borderRadius: BorderRadius.circular(8.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10.0,
                            vertical: 4.0,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? appTheme.primary.withValues(alpha: 0.2)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          child: Text(
                            rng,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? appTheme.primary : appTheme.mutedText,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10.0),
            Container(
              height: 185.0,
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10.0, 14.0, 14.0, 10.0),
              decoration: BoxDecoration(
                color: appTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(color: appTheme.border),
              ),
              child: _buildChartBody(appTheme, deltaColor),
            ),
            const SizedBox(height: 16.0),

            // OHLC & Metadata stats grid
            Wrap(
              spacing: 10.0,
              runSpacing: 10.0,
              children: [
                _StatTile(
                  label: 'Day Range',
                  value: (quote.dayLow != null && quote.dayHigh != null)
                      ? '${quote.dayLow!.toStringAsFixed(2)} – ${quote.dayHigh!.toStringAsFixed(2)}'
                      : '--',
                ),
                _StatTile(
                  label: 'Open',
                  value: quote.open != null ? quote.open!.toStringAsFixed(2) : '--',
                ),
                _StatTile(
                  label: 'Previous Close',
                  value: quote.prevClose != null
                      ? quote.prevClose!.toStringAsFixed(2)
                      : '--',
                ),
                _StatTile(
                  label: 'Source',
                  value: quote.source,
                ),
                _StatTile(
                  label: 'As Of (IST)',
                  value: quote.asOfIstClock,
                ),
              ],
            ),
            const SizedBox(height: 18.0),

            // Price Alert setup (Above / Below)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14.0),
              decoration: BoxDecoration(
                color: appTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(color: appTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Price Alert (In-App Notification)',
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: appTheme.text,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  Wrap(
                    spacing: 8.0,
                    runSpacing: 8.0,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('Above'),
                        selected: _alertCondition == 'above',
                        onSelected: (_) => setState(() => _alertCondition = 'above'),
                      ),
                      ChoiceChip(
                        label: const Text('Below'),
                        selected: _alertCondition == 'below',
                        onSelected: (_) => setState(() => _alertCondition = 'below'),
                      ),
                      SizedBox(
                        width: 130.0,
                        child: TextField(
                          controller: _alertTargetCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Target price',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          final val = double.tryParse(_alertTargetCtrl.text.trim());
                          if (val == null || val <= 0) return;
                          notifier.addPriceAlert(
                            symbol: quote.symbol,
                            condition: _alertCondition,
                            targetPrice: val,
                          );
                        },
                        icon: const Icon(Icons.notifications_active_outlined, size: 16.0),
                        label: const Text('Set Alert'),
                      ),
                    ],
                  ),
                  if (symbolAlerts.isNotEmpty) ...[
                    const SizedBox(height: 10.0),
                    ...symbolAlerts.map((rule) => Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Row(
                            children: [
                              Icon(
                                rule.triggeredAt != null
                                    ? Icons.check_circle_rounded
                                    : Icons.notifications_outlined,
                                size: 15.0,
                                color: rule.triggeredAt != null
                                    ? const Color(0xFF10B981)
                                    : appTheme.primary,
                              ),
                              const SizedBox(width: 6.0),
                              Expanded(
                                child: Text(
                                  '${rule.condition.toUpperCase()} ${rule.targetPrice}'
                                  '${rule.triggeredAt != null ? ' · Triggered' : ''}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12.0,
                                    color: appTheme.text,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.close_rounded,
                                    size: 16.0, color: appTheme.mutedText),
                                onPressed: () => notifier.removePriceAlert(rule.id),
                              ),
                            ],
                          ),
                        )),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18.0),

            // Ask HiTech CTA
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('ask_hitech_market_button'),
                onPressed: () => _askHiTechAboutQuote(quote),
                style: FilledButton.styleFrom(
                  backgroundColor: appTheme.primary,
                  foregroundColor: appTheme.primary.computeLuminance() > 0.45
                      ? const Color(0xFF0A0A0C)
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 18.0),
                label: Text(
                  'Ask HiTech about this',
                  style: GoogleFonts.inter(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartBody(AppThemeExtension appTheme, Color lineColor) {
    if (_loadingChart) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.0));
    }
    if (_chartError != null || _series == null || _series!.points.isEmpty) {
      return Center(
        child: Text(
          _chartError ?? 'No chart points available for this range.',
          style: GoogleFonts.inter(fontSize: 12.5, color: appTheme.mutedText),
        ),
      );
    }

    final pts = _series!.points;
    final spots = <FlSpot>[
      for (var i = 0; i < pts.length; i++) FlSpot(i.toDouble(), pts[i].close),
    ];
    final closes = pts.map((p) => p.close).toList();
    final minY = closes.reduce(math.min);
    final maxY = closes.reduce(math.max);
    final pad = (maxY - minY).abs() * 0.08;
    final safePad = pad <= 0 ? (maxY.abs() * 0.02 + 1.0) : pad;

    return LineChart(
      LineChartData(
        minY: minY - safePad,
        maxY: maxY + safePad,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: appTheme.border.withValues(alpha: 0.45),
            strokeWidth: 0.8,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 58.0,
              getTitlesWidget: (val, _) => Text(
                val >= 100 ? val.toStringAsFixed(1) : val.toStringAsFixed(3),
                style: GoogleFonts.inter(
                  fontSize: 10.0,
                  color: appTheme.mutedText,
                ),
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: lineColor,
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  lineColor.withValues(alpha: 0.22),
                  lineColor.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    return Container(
      width: 175.0,
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: appTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.0,
              color: appTheme.mutedText,
            ),
          ),
          const SizedBox(height: 3.0),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13.0,
              fontWeight: FontWeight.w700,
              color: appTheme.text,
            ),
          ),
        ],
      ),
    );
  }
}
