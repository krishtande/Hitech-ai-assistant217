import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

class _OnboardingSlideData {
  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final List<(IconData, String)> highlights;

  const _OnboardingSlideData({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    required this.highlights,
  });
}

/// First-launch 3-slide Executive Onboarding tour (HiTech overview, Core Features, Privacy/Vault).
/// Saves `hasSeenOnboarding` flag persistently and respects Reduce Motion settings.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      eyebrow: 'SLIDE 1 OF 3 · WHAT IS HITECH',
      title: 'Meet HiTech — Your Sovereign AI Core',
      description:
          'Ek all-in-one personal intelligence workspace jo daily briefings, deep reasoning aur voice assistant ko ek jagah laata hai — online ya offline.',
      icon: Icons.auto_awesome_rounded,
      highlights: [
        (Icons.wb_sunny_outlined, 'Executive Daily Briefing & Market Pulse synthesis'),
        (Icons.translate_rounded, 'Smart Hindi, Hinglish & English AI + Voice Mode'),
        (Icons.cloud_off_rounded, 'Offline-first cached workspace jab internet na ho'),
      ],
    ),
    _OnboardingSlideData(
      eyebrow: 'SLIDE 2 OF 3 · CORE CAPABILITIES',
      title: 'Documents, Weekly Insights & Reminders',
      description:
          'PDF/TXT documents se exact page citations ke saath Q&A karein, weekly productivity charts dekhein aur natural language se reminders banayein.',
      icon: Icons.insights_rounded,
      highlights: [
        (Icons.description_outlined, 'Grounded Document Q&A with exact Source citations'),
        (Icons.picture_as_pdf_rounded, 'Weekly Report charts & branded Briefing PDF export'),
        (Icons.notifications_active_outlined, 'Smart Reminders ("kal 5 baje") & Calendar sync'),
      ],
    ),
    _OnboardingSlideData(
      eyebrow: 'SLIDE 3 OF 3 · PRIVACY & VAULT',
      title: 'Zero-Knowledge AES-256-GCM Vault',
      description:
          'Aapka confidential data hamesha aapke device par encrypted rehta hai — salted PIN lock, biometrics aur automatic lock cooldown ke saath.',
      icon: Icons.verified_user_rounded,
      highlights: [
        (Icons.lock_outline_rounded, '4-6 Digit salted hash PIN stored in Secure Storage'),
        (Icons.fingerprint_rounded, 'Fingerprint / Face unlock with seamless PIN fallback'),
        (Icons.timer_outlined, 'Auto-lock on background & inactivity timeouts'),
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(settingsControllerProvider.notifier).completeOnboarding();
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/briefing');
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _nextSlide(bool reduced) {
    if (_currentPage < _slides.length - 1) {
      final target = _currentPage + 1;
      if (reduced) {
        _pageController.jumpToPage(target);
      } else {
        _pageController.animateToPage(
          target,
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      _finishOnboarding();
    }
  }

  void _prevSlide(bool reduced) {
    if (_currentPage > 0) {
      final target = _currentPage - 1;
      if (reduced) {
        _pageController.jumpToPage(target);
      } else {
        _pageController.animateToPage(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context, ref);
    final isLast = _currentPage == _slides.length - 1;
    final orbPrimary = appTheme.orbColors.isNotEmpty ? appTheme.orbColors.first : appTheme.primary;
    final orbSecondary =
        appTheme.orbColors.length > 1 ? appTheme.orbColors[1] : appTheme.secondary;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: appTheme.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (appTheme.isDark)
            Positioned(
              top: -40,
              right: size.width * 0.12,
              child: RepaintBoundary(
                child: Container(
                  width: 460,
                  height: 460,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        orbPrimary.withValues(alpha: 0.18),
                        orbSecondary.withValues(alpha: 0.05),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760.0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 18.0),
                  child: Column(
                    children: [
                      // Top Header: Monogram + Skip button
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const HMonogramLogo(size: 36.0, showGlow: true),
                              const SizedBox(width: 10.0),
                              Text(
                                'HiTech',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 20.0,
                                  fontWeight: FontWeight.w700,
                                  color: appTheme.text,
                                ),
                              ),
                            ],
                          ),
                          TextButton(
                            key: const Key('onboarding_skip_button'),
                            onPressed: _finishOnboarding,
                            child: Text(
                              'Skip',
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: appTheme.mutedText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16.0),

                      // Main 3-Slide Carousel
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _slides.length,
                          onPageChanged: (index) => setState(() => _currentPage = index),
                          itemBuilder: (context, index) {
                            final slide = _slides[index];
                            return Center(
                              child: SingleChildScrollView(
                                child: GlassCard(
                                  padding: const EdgeInsets.all(28.0),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 72.0,
                                        height: 72.0,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: LinearGradient(
                                            colors: [
                                              appTheme.primary.withValues(alpha: 0.25),
                                              appTheme.secondary.withValues(alpha: 0.08),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          border: Border.all(
                                            color: appTheme.primary.withValues(alpha: 0.45),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Icon(
                                          slide.icon,
                                          size: 34.0,
                                          color: appTheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 18.0),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10.0,
                                          vertical: 4.0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: appTheme.primary.withValues(alpha: 0.12),
                                          borderRadius: AppRadius.pillBorderRadius,
                                          border: Border.all(
                                            color: appTheme.primary.withValues(alpha: 0.32),
                                          ),
                                        ),
                                        child: Text(
                                          slide.eyebrow,
                                          style: GoogleFonts.inter(
                                            fontSize: 10.0,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.0,
                                            color: appTheme.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14.0),
                                      Text(
                                        slide.title,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.playfairDisplay(
                                          fontSize: 24.0,
                                          fontWeight: FontWeight.w700,
                                          color: appTheme.text,
                                        ),
                                      ),
                                      const SizedBox(height: 10.0),
                                      Text(
                                        slide.description,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.inter(
                                          fontSize: 13.5,
                                          color: appTheme.mutedText,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 22.0),
                                      Column(
                                        children: slide.highlights.map((item) {
                                          return Container(
                                            margin: const EdgeInsets.only(bottom: 10.0),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14.0,
                                              vertical: 11.0,
                                            ),
                                            decoration: BoxDecoration(
                                              color: appTheme.surfaceHigh.withValues(alpha: 0.72),
                                              borderRadius: BorderRadius.circular(14.0),
                                              border: Border.all(color: appTheme.border),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(item.$1, color: appTheme.primary, size: 19.0),
                                                const SizedBox(width: 12.0),
                                                Expanded(
                                                  child: Text(
                                                    item.$2,
                                                    style: GoogleFonts.inter(
                                                      color: appTheme.text,
                                                      fontSize: 13.0,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 16.0),

                      // Page Indicator + Navigation Buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_currentPage > 0)
                            TextButton.icon(
                              onPressed: () => _prevSlide(reduced),
                              icon: Icon(Icons.arrow_back_rounded, size: 17.0, color: appTheme.text),
                              label: Text(
                                'Back',
                                style: GoogleFonts.inter(
                                  color: appTheme.text,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 82.0),

                          // Page Indicator Dots (clickable to jump directly to any slide)
                          Row(
                            key: const Key('onboarding_page_indicator'),
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(_slides.length, (i) {
                              final isActive = i == _currentPage;
                              return GestureDetector(
                                onTap: () {
                                  if (reduced) {
                                    _pageController.jumpToPage(i);
                                  } else {
                                    _pageController.animateToPage(
                                      i,
                                      duration: const Duration(milliseconds: 300),
                                      curve: Curves.easeOutCubic,
                                    );
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: MotionHelper.duration(reduced, AppDurations.fast),
                                  curve: MotionHelper.curve(reduced),
                                  margin: const EdgeInsets.symmetric(horizontal: 4.0),
                                  width: isActive ? 24.0 : 8.0,
                                  height: 8.0,
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? appTheme.primary
                                        : appTheme.mutedText.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(4.0),
                                  ),
                                ),
                              );
                            }),
                          ),

                          GoldButton(
                            text: isLast ? 'Get Started' : 'Next',
                            icon: isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                            height: 44.0,
                            onPressed: () => _nextSlide(reduced),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
