import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

/// Styled executive crash boundary screen displaying isolated errors and recovery options
class HiTechErrorScreen extends StatefulWidget {
  final FlutterErrorDetails? details;
  final Object? error;
  final StackTrace? stackTrace;
  final VoidCallback onRestart;

  const HiTechErrorScreen({
    super.key,
    this.details,
    this.error,
    this.stackTrace,
    required this.onRestart,
  });

  @override
  State<HiTechErrorScreen> createState() => _HiTechErrorScreenState();
}

class _HiTechErrorScreenState extends State<HiTechErrorScreen> {
  bool _showDetails = false;

  String get _errorMessage =>
      widget.details?.exceptionAsString() ??
      widget.error?.toString() ??
      'An unexpected runtime exception was isolated.';

  String get _fullStack =>
      widget.details?.stack?.toString() ??
      widget.stackTrace?.toString() ??
      'No stack trace available.';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF0A0A0C),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680.0),
              child: GlassCard(
                blur: 24.0,
                padding: const EdgeInsets.all(AppSpacing.xxl),
                borderRadius: AppRadius.xlBorderRadius,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Brand Monogram
                    const HMonogramLogo(size: 48.0, showGlow: true),
                    const SizedBox(height: AppSpacing.lg),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC62828).withValues(alpha: 0.15),
                        borderRadius: AppRadius.pillBorderRadius,
                        border: Border.all(color: const Color(0xFFC62828).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        'FAULT ISOLATION SENTINEL',
                        style: GoogleFonts.inter(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: const Color(0xFFEF5350),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    Text(
                      'HiTech Core Guard Active',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 24.0,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ivoryText,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    Text(
                      'An unexpected execution exception was safely intercepted. Your local SQLite databases, cognitive memories, and encrypted Private Vault keys remain intact.',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.mutedGreyText,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // Diagnostic message preview
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: AppRadius.mdBorderRadius,
                        border: Border.all(color: AppColors.goldBorderDark),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'ERROR TELEMETRY',
                                style: GoogleFonts.firaCode(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.champagneGold,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => setState(() => _showDetails = !_showDetails),
                                child: Text(
                                  _showDetails ? 'Hide Stack' : 'Show Stack',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: AppColors.champagneGold,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6.0),
                          SelectableText(
                            _errorMessage,
                            style: GoogleFonts.firaCode(
                              fontSize: 12.0,
                              color: AppColors.ivoryText,
                            ),
                          ),
                          if (_showDetails) ...[
                            const SizedBox(height: AppSpacing.sm),
                            const Divider(color: Colors.white10),
                            const SizedBox(height: AppSpacing.sm),
                            SelectableText(
                              _fullStack,
                              style: GoogleFonts.firaCode(
                                fontSize: 10.5,
                                color: AppColors.mutedGreyText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Recovery actions
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GhostButton(
                          text: 'Copy Diagnostic Log',
                          icon: Icons.copy_rounded,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(
                              text: 'HiTech Crash Telemetry:\n\nError: $_errorMessage\n\nStack:\n$_fullStack',
                            ));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Diagnostic log copied to clipboard'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: AppSpacing.md),
                        GoldButton(
                          text: 'Restart Application',
                          icon: Icons.refresh_rounded,
                          onPressed: widget.onRestart,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
