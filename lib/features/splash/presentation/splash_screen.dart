import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';
import 'package:hitech/shared/widgets/wordmark.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _monogramScale;
  late Animation<double> _glowOpacity;
  late Animation<double> _wordmarkFade;
  late Animation<Offset> _wordmarkSlide;
  late Animation<double> _taglineFade;

  @override
  void initState() {
    super.initState();
    final initialReduced = ref.read(settingsControllerProvider).reduceMotion;

    _controller = AnimationController(
      vsync: this,
      duration: initialReduced ? const Duration(milliseconds: 80) : AppDurations.splash,
    );

    _monogramScale = Tween<double>(begin: initialReduced ? 1.0 : 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _glowOpacity = Tween<double>(begin: 0.25, end: 0.60).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.65, curve: Curves.easeInOut),
      ),
    );

    _wordmarkFade = Tween<double>(begin: initialReduced ? 1.0 : 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.77, curve: Curves.easeOut),
      ),
    );

    _wordmarkSlide = Tween<Offset>(
      begin: initialReduced ? Offset.zero : const Offset(0.0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.77, curve: Curves.easeOutCubic),
      ),
    );

    _taglineFade = Tween<double>(begin: initialReduced ? 1.0 : 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.63, 0.90, curve: Curves.easeOut),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _navigateNext();
      }
    });

    _controller.forward();
  }

  Future<void> _navigateNext() async {
    // Wait briefly if persisted onboarding preference hasn't finished initial load yet
    for (int i = 0; i < 10; i++) {
      if (!mounted) return;
      if (ref.read(settingsControllerProvider).isLoaded) break;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    if (!mounted) return;
    final seenOnboarding = ref.read(settingsControllerProvider).hasSeenOnboarding;
    GoRouter.maybeOf(context)?.go(seenOnboarding ? '/briefing' : '/onboarding');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context, ref);
    final bgGradient = RadialGradient(
      center: const Alignment(0.0, -0.15),
      radius: 1.2,
      colors: [
        appTheme.surfaceHigh,
        appTheme.surface,
        appTheme.bg,
      ],
      stops: const [0.0, 0.55, 1.0],
    );

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: bgGradient),
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.scale(
                    scale: reduced ? 1.0 : _monogramScale.value,
                    child: HMonogramLogo(
                      size: 96.0,
                      showGlow: true,
                      glowOpacity: reduced ? 0.5 : _glowOpacity.value,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeTransition(
                    opacity: _wordmarkFade,
                    child: SlideTransition(
                      position: _wordmarkSlide,
                      child: const Wordmark(
                        fontSize: 34.0,
                        showMonogram: false,
                        letterSpacing: 4.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: Text(
                      'THE POWER OF INTELLIGENCE',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 3.5,
                        color: appTheme.mutedText,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
