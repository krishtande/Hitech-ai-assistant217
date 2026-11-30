import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/chat/presentation/widgets/focus_timer_dialog.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';

class ExecutivePlanItem {
  final String id;
  final String time;
  final String title;
  final String badge;
  final String priority;
  bool isCompleted;

  ExecutivePlanItem({
    required this.id,
    required this.time,
    required this.title,
    required this.badge,
    required this.priority,
    this.isCompleted = false,
  });
}

/// Rich Interactive Executive Plan Card rendered when user requests
/// "Plan my day" or runs /plan. Includes interactive checkboxes, live progress,
/// focus timer modal launch, briefing agenda sync, and memory pinning.
class ExecutivePlanCard extends ConsumerStatefulWidget {
  const ExecutivePlanCard({super.key});

  @override
  ConsumerState<ExecutivePlanCard> createState() => _ExecutivePlanCardState();
}

class _ExecutivePlanCardState extends ConsumerState<ExecutivePlanCard> {
  late List<ExecutivePlanItem> _items;

  @override
  void initState() {
    super.initState();
    _items = [
      ExecutivePlanItem(
        id: 'plan-1',
        time: '08:30 – 10:30',
        title: 'Review & authorize Q3 Capital Allocation & Liquidity Model',
        badge: 'PEAK FOCUS',
        priority: 'Critical',
      ),
      ExecutivePlanItem(
        id: 'plan-2',
        time: '10:45 – 12:15',
        title: 'Leadership Sync (11:00 AM) & Series B Term Sheet sign-off',
        badge: 'GOVERNANCE',
        priority: 'Strategic',
      ),
      ExecutivePlanItem(
        id: 'plan-3',
        time: '12:30 – 13:30',
        title: 'Executive Luncheon / Co-Investment Syndicate Discussion',
        badge: 'SYNDICATE',
        priority: 'Strategic',
      ),
      ExecutivePlanItem(
        id: 'plan-4',
        time: '14:00 – 16:30',
        title: 'Infrastructure Security Audit & Global Fund Distributions',
        badge: 'EXECUTION',
        priority: 'Tactical',
      ),
      ExecutivePlanItem(
        id: 'plan-5',
        time: '17:00 – 18:00',
        title: 'Archive transcripts to Private Vault & stage tomorrow\'s top 3',
        badge: 'STAGING',
        priority: 'Operational',
      ),
    ];
  }

  void _toggleItem(int index) {
    setState(() {
      _items[index].isCompleted = !_items[index].isCompleted;
    });
    HapticFeedback.lightImpact();
  }

  int get _completedCount => _items.where((i) => i.isCompleted).length;

  double get _progress => _items.isNotEmpty ? _completedCount / _items.length : 0.0;

