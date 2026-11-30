import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/chat/presentation/widgets/code_block.dart';

/// Renders markdown content using design system tokens.
/// Delegates fenced code blocks to [CodeBlock] for syntax highlighting.
class MessageMarkdown extends StatelessWidget {
  final String data;
  final bool isStreaming;
  final void Function(String text, String? href, String title)? onTapLink;

  const MessageMarkdown({
    super.key,
    required this.data,
    this.isStreaming = false,
    this.onTapLink,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textColor = theme.text;
    final mutedColor = theme.mutedText;
    final accentColor = theme.primary;

    return MarkdownBody(
      data: data,
      selectable: false,
      softLineBreak: true,
      onTapLink: onTapLink,
      sizedImageBuilder: (config) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: accentColor.withValues(alpha: 0.35), width: 1.2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Image.network(
                AppBackendConfig.resolveMediaUrl(config.uri.toString()),
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 240,
                    color: theme.surfaceHigh,
                    alignment: Alignment.center,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 120,
                  color: theme.surfaceHigh,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.broken_image_rounded, color: theme.mutedText),
                      const SizedBox(width: 8),
                      Text('Image preview unavailable', style: TextStyle(color: theme.mutedText, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      builders: {
        'code': _CodeBlockBuilder(),
      },
      styleSheet: MarkdownStyleSheet(
        p: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 15.0,
          height: 1.65,
          color: textColor,
        )),
        a: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: accentColor,
          decoration: TextDecoration.underline,
        )),
        strong: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 15.0,
          fontWeight: FontWeight.w700,
          color: accentColor,
        )),
        em: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 15.0,
          fontStyle: FontStyle.italic,
          color: textColor,
        )),
        h1: AppTheme.withDevanagariFallback(GoogleFonts.playfairDisplay(
          fontSize: 22.0,
          fontWeight: FontWeight.w700,
          color: textColor,
        )),
        h2: AppTheme.withDevanagariFallback(GoogleFonts.playfairDisplay(
          fontSize: 19.0,
          fontWeight: FontWeight.w700,
          color: textColor,
        )),
        h3: AppTheme.withDevanagariFallback(GoogleFonts.playfairDisplay(
          fontSize: 16.0,
          fontWeight: FontWeight.w600,
          color: textColor,
        )),
        listBullet: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 15.0,
          color: accentColor,
        )),
        tableBody: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 13.5,
          color: textColor,
        )),
        tableHead: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        )),
        blockquote: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 14.5,
          fontStyle: FontStyle.italic,
          color: mutedColor,
        )),
        code: GoogleFonts.firaCode(
          fontSize: 13.5,
          backgroundColor: theme.surfaceHigh,
          color: theme.primary,
        ),
        codeblockDecoration: const BoxDecoration(color: Colors.transparent),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: theme.border,
            ),
          ),
        ),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: accentColor,
              width: 3.0,
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom builder that routes fenced code blocks to [CodeBlock]
class _CodeBlockBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    dynamic element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final language = element.attributes['class']
            ?.replaceFirst('language-', '')
            .trim() ??
        '';
    final code = element.textContent.trimRight();
    return CodeBlock(code: code, language: language);
  }
}
