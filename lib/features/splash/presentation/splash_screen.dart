import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';
import 'package:hitech/shared/widgets/wordmark.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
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
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.splash,
    );

    // Monogram scale & pulse: 0ms -> 1200ms
    _monogramScale = Tween<double>(begin: 0.85, end: 1.05).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    // Glow aura intensity: 0ms -> 1400ms
    _glowOpacity = Tween<double>(begin: 0.15, end: 0.60).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.65, curve: Curves.easeInOut),
      ),
    );

    // Wordmark fade & subtle upward slide: 800ms -> 1700ms (0.36 to 0.77)
    _wordmarkFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.77, curve: Curves.easeOut),
      ),
    );

    _wordmarkSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.77, curve: Curves.easeOutCubic),
      ),
    );

    // Subtitle tagline fade: 1400ms -> 2000ms (0.63 to 0.90)
    _taglineFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.63, 0.90, curve: Curves.easeOut),
      ),
    );

    // When animation completes, transition to shell route
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          context.go('/briefing');
        }
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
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
                  // Gold Monogram with dynamic halo glow
                  Transform.scale(
                    scale: _monogramScale.value,
                    child: HMonogramLogo(
                      size: 96.0,
                      showGlow: true,
                      glowOpacity: _glowOpacity.value,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  // Wordmark reveal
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
                  // Tagline
                  FadeTransition(
                    opacity: _taglineFade,
                    child: Text(
                      'THE LUXURY OF INTELLIGENCE',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 3.5,
                        color: appTheme.primary,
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
