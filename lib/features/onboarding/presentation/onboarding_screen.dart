import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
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

/// First-launch 4-slide HiTech Onboarding tour (Overview, Features, Privacy/Vault, Optional Gemini Key).
/// Saves `hasSeenOnboarding` flag persistently and respects Reduce Motion settings.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _geminiKeyController = TextEditingController();
  int _currentPage = 0;
  bool _obscureKey = true;
  bool _isSaving = false;
  String? _keyError;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      eyebrow: 'SLIDE 1 OF 4 · WELCOME TO HITECH',
      title: 'Meet HiTech — Your Everyday AI Companion',
      description:
          'Ek simple, fast personal AI workspace jo daily briefings, Q&A aur voice assistant ko ek jagah laata hai — online ya offline.',
      icon: Icons.auto_awesome_rounded,
      highlights: [
        (Icons.wb_sunny_outlined, 'HiTech Daily Briefing & live Forex / Market updates'),
        (Icons.translate_rounded, 'Natural Hindi, Hinglish & English AI + Voice Mode'),
        (Icons.cloud_off_rounded, 'Works cleanly even offline with on-device fallback'),
      ],
    ),
    _OnboardingSlideData(
      eyebrow: 'SLIDE 2 OF 4 · CORE CAPABILITIES',
      title: 'Documents, Weekly Insights & Reminders',
      description:
          'PDF/TXT documents se exact page citations ke saath Q&A karein, weekly productivity charts dekhein aur natural language se reminders banayein.',
      icon: Icons.insights_rounded,
      highlights: [
        (Icons.description_outlined, 'Grounded Document Q&A with exact Source page citations'),
        (Icons.picture_as_pdf_rounded, 'Weekly Report charts & branded Briefing PDF export'),
        (Icons.notifications_active_outlined, 'Smart Reminders ("kal 5 baje") & Calendar sync'),
      ],
    ),
    _OnboardingSlideData(
      eyebrow: 'SLIDE 3 OF 4 · PRIVACY & VAULT',
      title: 'Private AES-256-GCM Local Vault',
      description:
          'Aapka confidential data hamesha aapke device par encrypted rehta hai — salted PIN lock, biometrics aur zero cloud upload ke saath.',
      icon: Icons.verified_user_rounded,
      highlights: [
        (Icons.lock_outline_rounded, '4-6 Digit salted hash PIN stored in Secure Storage'),
        (Icons.fingerprint_rounded, 'Fingerprint / Face unlock with seamless PIN fallback'),
        (Icons.timer_outlined, 'Auto-lock on background & strict zero-cloud isolation'),
      ],
    ),
    _OnboardingSlideData(
      eyebrow: 'SLIDE 4 OF 4 · OPTIONAL GEMINI KEY',
      title: 'Connect Free Gemini AI (Optional)',
      description:
          'Live answers, web search, aur Image Studio ke liye apni free Gemini key add karein — ya Skip karke offline AI ke saath shuru karein.',
      icon: Icons.vpn_key_outlined,
      highlights: [],
    ),
  ];

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsControllerProvider);
    _nameController.text = settings.userName;
    _geminiKeyController.text = settings.geminiApiKey;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _geminiKeyController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    if (_isSaving) return;
    final key = _geminiKeyController.text.trim();
    if (key.isNotEmpty && (!key.startsWith('AIza') || key.length < 20)) {
      setState(() {
        _keyError = 'Gemini keys usually start with "AIza..." (leave blank to skip).';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _keyError = null;
    });

    try {
      final ctrl = ref.read(settingsControllerProvider.notifier);
      final name = _nameController.text.trim();
      if (name.isNotEmpty) {
        await ctrl.setUserName(name);
      }
      if (key.isNotEmpty) {
        await ctrl.setGeminiApiKey(key);
      }
      await ctrl.completeOnboarding();
      if (!mounted) return;
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/briefing');
      } else {
        Navigator.of(context).maybePop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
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

                      // Main 4-Slide Carousel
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
                                  padding: const EdgeInsets.all(24.0),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 68.0,
                                        height: 68.0,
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
                                          size: 32.0,
                                          color: appTheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 16.0),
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
                                      const SizedBox(height: 12.0),
                                      Text(
                                        slide.title,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.playfairDisplay(
                                          fontSize: 22.0,
                                          fontWeight: FontWeight.w700,
                                          color: appTheme.text,
                                        ),
                                      ),
                                      const SizedBox(height: 8.0),
                                      Text(
                                        slide.description,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.inter(
                                          fontSize: 13.0,
                                          color: appTheme.mutedText,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 18.0),
                                      if (index == 0) ...[
                                        TextField(
                                          key: const Key('onboarding_name_input'),
                                          controller: _nameController,
                                          style: GoogleFonts.inter(
                                            color: appTheme.text,
                                            fontSize: 13.5,
                                          ),
                                          decoration: InputDecoration(
                                            labelText: 'Your Name (optional, for personal greeting)',
                                            labelStyle: GoogleFonts.inter(
                                              color: appTheme.mutedText,
                                              fontSize: 12.5,
                                            ),
                                            hintText: 'e.g. Krish',
                                            prefixIcon: Icon(Icons.person_outline_rounded, color: appTheme.primary),
                                            filled: true,
                                            fillColor: appTheme.surfaceHigh.withValues(alpha: 0.7),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12.0),
                                              borderSide: BorderSide(color: appTheme.border),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14.0),
                                      ],
                                      if (index == 3) ...[
                                        _buildGeminiStepGuide(context, appTheme),
                                        const SizedBox(height: 12.0),
                                        TextField(
                                          key: const Key('onboarding_gemini_key_input'),
                                          controller: _geminiKeyController,
                                          obscureText: _obscureKey,
                                          onChanged: (_) {
                                            if (_keyError != null) {
                                              setState(() => _keyError = null);
                                            }
                                          },
                                          style: GoogleFonts.firaCode(
                                            color: appTheme.text,
                                            fontSize: 12.5,
                                          ),
                                          decoration: InputDecoration(
                                            labelText: 'Gemini API Key (Optional)',
                                            labelStyle: GoogleFonts.inter(
                                              color: appTheme.mutedText,
                                              fontSize: 12.5,
                                            ),
                                            hintText: 'AIzaSy...',
                                            errorText: _keyError,
                                            prefixIcon: Icon(Icons.vpn_key_outlined, color: appTheme.primary),
                                            suffixIcon: IconButton(
                                              icon: Icon(
                                                _obscureKey
                                                    ? Icons.visibility_outlined
                                                    : Icons.visibility_off_outlined,
                                                size: 18.0,
                                                color: appTheme.mutedText,
                                              ),
                                              onPressed: () => setState(() => _obscureKey = !_obscureKey),
                                            ),
                                            filled: true,
                                            fillColor: appTheme.surfaceHigh.withValues(alpha: 0.7),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(12.0),
                                              borderSide: BorderSide(color: appTheme.border),
                                            ),
                                          ),
                                        ),
                                      ] else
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

                      const SizedBox(height: 12.0),

                      // Page Indicator + Navigation Buttons (responsive on narrow phones)
                      LayoutBuilder(
                        builder: (context, navConstraints) {
                          final dots = Row(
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
                                  margin: const EdgeInsets.symmetric(horizontal: 3.0),
                                  width: isActive ? 20.0 : 8.0,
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
                          );

                          final backBtn = _currentPage > 0
                              ? TextButton.icon(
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
                              : const SizedBox.shrink();

                          final nextBtn = GoldButton(
                            text: _isSaving
                                ? 'Saving...'
                                : (isLast ? 'Get Started' : 'Next'),
                            icon: isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                            height: 44.0,
                            onPressed: _isSaving ? null : () => _nextSlide(reduced),
                          );

                          if (navConstraints.maxWidth < 400) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Center(child: dots),
                                const SizedBox(height: 10.0),
                                SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8.0,
                                    runSpacing: 8.0,
                                    children: [
                                      backBtn,
                                      nextBtn,
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }

                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (_currentPage > 0) backBtn else const SizedBox(width: 64.0),
                              Expanded(child: Center(child: dots)),
                              nextBtn,
                            ],
                          );
                        },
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

  Widget _buildGeminiStepGuide(BuildContext context, dynamic appTheme) {
    const steps = [
      'Open Google AI Studio (free tier — no card required)',
      'Tap "Create API Key" and copy the AIzaSy... token',
      'Paste it below — or leave blank to start in Offline mode',
    ];
    return Container(
      key: const Key('onboarding_gemini_3step_help'),
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: appTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...List.generate(steps.length, (i) {
            return Padding(
              padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 8.0 : 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20.0,
                    height: 20.0,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: appTheme.primary.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: appTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: GoogleFonts.inter(
                        color: appTheme.text,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 10.0),
          InkWell(
            onTap: () => openExternalSignalUrl(
              context,
              'https://aistudio.google.com/apikey',
            ),
            borderRadius: BorderRadius.circular(8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.open_in_new_rounded, size: 15.0, color: appTheme.primary),
                const SizedBox(width: 6.0),
                Flexible(
                  child: Text(
                    'Open aistudio.google.com/apikey',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w700,
                      color: appTheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
