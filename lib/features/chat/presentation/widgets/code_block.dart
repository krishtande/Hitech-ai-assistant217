import 'dart:async';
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

/// Syntax-highlighted fenced code block with language label, horizontal scroll, and Copy button.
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
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    _copiedTimer?.cancel();
    setState(() => _copied = true);
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Map<String, TextStyle> _resolveHighlightTheme(AppThemeId themeId, bool isDark) {
    Map<String, TextStyle> base;
    if (!isDark) {
      switch (themeId) {
        case AppThemeId.oceanPulse:
        case AppThemeId.emeraldMind:
          base = githubTheme;
        default:
          base = atomOneLightTheme;
      }
    } else {
      switch (themeId) {
        case AppThemeId.auroraMidnight:
        case AppThemeId.amethystSovereign:
        case AppThemeId.celestialOpal:
          base = atomOneDarkTheme;
        case AppThemeId.emeraldMind:
        case AppThemeId.alpineMoss:
        case AppThemeId.cyberMatrix:
          base = vs2015Theme;
        case AppThemeId.oceanPulse:
        case AppThemeId.arcticFrost:
        case AppThemeId.stealthTitanium:
          base = nordTheme;
        case AppThemeId.roseNeon:
        case AppThemeId.sunsetEmber:
        case AppThemeId.tokyoNeon:
        case AppThemeId.crimsonObsidian:
        case AppThemeId.solarFlare:
          base = draculaTheme;
        case AppThemeId.royalGold:
        case AppThemeId.saharaMirage:
          base = atomOneDarkTheme;
      }
    }

    final cleanTheme = Map<String, TextStyle>.from(base);
    final rootStyle = cleanTheme['root'];
    if (rootStyle != null) {
      cleanTheme['root'] = rootStyle.copyWith(backgroundColor: Colors.transparent);
    }
    return cleanTheme;
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final cleanLang = widget.language.trim();
    final langLabel = cleanLang.isEmpty ? 'code' : cleanLang;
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
              color: appTheme.surface.withValues(alpha: 0.45),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.md - 1),
              ),
              border: Border(
                bottom: BorderSide(color: borderColor),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  key: const Key('code_block_language_label'),
                  padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                  decoration: BoxDecoration(
                    color: appTheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(5.0),
                  ),
                  child: Text(
                    langLabel,
                    style: GoogleFonts.firaCode(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w600,
                      color: appTheme.mutedText,
                    ),
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('code_block_copy_button'),
                    onTap: _copy,
                    borderRadius: BorderRadius.circular(6.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: _copied
                            ? Row(
                                key: const ValueKey('copied'),
                                mainAxisSize: MainAxisSize.min,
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
                                mainAxisSize: MainAxisSize.min,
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
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Horizontally scrollable syntax-highlighted code body
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: HighlightView(
              widget.code,
              language: cleanLang.isEmpty ? 'plaintext' : cleanLang,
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
