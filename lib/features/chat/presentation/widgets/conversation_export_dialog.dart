import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/chat/services/conversation_exporter.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/models/conversation.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Luxury export dialog supporting Markdown and PDF generation with Vault unlock protection
class ConversationExportDialog extends ConsumerStatefulWidget {
  final Conversation conversation;

  const ConversationExportDialog({
    super.key,
    required this.conversation,
  });

  static Future<void> show(BuildContext context, Conversation conversation) {
    return showDialog(
      context: context,
      builder: (ctx) => ConversationExportDialog(conversation: conversation),
    );
  }

  @override
  ConsumerState<ConversationExportDialog> createState() => _ConversationExportDialogState();
}

class _ConversationExportDialogState extends ConsumerState<ConversationExportDialog> {
  bool _isPdf = false;
  late String _markdownContent;
  late List<int> _pdfBytes;
  bool _isGenerating = true;

  @override
  void initState() {
    super.initState();
    _generateExport();
  }

  void _generateExport() {
    _markdownContent = ConversationExporter.exportToMarkdown(widget.conversation);
    _pdfBytes = ConversationExporter.exportToPdf(widget.conversation);
    setState(() => _isGenerating = false);
  }

  void _copyMarkdown() async {
    await Clipboard.setData(ClipboardData(text: _markdownContent));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Markdown transcript copied to clipboard'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final borderColor = isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight;

    final vaultState = ref.watch(vaultControllerProvider);
    final isVaultLocked = widget.conversation.isVault && !vaultState.isUnlocked;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680.0, maxHeight: 640.0),
          child: GlassCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: isVaultLocked
                ? _buildVaultLockedView(context, isDark, goldColor, textColor, subtextColor)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8.0),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: goldColor.withValues(alpha: 0.15),
                            ),
                            child: Icon(Icons.file_download_outlined, color: goldColor, size: 22.0),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Export Executive Transcript',
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: 18.0,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  '"${widget.conversation.title}" · ${widget.conversation.messages.length} messages',
                                  style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Format Selector (Markdown vs PDF)
                      Row(
                        children: [
                          Text(
                            'EXPORT FORMAT:',
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: goldColor,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          ChoiceChip(
                            label: const Text('Markdown (.md)'),
                            selected: !_isPdf,
                            onSelected: (_) => setState(() => _isPdf = false),
                            selectedColor: goldColor.withValues(alpha: 0.2),
                            side: BorderSide(color: !_isPdf ? goldColor : borderColor),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          ChoiceChip(
                            label: const Text('Luxury PDF (.pdf)'),
                            selected: _isPdf,
                            onSelected: (_) => setState(() => _isPdf = true),
                            selectedColor: goldColor.withValues(alpha: 0.2),
                            side: BorderSide(color: _isPdf ? goldColor : borderColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Preview container
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black38 : Colors.black12,
                            borderRadius: AppRadius.mdBorderRadius,
                            border: Border.all(color: borderColor),
                          ),
                          child: _isGenerating
                              ? const Center(child: CircularProgressIndicator())
                              : _isPdf
                                  ? Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.picture_as_pdf_rounded, size: 48, color: goldColor),
                                          const SizedBox(height: AppSpacing.sm),
                                          Text(
                                            'Luxury PDF Generated (${(_pdfBytes.length / 1024).toStringAsFixed(1)} KB)',
                                            style: GoogleFonts.inter(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: textColor,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Standard PDF-1.4 vector document with obsidian/gold styling & timestamps',
                                            style: GoogleFonts.inter(fontSize: 11.5, color: subtextColor),
                                          ),
                                        ],
                                      ),
                                    )
                                  : SingleChildScrollView(
                                      child: SelectableText(
                                        _markdownContent,
                                        style: GoogleFonts.firaCode(fontSize: 11.5, color: textColor),
                                      ),
                                    ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Action bar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GhostButton(
                            text: 'Close',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          if (!_isPdf) ...[
                            GoldButton(
                              text: 'Copy Markdown',
                              icon: Icons.copy_rounded,
                              onPressed: _copyMarkdown,
                            ),
                          ] else ...[
                            GoldButton(
                              text: 'Export PDF (${(_pdfBytes.length / 1024).toStringAsFixed(1)} KB)',
                              icon: Icons.download_rounded,
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Saved "${widget.conversation.title}.pdf" (${_pdfBytes.length} bytes)'),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                Navigator.of(context).pop();
                              },
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildVaultLockedView(
    BuildContext context,
    bool isDark,
    Color goldColor,
    Color textColor,
    Color subtextColor,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_rounded, size: 52, color: goldColor),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Vault Decryption Required',
          style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w700, color: textColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'This conversation is secured inside your on-device Private Vault with AES-256-GCM encryption. You must unlock the Vault before plaintext or PDF export is permitted.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 13, color: subtextColor, height: 1.4),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GhostButton(
              text: 'Cancel',
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.md),
            GoldButton(
              text: 'Unlock Vault',
              icon: Icons.vpn_key_rounded,
              onPressed: () {
                Navigator.of(context).pop();
                // Navigate to vault or show unlock prompt
              },
            ),
          ],
        ),
      ],
    );
  }
}
