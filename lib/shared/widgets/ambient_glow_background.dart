import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

/// Atmospheric subtle living background glow that gently pulses behind surfaces.
/// Uses the active color theme's glow tokens and respects reduced-motion and user toggles.
class AmbientGlowBackground extends ConsumerStatefulWidget {
  final Widget child;

  const AmbientGlowBackground({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<AmbientGlowBackground> createState() => _AmbientGlowBackgroundState();
}

class _AmbientGlowBackgroundState extends ConsumerState<AmbientGlowBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);

    _pulseAnim = CurvedAnimation(
      parent: _glowCtrl,
      curve: Curves.easeInOutSine,
    );
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final isReducedMotion = MediaQuery.of(context).disableAnimations;

    if (!settings.ambientGlowEnabled || isReducedMotion) {
      return widget.child;
    }

    final appTheme = context.appTheme;
    final glow = appTheme.glowColor;
    final isDark = appTheme.isDark;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulseAnim,
        builder: (context, child) {
          final pulse = _pulseAnim.value;
          final alpha = (isDark ? 0.035 : 0.020) + (pulse * 0.030);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Base dark obsidian background in dark mode
              if (isDark)
                Container(
                  color: const Color(0xFF0E0F14),
                ),
              // Living radial gradient with theme color
              Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.3 + (pulse * 0.6), -0.5 + (pulse * 0.3)),
                    radius: 1.2 + (pulse * 0.2),
                    colors: [
                      glow.withValues(alpha: alpha),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.8],
                  ),
                ),
              ),
              // Warm diffused amber atmospheric backlighting matching reference UI
              Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.10, -0.20),
                    radius: 1.2,
                    colors: [
                      const Color(0xFFF97316).withValues(alpha: isDark ? 0.085 : 0.03),
                      const Color(0xFFE26D34).withValues(alpha: isDark ? 0.045 : 0.015),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.45, 0.85],
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}
