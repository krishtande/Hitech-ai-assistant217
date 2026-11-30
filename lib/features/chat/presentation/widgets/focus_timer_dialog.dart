import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Executive Deep Work & Focus Timer Dialog
/// Allows starting a 25-minute Pomodoro or 50-minute Deep Work session
/// with dynamic countdown, gold breathing animation, and completion alerts.
class FocusTimerDialog extends StatefulWidget {
  final String taskTitle;
  final int initialMinutes;

  const FocusTimerDialog({
    super.key,
    this.taskTitle = 'Strategic Deep Work Block',
    this.initialMinutes = 25,
  });

  static Future<void> show(
    BuildContext context, {
    String taskTitle = 'Strategic Deep Work Block',
    int initialMinutes = 25,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (context) => FocusTimerDialog(
        taskTitle: taskTitle,
        initialMinutes: initialMinutes,
      ),
    );
  }

  @override
  State<FocusTimerDialog> createState() => _FocusTimerDialogState();
}

class _FocusTimerDialogState extends State<FocusTimerDialog>
    with SingleTickerProviderStateMixin {
  late int _totalSeconds;
  late int _remainingSeconds;
  Timer? _timer;
  bool _isRunning = false;
  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _totalSeconds = widget.initialMinutes * 60;
    _remainingSeconds = _totalSeconds;

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_remainingSeconds > 0) {
          setState(() => _remainingSeconds--);
        } else {
          timer.cancel();
          setState(() => _isRunning = false);
          _showCompletionAlert();
        }
      });
    }
  }

  void _resetTimer(int minutes) {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _totalSeconds = minutes * 60;
      _remainingSeconds = _totalSeconds;
    });
  }

  void _showCompletionAlert() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('⚡ Focus session concluded! Excellent strategic momentum.'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 3),
      ),
    );
  }

  String _formatTime(int totalSecs) {
    final m = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final s = (totalSecs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    final progress = _totalSeconds > 0
        ? (_totalSeconds - _remainingSeconds) / _totalSeconds
        : 0.0;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460.0),
        child: GlassCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          borderRadius: AppRadius.xlBorderRadius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8.0),
                          decoration: BoxDecoration(
                            color: goldColor.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.timer_outlined, size: 20.0, color: goldColor),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Deep Work Sentinel',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                'Protected Focus Block',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: subtextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 20.0, color: subtextColor),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Task Subject Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10.0),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.onyxBackground : AppColors.pearlBackground).withValues(alpha: 0.5),
                  borderRadius: AppRadius.mdBorderRadius,
                  border: Border.all(
                    color: goldColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bolt_rounded, size: 16.0, color: goldColor),
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: Text(
                        widget.taskTitle,
                        style: GoogleFonts.inter(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Circular Countdown Timer Display
              Stack(
                alignment: Alignment.center,
                children: [
                  // Animated Outer Glow
                  AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (context, child) {
                      return Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: _isRunning
                              ? [
                                  BoxShadow(
                                    color: goldColor.withValues(alpha: 0.15 + (_pulseCtrl.value * 0.18)),
                                    blurRadius: 36.0,
                                    spreadRadius: 4.0,
                                  ),
                                ]
                              : null,
                        ),
                      );
                    },
                  ),
                  // Progress Ring
                  SizedBox(
                    width: 190,
                    height: 190,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 5.0,
                      backgroundColor: goldColor.withValues(alpha: 0.12),
                      valueColor: AlwaysStoppedAnimation<Color>(goldColor),
                    ),
                  ),
                  // Inner Digits
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(_remainingSeconds),
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 44.0,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 3.0),
                        decoration: BoxDecoration(
                          color: (_isRunning ? const Color(0xFF4CAF50) : goldColor).withValues(alpha: 0.15),
                          borderRadius: AppRadius.pillBorderRadius,
                        ),
                        child: Text(
                          _isRunning ? 'ACTIVE FOCUS' : 'PAUSED',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: _isRunning ? const Color(0xFF4CAF50) : goldColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),

              // Quick Duration Pills
              Wrap(
                spacing: 8.0,
                runSpacing: 6.0,
                alignment: WrapAlignment.center,
                children: [
                  _DurationPill(
                    label: '15m Sprint',
                    selected: _totalSeconds == 15 * 60,
                    goldColor: goldColor,
                    isDark: isDark,
                    onTap: () => _resetTimer(15),
                  ),
                  _DurationPill(
                    label: '25m Standard',
                    selected: _totalSeconds == 25 * 60,
                    goldColor: goldColor,
                    isDark: isDark,
                    onTap: () => _resetTimer(25),
                  ),
                  _DurationPill(
                    label: '50m Deep Work',
                    selected: _totalSeconds == 50 * 60,
                    goldColor: goldColor,
                    isDark: isDark,
                    onTap: () => _resetTimer(50),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),

              // Action Buttons
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GoldButton(
                    text: _isRunning ? 'Pause Focus' : 'Start Focus',
                    icon: _isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    onPressed: _toggleTimer,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: subtextColor,
                      side: BorderSide(
                        color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.mdBorderRadius,
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16.0),
                    label: const Text('Reset Session'),
                    onPressed: () => _resetTimer(_totalSeconds ~/ 60),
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

class _DurationPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color goldColor;
  final bool isDark;
  final VoidCallback onTap;

  const _DurationPill({
    required this.label,
    required this.selected,
    required this.goldColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.pillBorderRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: selected
              ? goldColor.withValues(alpha: 0.18)
              : (isDark ? AppColors.onyxSurface : AppColors.pearlSurface),
          borderRadius: AppRadius.pillBorderRadius,
          border: Border.all(
            color: selected
                ? goldColor
                : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
            width: selected ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? goldColor
                : (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText),
          ),
        ),
      ),
    );
  }
}
