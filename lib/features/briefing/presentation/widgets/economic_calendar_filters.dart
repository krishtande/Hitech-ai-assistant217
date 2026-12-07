import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';

/// Filter controls for impact (default High + Medium), currency, day horizon (default 7 days),
/// and timezone mode (IST default | UTC | Local).
class EconomicCalendarFilters extends StatelessWidget {
  final Set<String> selectedImpacts;
  final Set<String> selectedCurrencies;
  final int daysHorizon; // 0=Today, 3=Next 3D, 7=Next 7D (default), -1=All Week
  final String timezoneMode; // 'IST' | 'UTC' | 'LOCAL'
  final ValueChanged<String> onToggleImpact;
  final ValueChanged<String?> onToggleCurrency;
  final ValueChanged<int> onDaysChanged;
  final ValueChanged<String> onTimezoneChanged;
  final VoidCallback onReset;

  const EconomicCalendarFilters({
    super.key,
    required this.selectedImpacts,
    required this.selectedCurrencies,
    required this.daysHorizon,
    required this.timezoneMode,
    required this.onToggleImpact,
    required this.onToggleCurrency,
    required this.onDaysChanged,
    required this.onTimezoneChanged,
    required this.onReset,
  });

  static const List<String> impactOptions = ['High', 'Medium', 'Low', 'Holiday'];
  static const List<String> currencyOptions = [
    'USD',
    'INR',
    'EUR',
    'GBP',
    'JPY',
    'AUD',
    'CAD',
    'CHF',
    'CNY',
  ];
  static const List<(int days, String label)> dayOptions = [
    (0, 'Today'),
    (3, 'Next 3D'),
    (7, 'Next 7D'),
    (-1, 'All'),
  ];

  bool get _isDefault =>
      selectedImpacts.length == 2 &&
      selectedImpacts.contains('High') &&
      selectedImpacts.contains('Medium') &&
      selectedCurrencies.isEmpty &&
      daysHorizon == 7;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Row 1: Day horizon + Timezone Toggle (IST | UTC | Local)
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Text(
                      'Window: ',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: mutedColor,
                      ),
                    ),
                    ...dayOptions.map((opt) {
                      final (daysVal, label) = opt;
                      final selected = daysHorizon == daysVal;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6.0),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: selected,
                          onSelected: (_) => onDaysChanged(daysVal),
                          visualDensity: VisualDensity.compact,
                          selectedColor: gold.withValues(alpha: 0.20),
                          labelStyle: GoogleFonts.inter(
                            fontSize: 11.0,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? gold : textColor,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8.0),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'IST', label: Text('IST')),
                ButtonSegment(value: 'UTC', label: Text('UTC')),
                ButtonSegment(value: 'LOCAL', label: Text('Local')),
              ],
              selected: {timezoneMode.toUpperCase()},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) onTimezoneChanged(sel.first);
              },
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStatePropertyAll(
                  GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8.0),

        // Row 2: Impact filter chips + Reset
        Wrap(
          spacing: 6.0,
          runSpacing: 6.0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Impact:',
              style: GoogleFonts.inter(
                fontSize: 11.0,
                fontWeight: FontWeight.w700,
                color: mutedColor,
              ),
            ),
            ...impactOptions.map((imp) {
              final selected = selectedImpacts.contains(imp);
              final dotColor = switch (imp) {
                'High' => const Color(0xFFEF4444),
                'Medium' => const Color(0xFFF59E0B),
                'Holiday' => const Color(0xFF38BDF8),
                _ => mutedColor,
              };
              return FilterChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.0,
                      height: 6.0,
                      decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5.0),
                    Text(imp),
                  ],
                ),
                selected: selected,
                onSelected: (_) => onToggleImpact(imp),
                visualDensity: VisualDensity.compact,
                selectedColor: dotColor.withValues(alpha: 0.16),
                checkmarkColor: dotColor,
                labelStyle: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? textColor : mutedColor,
                ),
              );
            }),
            if (!_isDefault)
              TextButton(
                onPressed: onReset,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: gold,
                ),
                child: Text(
                  'Reset',
                  style: GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6.0),

        // Row 3: Currency chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text(
                'Currency: ',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  color: mutedColor,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: ChoiceChip(
                  label: const Text('ALL'),
                  selected: selectedCurrencies.isEmpty,
                  onSelected: (_) => onToggleCurrency(null),
                  visualDensity: VisualDensity.compact,
                  selectedColor: gold.withValues(alpha: 0.20),
                  labelStyle: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: selectedCurrencies.isEmpty ? FontWeight.w700 : FontWeight.w500,
                    color: selectedCurrencies.isEmpty ? gold : textColor,
                  ),
                ),
              ),
              ...currencyOptions.map((cur) {
                final selected = selectedCurrencies.contains(cur);
                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: FilterChip(
                    label: Text(cur),
                    selected: selected,
                    onSelected: (_) => onToggleCurrency(cur),
                    visualDensity: VisualDensity.compact,
                    selectedColor: gold.withValues(alpha: 0.20),
                    checkmarkColor: gold,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? gold : textColor,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}
