import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/chat/presentation/widgets/code_block.dart';

/// Renders markdown content (tables, lists, inline code, blockquotes, and fenced code blocks)
/// using design system tokens. Delegates `<pre>` fenced code blocks cleanly to [CodeBlock]
/// while keeping inline `` `code` `` styled inline inside paragraphs, lists, and table cells.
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
      listItemCrossAxisAlignment: MarkdownListItemCrossAxisAlignment.start,
      onTapLink: onTapLink,
      sizedImageBuilder: (config) {
        final rawUri = config.uri.toString();
        Widget imageWidget;
        if (rawUri.startsWith('data:image/') && rawUri.contains(';base64,')) {
          try {
            final b64Part = rawUri.split(';base64,').last.trim();
            final bytes = base64Decode(b64Part);
            imageWidget = Image.memory(
              bytes,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => _buildBrokenImage(theme),
            );
          } catch (_) {
            imageWidget = _buildBrokenImage(theme);
          }
        } else {
          imageWidget = Image.network(
            AppBackendConfig.resolveMediaUrl(rawUri),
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
            errorBuilder: (context, error, stackTrace) => _buildBrokenImage(theme),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              decoration: BoxDecoration(
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.35),
                  width: 1.2,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: imageWidget,
            ),
          ),
        );
      },
      builders: {
        'code': _CodeBlockBuilder(),
      },
      styleSheet: MarkdownStyleSheet(
        blockSpacing: 10.0,
        listIndent: 22.0,
        listBulletPadding: const EdgeInsets.only(right: 6.0),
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
          color: textColor,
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
          fontWeight: FontWeight.w600,
          color: accentColor,
        )),
        tableBody: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 13.5,
          height: 1.45,
          color: textColor,
        )),
        tableHead: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        )),
        tableHeadAlign: TextAlign.left,
        tableColumnWidth: const IntrinsicColumnWidth(),
        tableBorder: TableBorder.all(
          color: theme.border,
          width: 1.0,
        ),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: 12.0,
          vertical: 8.0,
        ),
        tableCellsDecoration: BoxDecoration(
          color: theme.surfaceHigh.withValues(alpha: 0.45),
        ),
        tablePadding: const EdgeInsets.symmetric(vertical: 6.0),
        tableVerticalAlignment: TableCellVerticalAlignment.middle,
        blockquote: AppTheme.withDevanagariFallback(GoogleFonts.inter(
          fontSize: 14.5,
          height: 1.55,
          fontStyle: FontStyle.italic,
          color: mutedColor,
        )),
        blockquotePadding: const EdgeInsets.symmetric(
          horizontal: 12.0,
          vertical: 8.0,
        ),
        blockquoteDecoration: BoxDecoration(
          color: theme.surfaceHigh.withValues(alpha: 0.5),
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(8.0),
            bottomRight: Radius.circular(8.0),
          ),
          border: Border(
            left: BorderSide(
              color: accentColor,
              width: 3.0,
            ),
          ),
        ),
        code: GoogleFonts.firaCode(
          fontSize: 13.0,
          backgroundColor: theme.surfaceHigh,
          color: theme.primary,
        ),
        codeblockPadding: EdgeInsets.zero,
        codeblockDecoration: const BoxDecoration(color: Colors.transparent),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: theme.border,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrokenImage(AppThemeExtension theme) {
    return Container(
      height: 120,
      color: theme.surfaceHigh,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image_rounded, color: theme.mutedText),
          const SizedBox(width: 8),
          Text(
            'Image preview unavailable',
            style: TextStyle(color: theme.mutedText, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Routes fenced/multiline code blocks to [CodeBlock] while returning `null`
/// for inline `` `code` `` spans so they remain inline inside text, lists, and tables.
class _CodeBlockBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    dynamic element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final rawClass = element.attributes['class']?.toString() ?? '';
    final hasLanguage = rawClass.startsWith('language-');
    final rawText = element.textContent?.toString() ?? '';
    final isFencedOrBlock = hasLanguage || rawText.contains('\n');
    if (!isFencedOrBlock) {
      return null;
    }
    final language = rawClass.replaceFirst('language-', '').trim();
    final code = rawText.trimRight();
    return CodeBlock(code: code, language: language);
  }
}
