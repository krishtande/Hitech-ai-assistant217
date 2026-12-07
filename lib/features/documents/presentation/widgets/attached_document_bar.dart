import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/documents/models/attached_document.dart';

/// Luxury Glassmorphic bar displayed when a document is attached to the chat composer
class AttachedDocumentBar extends StatelessWidget {
  final AttachedDocument document;
  final VoidCallback onRemove;
  final Function(String actionPrompt)? onQuickAction;

  const AttachedDocumentBar({
    super.key,
    required this.document,
    required this.onRemove,
    this.onQuickAction,
  });

  IconData _getIconForExtension(String ext) {
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'docx':
        return Icons.description_rounded;
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
        return Icons.image_rounded;
      default:
        return Icons.article_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final bgColor = isDark
        ? AppColors.onyxSurfaceElevated.withValues(alpha: 0.9)
        : AppColors.pearlSurfaceElevated.withValues(alpha: 0.95);
    final borderColor = isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: isDark
            ? AppShadows.goldAura(opacity: 0.08, blur: 16)
            : AppShadows.cardShadow(opacity: 0.06),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // File type icon with gold accent
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs + 2),
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.15),
                  borderRadius: AppRadius.smBorderRadius,
                ),
                child: Icon(
                  _getIconForExtension(document.extension),
                  color: goldColor,
                  size: 20.0,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),

              // File info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      document.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          '${document.formattedSize} • ${document.pageCount} ${document.pageCount == 1 ? 'page' : 'pages'}',
                          style: GoogleFonts.inter(
                            fontSize: 11.0,
                            color: subtextColor,
                          ),
                        ),
                        if (document.chunks.isNotEmpty) ...[
                          Text(
                            ' • ${document.chunks.length} chunks indexed',
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              color: goldColor.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // On-device privacy indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.1),
                  borderRadius: AppRadius.pillBorderRadius,
                  border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 11.0,
                      color: goldColor,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'ON-DEVICE',
                      style: GoogleFonts.inter(
                        fontSize: 9.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: goldColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),

              // Remove button
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18.0),
                color: subtextColor,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onRemove,
                tooltip: 'Remove document',
              ),
            ],
          ),

          // Quick Action suggestions on this document
          if (onQuickAction != null) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildQuickActionChip(
                    context,
                    label: '⚡ Summarize',
                    prompt: 'Summarize the attached document with a clear summary, top 3 key takeaways, and page citations.',
                    goldColor: goldColor,
                    textColor: textColor,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildQuickActionChip(
                    context,
                    label: '🎯 Action Items',
                    prompt: 'Extract all actionable tasks, deliverables, and commitments from this document.',
                    goldColor: goldColor,
                    textColor: textColor,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildQuickActionChip(
                    context,
                    label: '💡 Explain Simply',
                    prompt: 'Explain the core concepts and arguments of this document in clear, simple terms.',
                    goldColor: goldColor,
                    textColor: textColor,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildQuickActionChip(
                    context,
                    label: '🃏 Key Flashcards',
                    prompt: 'Generate 5 high-yield flashcards (Q&A pairs) from this document with page references.',
                    goldColor: goldColor,
                    textColor: textColor,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickActionChip(
    BuildContext context, {
    required String label,
    required String prompt,
    required Color goldColor,
    required Color textColor,
  }) {
    return InkWell(
      onTap: () => onQuickAction?.call(prompt),
      borderRadius: BorderRadius.circular(12.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
        decoration: BoxDecoration(
          color: goldColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: goldColor.withValues(alpha: 0.25), width: 0.8),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.0,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
      ),
    );
  }
}