  void _syncWithBriefing() {
    ref.read(briefingControllerProvider.notifier).refreshBriefing();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('🌅 Synced operating schedule into Daily Briefing Agenda'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _pinToMemory() {
    ref.read(memoryControllerProvider.notifier).addMemory(
      text: 'Today\'s Executive Operating Priorities: 08:30 Q3 Capital Allocation, 11:00 Series B Term Sheet, 14:00 Operations & Liquidity',
      category: MemoryCategory.fact,
      pinned: true,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('📌 Pinned today\'s strategic priorities into Cognitive Memory'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _copySchedule() {
    final nowFormatted = DateFormat('EEEE, MMMM d, y').format(DateTime.now());
    final buffer = StringBuffer('📋 HiTech Executive Operating Schedule — $nowFormatted\n\n');
    for (final item in _items) {
      final check = item.isCompleted ? '[X]' : '[ ]';
      buffer.writeln('$check ${item.time} | ${item.title} (${item.badge})');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('📋 Executive schedule copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    final todayFormatted = DateFormat('EEEE, MMMM d, y').format(DateTime.now());

    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated).withValues(alpha: 0.98),
        borderRadius: AppRadius.lgBorderRadius,
        border: Border.all(
          color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
            blurRadius: 16.0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Monogram + Title + Date
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7.0),
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.calendar_today_outlined, size: 16.0, color: goldColor),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Interactive Operating Agenda',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    Text(
                      todayFormatted,
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        color: subtextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              // Progress Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.14),
                  borderRadius: AppRadius.pillBorderRadius,
                  border: Border.all(
                    color: goldColor.withValues(alpha: 0.4),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '$_completedCount / ${_items.length} Done',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: goldColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Progress Bar
          ClipRRect(
            borderRadius: AppRadius.pillBorderRadius,
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 4.0,
              backgroundColor: (isDark ? AppColors.onyxBackground : AppColors.pearlBackground).withValues(alpha: 0.6),
              valueColor: AlwaysStoppedAnimation<Color>(goldColor),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Checklist of Schedule Items
          Column(
            children: [
              for (var index = 0; index < _items.length; index++) ...[
                if (index > 0) const SizedBox(height: 6.0),
                InkWell(
                  onTap: () => _toggleItem(index),
                  borderRadius: AppRadius.mdBorderRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
                    decoration: BoxDecoration(
                      color: _items[index].isCompleted
                          ? goldColor.withValues(alpha: 0.06)
                          : (isDark ? AppColors.onyxBackground : AppColors.pearlBackground).withValues(alpha: 0.45),
                      borderRadius: AppRadius.mdBorderRadius,
                      border: Border.all(
                        color: _items[index].isCompleted
                            ? goldColor.withValues(alpha: 0.35)
                            : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight).withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Checkbox
                        Padding(
                          padding: const EdgeInsets.only(top: 2.0),
                          child: Icon(
                            _items[index].isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            size: 18.0,
                            color: _items[index].isCompleted ? goldColor : subtextColor,
                          ),
                        ),
                        const SizedBox(width: 10.0),
                        // Time + Title + Badge
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    _items[index].time,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.0,
                                      fontWeight: FontWeight.w700,
                                      color: goldColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8.0),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: (isDark ? AppColors.onyxSurface : AppColors.pearlSurface),
                                      borderRadius: AppRadius.pillBorderRadius,
                                      border: Border.all(
                                        color: goldColor.withValues(alpha: 0.3),
                                        width: 0.6,
                                      ),
                                    ),
                                    child: Text(
                                      _items[index].badge,
                                      style: GoogleFonts.inter(
                                        fontSize: 9.0,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                        color: _items[index].isCompleted ? subtextColor : textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3.0),
                              Text(
                                _items[index].title,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  height: 1.35,
                                  decoration: _items[index].isCompleted ? TextDecoration.lineThrough : null,
                                  color: _items[index].isCompleted
                                      ? subtextColor
                                      : textColor,
                                  fontWeight: _items[index].isCompleted ? FontWeight.w400 : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),

            // Power Tool Action Chips Bar
            Wrap(
              spacing: 8.0,
              runSpacing: 6.0,
              children: [
                _PlanActionChip(
                  icon: Icons.timer_outlined,
                  label: 'Start Focus Block',
                  goldColor: goldColor,
                  isDark: isDark,
                  onTap: () {
                    final activeItem = _items.firstWhere((i) => !i.isCompleted, orElse: () => _items.first);
                    FocusTimerDialog.show(context, taskTitle: activeItem.title);
                  },
                ),
                _PlanActionChip(
                  icon: Icons.wb_sunny_outlined,
                  label: 'Sync with Briefing',
                  goldColor: goldColor,
                  isDark: isDark,
                  onTap: _syncWithBriefing,
                ),
                _PlanActionChip(
                  icon: Icons.push_pin_rounded,
                  label: 'Pin to Memory',
                  goldColor: goldColor,
                  isDark: isDark,
                  onTap: _pinToMemory,
                ),
                _PlanActionChip(
                  icon: Icons.copy_rounded,
                  label: 'Copy Schedule',
                  goldColor: goldColor,
                  isDark: isDark,
                  onTap: _copySchedule,
                ),
                _PlanActionChip(
                  icon: Icons.shield_outlined,
                  label: 'Secure in Vault',
                  goldColor: goldColor,
                  isDark: isDark,
                  onTap: () => context.go('/vault'),
                ),
              ],
            ),
          ],
        ),
      );
    }
  }

class _PlanActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color goldColor;
  final bool isDark;
  final VoidCallback onTap;

  const _PlanActionChip({
    required this.icon,
    required this.label,
    required this.goldColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.pillBorderRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
          decoration: BoxDecoration(
            color: goldColor.withValues(alpha: 0.10),
            borderRadius: AppRadius.pillBorderRadius,
            border: Border.all(
              color: goldColor.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.0, color: goldColor),
              const SizedBox(width: 5.0),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
