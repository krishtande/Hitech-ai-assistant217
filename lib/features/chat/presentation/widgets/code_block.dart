import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';
import 'package:flutter_highlight/themes/dracula.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:flutter_highlight/themes/nord.dart';
import 'package:flutter_highlight/themes/vs2015.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/theme/app_theme_id.dart';

/// Syntax-highlighted fenced code block with theme-adaptive styling and Copy button
class CodeBlock extends StatefulWidget {
  final String code;
  final String language;

  const CodeBlock({
    super.key,
    required this.code,
    this.language = 'plaintext',
  });

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  Map<String, TextStyle> _resolveHighlightTheme(AppThemeId themeId, bool isDark) {
    if (!isDark) {
      switch (themeId) {
        case AppThemeId.oceanPulse:
        case AppThemeId.emeraldMind:
          return githubTheme;
        default:
          return atomOneLightTheme;
      }
    }

    switch (themeId) {
      case AppThemeId.auroraMidnight:
      case AppThemeId.amethystSovereign:
      case AppThemeId.celestialOpal:
        return atomOneDarkTheme;
      case AppThemeId.emeraldMind:
      case AppThemeId.alpineMoss:
      case AppThemeId.cyberMatrix:
        return vs2015Theme;
      case AppThemeId.oceanPulse:
      case AppThemeId.arcticFrost:
      case AppThemeId.stealthTitanium:
        return nordTheme;
      case AppThemeId.roseNeon:
      case AppThemeId.sunsetEmber:
      case AppThemeId.tokyoNeon:
      case AppThemeId.crimsonObsidian:
      case AppThemeId.solarFlare:
        return draculaTheme;
      case AppThemeId.royalGold:
      case AppThemeId.saharaMirage:
        return atomOneDarkTheme;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final langLabel = widget.language.isEmpty ? 'code' : widget.language;
    final highlightTheme = _resolveHighlightTheme(appTheme.themeId, isDark);
    final bgColor = appTheme.surfaceHigh;
    final borderColor = appTheme.border;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: language label + copy button
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs + 2,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: borderColor),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  langLabel,
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: appTheme.mutedText,
                    letterSpacing: 0.8,
                  ),
                ),
                GestureDetector(
                  onTap: _copy,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _copied
                        ? Row(
                            key: const ValueKey('copied'),
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 13.0,
                                color: appTheme.primary,
                              ),
                              const SizedBox(width: 4.0),
                              Text(
                                'Copied!',
                                style: GoogleFonts.inter(
                                  fontSize: 11.0,
                                  color: appTheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            key: const ValueKey('copy'),
                            children: [
                              Icon(
                                Icons.copy_rounded,
                                size: 13.0,
                                color: appTheme.mutedText,
                              ),
                              const SizedBox(width: 4.0),
                              Text(
                                'Copy',
                                style: GoogleFonts.inter(
                                  fontSize: 11.0,
                                  color: appTheme.mutedText,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
          // Code body
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: HighlightView(
              widget.code,
              language: widget.language.isEmpty ? 'plaintext' : widget.language,
              theme: highlightTheme,
              padding: EdgeInsets.zero,
              textStyle: GoogleFonts.firaCode(
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
