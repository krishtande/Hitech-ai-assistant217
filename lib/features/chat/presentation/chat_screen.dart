import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/calendar_meetings_controller.dart';
import 'package:hitech/features/chat/presentation/chat_error_card.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';
import 'package:hitech/features/chat/presentation/widgets/chat_empty_state.dart';
import 'package:hitech/features/chat/presentation/widgets/gemini_sparkle.dart';
import 'package:hitech/features/chat/presentation/widgets/input_bar.dart';
import 'package:hitech/features/chat/presentation/widgets/jump_to_bottom_btn.dart';
import 'package:hitech/features/chat/presentation/widgets/message_list.dart';
import 'package:go_router/go_router.dart';
import 'package:hitech/features/chat/presentation/widgets/quick_ask_dialog.dart';
import 'package:hitech/features/chat/presentation/widgets/voice_consultation_dialog.dart';
import 'package:hitech/features/chat/services/chat_image_intent.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/features/chat/state/conversation_list_state.dart';
import 'package:hitech/features/documents/presentation/widgets/attached_document_bar.dart';
import 'package:hitech/features/documents/state/document_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/reminders/presentation/widgets/reminder_confirm_card.dart';
import 'package:hitech/features/reminders/services/reminder_parser_service.dart';
import 'package:hitech/features/reminders/state/reminder_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/shell/presentation/widgets/shortcuts_cheat_sheet_dialog.dart';
import 'dart:convert';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/features/tools/services/local_tools_service.dart';
import 'package:hitech/features/voice/services/voice_command_router.dart';
import 'package:hitech/features/voice/services/voice_service.dart';
import 'package:hitech/features/prompts/presentation/prompt_library_dialog.dart';
import 'package:hitech/features/capture/presentation/quick_capture_dialog.dart';
import 'package:hitech/features/chat/presentation/widgets/conversation_export_dialog.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';
import 'package:hitech/features/screen_help/presentation/screen_redaction_dialog.dart';
import 'package:hitech/features/screen_help/services/screen_vision_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Phase 2 & 5: Complete Luxury Interactive Chat Screen with Drag & Drop Staging
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isScrolledUp = false;
  bool _isDragging = false;
  final List<String> _stagedFiles = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final listState = ref.read(conversationListControllerProvider);
      final chatState = ref.read(chatControllerProvider);
      if (listState.activeConversationId != null &&
          chatState.activeConversationId != listState.activeConversationId) {
        ref.read(chatControllerProvider.notifier).loadConversation(listState.activeConversationId!);
      }
    });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handleCopy(ChatMessage message) {
    ref.read(chatControllerProvider.notifier).copyMessage(message.text);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: AppColors.champagneGold, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Message copied to clipboard',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF191822),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.champagneGold.withValues(alpha: 0.3)),
        ),
      ),
    );
  }

  Future<void> _handleScreenAwareHelp() async {
    final settings = ref.read(settingsControllerProvider);
    final vaultState = ref.read(vaultControllerProvider);
    final isVaultActive = vaultState.isUnlocked;

    if (isVaultActive) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF14141C),
            title: const Row(
              children: [
                Icon(Icons.shield_rounded, color: AppColors.champagneGold, size: 22),
                SizedBox(width: 8),
                Text('Private Vault Isolation', style: TextStyle(color: Colors.white, fontSize: 16)),
              ],
            ),
            content: const Text(
              'Private Vault Active: Screen capture is blocked inside encrypted sessions to keep local security strict.',
              style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Understood', style: TextStyle(color: AppColors.champagneGold)),
              ),
            ],
          ),
        );
      }
      return;
    }

    if (!settings.enableScreenAwareHelp) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Screen-Aware Help is disabled. Enable it in Settings > Developer Preferences.',
            ),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    try {
      final visionService = ScreenVisionService();
      final payload = await visionService.captureAndValidate(
        isEnabled: settings.enableScreenAwareHelp,
        isVaultActive: isVaultActive,
      );

      if (mounted) {
        ScreenRedactionDialog.show(
          context: context,
          payload: payload,
          onConfirm: (finalized) {
            ref.read(chatControllerProvider.notifier).sendScreenAnalysis(finalized);
          },
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Screen capture failed: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showAttachmentPicker(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final enableDocQa = ref.read(settingsControllerProvider).enableDocumentQa;

    if (!enableDocQa) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document Q&A is disabled. Enable it in Settings > Developer.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final sampleDocs = [
      (
        name: 'Q3_Strategic_Capital_Allocation.pdf',
        size: '2.4 MB',
        desc: 'Page 1-3: \$45M Treasury Allocation, 3.8x Coverage Ratio, Dual-Key Covenants',
        content: '''Executive Summary: Q3 Capital Allocation & Treasury Operations
Page 1: In Q3, the committee approved a \$45,000,000 liquidity allocation distributed across 3 core asset tiers: 60% in Tier-1 Sovereign Treasuries, 25% in Private Credit Facilities, and 15% in Liquid Crypto Reserves.
Page 2: Risk Management & Covenants: Counterparty credit risk thresholds require a minimum of 3.8x interest coverage ratio. Any liquidity draw exceeding \$5M requires dual-key sign-off from the Investment Committee.
Page 3: Milestone Delivery: Target settlement date is November 15, 2026. The infrastructure upgrade will reduce settlement latency from T+2 to T+0.''',
      ),
      (
        name: 'Series_B_Term_Sheet_Fintech.docx',
        size: '1.8 MB',
        desc: 'Page 1-3: \$28M Investment, \$180M Post-Money Valuation, 1x Liquidation Pref',
        content: '''Series B Preferred Share Financing Term Sheet
Page 1: Investment Amount: \$28,000,000 at a post-money equity valuation of \$180,000,000. Lead Investor: Horizon Capital Syndicate.
Page 2: Liquidation Preference: 1x non-participating preferred return with broad-based weighted average anti-dilution protection.
Page 3: Board Composition: 2 Common Director seats, 2 Preferred Director seats, and 1 Independent Director mutually agreed upon.''',
      ),
      (
        name: 'Smart_Contract_Security_Audit.md',
        size: '850 KB',
        desc: 'Page 1-2: Zero Critical Vulnerabilities, Hardware Enclave AES-256 Audit',
        content: '''Smart Contract & Security Audit Report - HiTech Vault V2
Page 1: Audit Scope: Formal verification of AES-256 hardware enclave and Drift SQLite local zero-knowledge vector store.
Page 2: Findings: Zero critical vulnerabilities detected. 1 informational notice regarding session inactivity timeout bounds.''',
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600.0, maxHeight: 680.0),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: GlassCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                            border: Border.all(color: goldColor.withValues(alpha: 0.4)),
                          ),
                          child: Icon(Icons.attach_file_rounded, color: goldColor, size: 20.0),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Attach Document',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                ),
                              ),
                              Text(
                                'On-device text extraction, local BM25 ranking & citation verification',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20.0),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Primary Button: Pick from Device
                    SizedBox(
                      width: double.infinity,
                      child: GoldButton(
                        text: 'Choose File from Device (PDF, DOCX, TXT, MD)',
                        icon: Icons.file_open_rounded,
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          final doc = await ref
                              .read(documentLibraryProvider.notifier)
                              .pickAndUploadDocument(attachToChat: true);
                          if (!context.mounted) return;
                          final libErr = ref.read(documentLibraryProvider).errorMessage;
                          if (libErr != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(libErr),
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 4),
                              ),
                            );
                          } else if (doc != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Attached & saved "${doc.name}" (${doc.formattedSize}, ${doc.pageCount} pages)'),
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          context.go('/documents');
                        },
                        icon: const Icon(Icons.folder_copy_outlined, size: 17),
                        label: const Text('Manage Saved Documents Library'),
                      ),
                    ),
                    Consumer(
                      builder: (cCtx, cRef, _) {
                        final savedDocs = cRef.watch(documentLibraryProvider).documents;
                        final activeSaved = cRef.watch(activeAttachedDocumentProvider);
                        if (savedDocs.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'SAVED DOCUMENTS LIBRARY:',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: goldColor,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 150),
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: savedDocs.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 6.0),
                                itemBuilder: (_, idx) {
                                  final savedDoc = savedDocs[idx];
                                  final isCurrent = activeSaved?.id == savedDoc.id;
                                  return Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: AppRadius.smBorderRadius,
                                      onTap: () {
                                        Navigator.of(ctx).pop();
                                        cRef
                                            .read(documentLibraryProvider.notifier)
                                            .selectDocumentForChat(savedDoc.id);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'Selected "${savedDoc.name}" (${savedDoc.pageCount} pages) for Q&A'),
                                            behavior: SnackBarBehavior.floating,
                                            duration: const Duration(seconds: 2),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.md, vertical: 8.0),
                                        decoration: BoxDecoration(
                                          color: (isCurrent
                                                  ? goldColor.withValues(alpha: 0.14)
                                                  : (isDark
                                                          ? AppColors.onyxBackground
                                                          : AppColors.pearlBackground)
                                                      .withValues(alpha: 0.5)),
                                          borderRadius: AppRadius.smBorderRadius,
                                          border: Border.all(
                                            color: isCurrent
                                                ? goldColor
                                                : (isDark
                                                    ? AppColors.goldBorderDark
                                                    : AppColors.goldBorderLight),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              isCurrent
                                                  ? Icons.check_circle_rounded
                                                  : Icons.article_outlined,
                                              size: 18,
                                              color: goldColor,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                '${savedDoc.name} · ${savedDoc.pageCount}p (${savedDoc.chunks.length} sections)',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: isDark
                                                      ? AppColors.ivoryText
                                                      : AppColors.darkCharcoalText,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Delete document',
                                              icon: const Icon(Icons.delete_outline_rounded, size: 17),
                                              color: Colors.redAccent.withValues(alpha: 0.85),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              onPressed: () {
                                                cRef
                                                    .read(documentLibraryProvider.notifier)
                                                    .deleteDocument(savedDoc.id);
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Divider(height: 1),
                    const SizedBox(height: AppSpacing.sm),

                    Text(
                      'OR SELECT SAMPLE DOCUMENT:',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: goldColor,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),

                    // Preset Document Selection List
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: sampleDocs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6.0),
                        itemBuilder: (ctx, i) {
                          final doc = sampleDocs[i];

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: AppRadius.smBorderRadius,
                              onTap: () {
                                Navigator.of(ctx).pop();
                                final attached = ref.read(documentControllerProvider).attachFromBytes(
                                  name: doc.name,
                                  bytes: utf8.encode(doc.content),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Attached "${attached.name}" (${attached.pageCount} pages indexed)'),
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10.0),
                                decoration: BoxDecoration(
                                  color: (isDark ? AppColors.onyxBackground : AppColors.pearlBackground).withValues(alpha: 0.5),
                                  borderRadius: AppRadius.smBorderRadius,
                                  border: Border.all(
                                    color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.description_outlined,
                                      size: 22.0,
                                      color: goldColor,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            doc.name,
                                            style: GoogleFonts.inter(
                                              fontSize: 13.0,
                                              fontWeight: FontWeight.w600,
                                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                            ),
                                          ),
                                          Text(
                                            '${doc.size} • ${doc.desc}',
                                            style: GoogleFonts.inter(
                                              fontSize: 11.0,
                                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.add_circle_outline_rounded,
                                      color: goldColor,
                                      size: 20.0,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showConversationsBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final borderColor = isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final listState = ref.watch(conversationListControllerProvider);
            final convs = listState.filtered;
            final folders = listState.allFolders.toList()..sort();

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640, maxHeight: 640),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: GlassCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8.0),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: goldColor.withValues(alpha: 0.15),
                                border: Border.all(color: goldColor.withValues(alpha: 0.4)),
                              ),
                              child: Icon(Icons.history_rounded, color: goldColor, size: 20.0),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Conversation History',
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 18.0,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                    ),
                                  ),
                                  Text(
                                    '${listState.conversations.length} session${listState.conversations.length == 1 ? "" : "s"} saved on-device',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.0,
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GoldButton(
                              text: 'New Chat',
                              icon: Icons.add_rounded,
                              onPressed: () {
                                ref.read(conversationListControllerProvider.notifier).clearSelection();
                                ref.read(chatControllerProvider.notifier).newChat();
                                Navigator.of(ctx).pop();
                              },
                            ),
                          ],
                        ),
                        if (folders.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 6.0),
                                  child: FilterChip(
                                    label: const Text('All'),
                                    selected: listState.selectedFolder == null,
                                    selectedColor: goldColor.withValues(alpha: 0.25),
                                    checkmarkColor: goldColor,
                                    labelStyle: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: listState.selectedFolder == null ? FontWeight.w600 : FontWeight.w400,
                                      color: listState.selectedFolder == null ? goldColor : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                                    ),
                                    backgroundColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: listState.selectedFolder == null ? goldColor : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                                      ),
                                    ),
                                    onSelected: (_) => ref.read(conversationListControllerProvider.notifier).setFilterFolder(null),
                                  ),
                                ),
                                ...folders.map((f) {
                                  final isSel = listState.selectedFolder == f;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6.0),
                                    child: FilterChip(
                                      label: Text(f),
                                      selected: isSel,
                                      selectedColor: goldColor.withValues(alpha: 0.25),
                                      checkmarkColor: goldColor,
                                      labelStyle: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
                                        color: isSel ? goldColor : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                                      ),
                                      backgroundColor: Colors.transparent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: BorderSide(
                                          color: isSel ? goldColor : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                                        ),
                                      ),
                                      onSelected: (_) => ref.read(conversationListControllerProvider.notifier).setFilterFolder(isSel ? null : f),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Divider(color: borderColor, height: 1.0),
                        const SizedBox(height: AppSpacing.sm),
                        Expanded(
                          child: convs.isEmpty
                              ? Center(
                                  child: Text(
                                    'No previous conversations yet',
                                    style: GoogleFonts.inter(
                                      fontSize: 13.0,
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: convs.length,
                                  separatorBuilder: (_, __) => Divider(color: borderColor.withValues(alpha: 0.3), height: 1.0),
                                  itemBuilder: (context, index) {
                                    final conv = convs[index];
                                    final isActive = conv.id == listState.activeConversationId;

                                    return ListTile(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      tileColor: isActive ? goldColor.withValues(alpha: 0.12) : null,
                                      leading: IconButton(
                                        tooltip: conv.isPinned ? 'Unpin' : 'Pin to top',
                                        icon: Icon(
                                          conv.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                          size: 18,
                                          color: conv.isPinned ? goldColor : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                                        ),
                                        onPressed: () {
                                          ref.read(conversationListControllerProvider.notifier).togglePin(conv.id);
                                        },
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              conv.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 14.0,
                                                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                                                color: isActive ? goldColor : (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText),
                                              ),
                                            ),
                                          ),
                                          if (conv.folder != null && conv.folder!.isNotEmpty)
                                            Container(
                                              margin: const EdgeInsets.only(left: 6.0),
                                              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                                              decoration: BoxDecoration(
                                                color: goldColor.withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: goldColor.withValues(alpha: 0.3), width: 0.6),
                                              ),
                                              child: Text(
                                                conv.folder!,
                                                style: GoogleFonts.inter(
                                                  fontSize: 10.0,
                                                  fontWeight: FontWeight.w600,
                                                  color: goldColor,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      subtitle: Text(
                                        '${conv.messages.length} messages',
                                        style: GoogleFonts.inter(
                                          fontSize: 11.5,
                                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Export Conversation',
                                            icon: Icon(Icons.ios_share_rounded, size: 16, color: goldColor),
                                            onPressed: () {
                                              ConversationExportDialog.show(context, conv);
                                            },
                                          ),
                                          IconButton(
                                            tooltip: 'Delete',
                                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                            onPressed: () {
                                              final isCurrentlyActive = conv.id == listState.activeConversationId;
                                              ref.read(conversationListControllerProvider.notifier).deleteConversation(conv.id);
                                              if (isCurrentlyActive) {
                                                ref.read(chatControllerProvider.notifier).newChat();
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                      onTap: () {
                                        ref.read(conversationListControllerProvider.notifier).selectConversation(conv.id);
                                        ref.read(chatControllerProvider.notifier).loadConversation(conv.id);
                                        Navigator.of(ctx).pop();
                                      },
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showGeminiSettingsDialog(BuildContext context) {
    final settings = ref.read(settingsControllerProvider);
    final keyController = TextEditingController(text: settings.geminiApiKey);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF13141F) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: goldColor.withValues(alpha: 0.3)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_awesome_rounded, color: goldColor, size: 20),
            ),
            const SizedBox(width: 10),
            Text(
              'Gemini AI Intelligence',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HiTech supports two modes:\n\n'
              '1. ⚡ Built-in Local Mode: 100% Free & Instant for coding, math, Forex basics, and Hindi/Hinglish Q&A.\n\n'
              '2. 🌐 Google Gemini Cloud: Optional. Paste your free Google AI Studio key below for live real-time answers!',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                height: 1.4,
                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: keyController,
              obscureText: true,
              style: GoogleFonts.inter(fontSize: 13, color: isDark ? Colors.white : Colors.black87),
              decoration: InputDecoration(
                labelText: 'Google Gemini API Key (Optional)',
                hintText: 'AIzaSy...',
                labelStyle: GoogleFonts.inter(fontSize: 12, color: goldColor),
                hintStyle: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: goldColor),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: GoogleFonts.inter(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: goldColor,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final newKey = keyController.text.trim();
              await ref.read(settingsControllerProvider.notifier).setGeminiApiKey(newKey);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(newKey.isNotEmpty
                          ? 'Google Gemini Key Saved! Live answers active.'
                          : 'HiTech built-in fallback active.'),
                    backgroundColor: const Color(0xFF1B1B26),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Save & Apply'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(conversationListControllerProvider);
    final activeId = listState.activeConversationId;
    final chatState = ref.watch(chatControllerProvider);
    final chatCtrl = ref.read(chatControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    // Auto-sync: whenever the selected conversation changes, load it into the chat controller
    ref.listen<ConversationListState>(
      conversationListControllerProvider,
      (previous, next) {
        if (previous?.activeConversationId != next.activeConversationId) {
          final currentChatState = ref.read(chatControllerProvider);
          if (currentChatState.isBusy) {
            return; // Never interrupt active streaming or reset to empty
          }
          if (next.activeConversationId == null) {
            if (currentChatState.activeConversationId != null) {
              chatCtrl.newChat();
            }
          } else if (currentChatState.activeConversationId != next.activeConversationId) {
            chatCtrl.loadConversation(next.activeConversationId!);
          }
        }
      },
    );

    // Active conversation object
    final currentConv = listState.conversations
        .where((c) => c.id == activeId)
        .firstOrNull;
    final sessionTitle = currentConv?.title ?? 'New Conversation';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: DropTarget(
          onDragEntered: (details) => setState(() => _isDragging = true),
          onDragExited: (details) => setState(() => _isDragging = false),
          onDragDone: (details) async {
            setState(() => _isDragging = false);
            if (details.files.isNotEmpty) {
              final enableDocQa = ref.read(settingsControllerProvider).enableDocumentQa;
              final file = details.files.first;
              if (enableDocQa) {
                final bytes = await file.readAsBytes();
                await ref.read(documentLibraryProvider.notifier).uploadBytes(
                  name: file.name,
                  bytes: bytes,
                  path: file.path,
                  attachToChat: true,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Attached "${file.name}" via drag-and-drop'),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              } else {
                setState(() => _stagedFiles.add(file.name));
              }
            }
          },
          child: Stack(
            children: [
              Column(
                children: [
                  // Luxury Chat Header Bar
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onyxSurface.withValues(alpha: 0.85)
                          : AppColors.pearlSurface.withValues(alpha: 0.85),
                      border: Border(
                        bottom: BorderSide(
                          color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                          width: 0.8,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Status Dot & Model Name
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: chatState.isBusy ? AppColors.champagneGold : const Color(0xFF4CAF50),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: (chatState.isBusy ? AppColors.champagneGold : const Color(0xFF4CAF50))
                                    .withValues(alpha: 0.6),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                sessionTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                ),
                              ),
                              Text(
                                chatState.isThinking
                                    ? 'Synthesizing response…'
                                    : chatState.isStreaming
                                        ? 'Streaming intelligence…'
                                        : 'HiTech Assistant',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Active Model Status Badge
                        Builder(
                          builder: (context) {
                            final hasGeminiKey = ref.watch(
                              settingsControllerProvider.select((s) => s.geminiApiKey.isNotEmpty),
                            );
                            final health = ref.watch(backendHealthProvider);
                            final badgeText = hasGeminiKey
                                ? AiModelConstants.geminiChatModel
                                : (health.isOnline && (health.activeChatModel?.isNotEmpty ?? false))
                                    ? health.activeChatModel!
                                    : (health.isOfflineDemo
                                        ? 'Offline mode'
                                        : AiModelConstants.geminiChatModel);
                            return Padding(
                              padding: const EdgeInsets.only(right: 6.0),
                              child: InkWell(
                                onTap: () => _showGeminiSettingsDialog(context),
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E1F24) : const Color(0xFFF0F4F9),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFF4285F4).withValues(alpha: 0.4),
                                      width: 0.9,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF4285F4).withValues(alpha: 0.15),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const GeminiSparkle(size: 14, animate: true),
                                      const SizedBox(width: 6),
                                      Text(
                                        badgeText,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                        // Header Action Buttons
                        IconButton(
                          tooltip: 'Chat History',
                          icon: Icon(Icons.history_rounded, size: 20, color: goldColor),
                          onPressed: () => _showConversationsBottomSheet(context),
                        ),
                        IconButton(
                          tooltip: 'New Chat',
                          icon: Icon(Icons.add_comment_outlined, size: 20, color: goldColor),
                          onPressed: () {
                            ref.read(conversationListControllerProvider.notifier).clearSelection();
                            chatCtrl.newChat();
                          },
                        ),
                        if (activeId != null)
                          IconButton(
                            tooltip: 'Delete Chat',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                                  ),
                                  title: Text(
                                    'Delete Conversation?',
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                    ),
                                  ),
                                  content: Text(
                                    'This conversation and all of its messages will be permanently removed.',
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: Text('Cancel', style: GoogleFonts.inter(color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: Text('Delete', style: GoogleFonts.inter(color: Colors.redAccent, fontWeight: FontWeight.w600)),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await ref.read(conversationListControllerProvider.notifier).deleteConversation(activeId);
                                chatCtrl.newChat();
                              }
                            },
                          ),
                      ],
                    ),
                  ),

                  // Messages / Empty State Area with Floating Jump to Bottom
                  Expanded(
                    child: Stack(
                      children: [
                        chatState.isEmpty
                            ? ChatEmptyState(
                                onSuggestionTap: (prompt) {
                                  chatCtrl.sendMessage(prompt);
                                },
                              )
                            : MessageList(
                                chatState: chatState,
                                scrollController: _scrollController,
                                onCopyMessage: _handleCopy,
                                onRegenerate: (targetId) =>
                                    chatCtrl.regenerate(targetMessageId: targetId),
                                onDeleteMessage: (id) => chatCtrl.deleteMessage(id),
                                onFollowUpTap: (suggestion) =>
                                    chatCtrl.sendMessage(suggestion),
                                onStop: () => chatCtrl.stopGeneration(),
                                onScrolledUpChanged: (scrolledUp) {
                                  if (_isScrolledUp != scrolledUp) {
                                    setState(() => _isScrolledUp = scrolledUp);
                                  }
                                },
                              ),

                        // Floating "Jump to bottom" button
                        Positioned(
                          bottom: AppSpacing.md,
                          right: AppSpacing.xl,
                          child: JumpToBottomBtn(
                            visible: _isScrolledUp,
                            onTap: _scrollToBottom,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Optional Error Card
                  if (chatState.error != null)
                    ChatErrorCard(
                      message: chatState.error!,
                      onRetry: () => chatCtrl.regenerate(),
                      onDismiss: () => chatCtrl.clearError(),
                      onOpenSettings: () => context.go('/settings'),
                    ),

                  // Staged Attachment Chips
                  if (_stagedFiles.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6.0),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.onyxSurface.withValues(alpha: 0.95)
                            : AppColors.pearlSurface.withValues(alpha: 0.95),
                        border: Border(
                          top: BorderSide(
                            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 880),
                          child: Wrap(
                            spacing: 8.0,
                            runSpacing: 4.0,
                            children: _stagedFiles.map((name) {
                              return Chip(
                                backgroundColor: goldColor.withValues(alpha: 0.12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.pillBorderRadius,
                                  side: BorderSide(
                                    color: goldColor.withValues(alpha: 0.35),
                                  ),
                                ),
                                avatar: Icon(Icons.insert_drive_file_outlined, size: 14.0, color: goldColor),
                                label: Text(
                                  name,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                  ),
                                ),
                                deleteIcon: const Icon(Icons.close_rounded, size: 14.0),
                                onDeleted: () => setState(() => _stagedFiles.remove(name)),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),

                  // Bottom Fixed Input Bar
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onyxSurface.withValues(alpha: 0.95)
                          : AppColors.pearlSurface.withValues(alpha: 0.95),
                      border: Border(
                        top: BorderSide(
                          color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                          width: 0.8,
                        ),
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 880),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Attached Document Bar
                            Builder(builder: (context) {
                              final enableDocQa = ref.watch(settingsControllerProvider.select((s) => s.enableDocumentQa));
                              if (!enableDocQa) return const SizedBox.shrink();
                              final attachedDoc = ref.watch(activeAttachedDocumentProvider);
                              if (attachedDoc == null) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
                                child: AttachedDocumentBar(
                                  document: attachedDoc,
                                  onRemove: () => ref.read(documentControllerProvider).removeAttachment(),
                                  onQuickAction: (actionPrompt) {
                                    final langCode =
                                        ref.read(settingsControllerProvider).language;
                                    final augmented = ref
                                        .read(documentLibraryProvider.notifier)
                                        .buildGroundedPrompt(
                                          doc: attachedDoc,
                                          userPrompt: actionPrompt,
                                          languageDirective:
                                              LanguageService.buildLanguageInstruction(
                                            settingCode: langCode,
                                            latestUserInput: actionPrompt,
                                          ),
                                        );
                                    chatCtrl.sendMessage(augmented);
                                  },
                                ),
                              );
                            }),
                            Consumer(builder: (ctx, cRef, _) {
                              final docLib = cRef.watch(documentLibraryProvider);
                              if (!docLib.isProcessing && docLib.errorMessage == null) {
                                return const SizedBox.shrink();
                              }
                              final appTheme = ctx.appTheme;
                              if (docLib.isProcessing) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: appTheme.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: appTheme.border),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                docLib.processingMessage ??
                                                    'Indexing document...',
                                                style: GoogleFonts.inter(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: appTheme.text,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '${(docLib.processingProgress * 100).round()}%',
                                              style: GoogleFonts.inter(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: appTheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        LinearProgressIndicator(
                                          value: docLib.processingProgress > 0
                                              ? docLib.processingProgress
                                              : null,
                                          minHeight: 4,
                                          color: appTheme.primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: appTheme.error.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: appTheme.error.withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.error_outline_rounded,
                                          size: 16, color: appTheme.error),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          docLib.errorMessage!,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: appTheme.text,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close_rounded, size: 16),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => cRef
                                            .read(documentLibraryProvider.notifier)
                                            .clearError(),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                            Consumer(builder: (ctx, cRef, _) {
                              final draft = cRef.watch(activeReminderDraftProvider);
                              if (draft == null) return const SizedBox.shrink();
                              final langCode =
                                  cRef.watch(settingsControllerProvider).language;
                              return ReminderConfirmCard(
                                draft: draft,
                                languageSettingCode: langCode,
                                onCancel: () => cRef
                                    .read(activeReminderDraftProvider.notifier)
                                    .state = null,
                                onConfirm: (confirmed) async {
                                  cRef
                                      .read(activeReminderDraftProvider.notifier)
                                      .state = null;
                                  await cRef
                                      .read(scheduledRemindersProvider.notifier)
                                      .confirmAndSaveReminder(confirmed);
                                  final effectiveLang =
                                      LanguageService.resolveEffectiveLanguage(
                                    settingCode: langCode,
                                    input: confirmed.originalText,
                                  );
                                  final md = effectiveLang == DetectedLanguage.hindi
                                      ? '### ⏰ रिमाइंडर सेट हो गया\n\n- **टास्क:** ${confirmed.title}\n- **समय:** ${confirmed.toDueTimeLabel()}\n- **प्राथमिकता:** ${confirmed.priority}\n\n*यह टास्क आपकी **Pending Tasks** सूची और Executive Briefing में जुड़ गया है और समय पर नोटिफिकेशन मिलेगा।*'
                                      : effectiveLang == DetectedLanguage.hinglish
                                          ? '### ⏰ Reminder & Task Saved!\n\n- **Task:** ${confirmed.title}\n- **Time:** ${confirmed.toDueTimeLabel()}\n- **Priority:** ${confirmed.priority}\n\n*Aapki **Pending Tasks** list aur Briefing update ho gayi hai, aur time par local notification aa jayega.*'
                                          : '### ⏰ Smart Reminder Scheduled\n\n- **Task:** ${confirmed.title}\n- **When:** ${confirmed.toDueTimeLabel()}\n- **Priority:** ${confirmed.priority}\n\n*Added to **Pending Tasks** and Executive Briefing with scheduled local notification.*';
                                  await chatCtrl.sendLocalToolResult(
                                    userText: confirmed.originalText,
                                    answerMarkdown: md,
                                  );
                                },
                              );
                            }),
                            Consumer(builder: (ctx, cRef, _) {
                              final briefingCtx = cRef.watch(activeBriefingContextProvider);
                              if (briefingCtx == null) return const SizedBox.shrink();
                              final appTheme = ctx.appTheme;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                                  decoration: BoxDecoration(
                                    color: appTheme.primary.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(14.0),
                                    border: Border.all(
                                      color: appTheme.primary.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.dashboard_customize_rounded,
                                              size: 16.0, color: appTheme.primary),
                                          const SizedBox(width: 8.0),
                                          Expanded(
                                            child: Text(
                                              briefingCtx.focusedSignalHeadline != null
                                                  ? 'Signal Context: ${briefingCtx.focusedSignalHeadline}'
                                                  : 'Briefing Context Attached (${briefingCtx.pendingTasksCount} pending tasks · ${briefingCtx.activeSignals.length} signals)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 12.0,
                                                fontWeight: FontWeight.w700,
                                                color: appTheme.text,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => cRef
                                                .read(activeBriefingContextProvider.notifier)
                                                .state = null,
                                            child: Icon(Icons.close_rounded,
                                                size: 16.0, color: appTheme.mutedText),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8.0),
                                      Wrap(
                                        spacing: 8.0,
                                        runSpacing: 6.0,
                                        children: [
                                          ActionChip(
                                            label: Text(
                                              briefingCtx.focusedSignalHeadline != null
                                                  ? 'Analyze this signal'
                                                  : 'Prioritize my tasks & signals',
                                              style: GoogleFonts.inter(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: appTheme.primary,
                                              ),
                                            ),
                                            backgroundColor: appTheme.surfaceHigh,
                                            side: BorderSide(
                                              color: appTheme.primary.withValues(alpha: 0.35),
                                            ),
                                            onPressed: chatState.isBusy
                                                ? null
                                                : () {
                                                    final question = briefingCtx.focusedSignalHeadline != null
                                                        ? 'Analyze this signal and recommend clear next actions.'
                                                        : 'Review my daily briefing, pending tasks, and high-impact signals, and tell me what I should prioritize first.';
                                                    final full = briefingCtx.toAugmentedPrompt(question);
                                                    cRef.read(activeBriefingContextProvider.notifier).state = null;
                                                    chatCtrl.sendMessage(full);
                                                  },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                            Consumer(builder: (ctx, cRef, _) {
                              final isSpeakingVoice =
                                  cRef.watch(voiceServiceProvider.select((s) => s.isSpeaking));
                              if (!isSpeakingVoice) return const SizedBox.shrink();
                              final langCode =
                                  cRef.watch(settingsControllerProvider.select((s) => s.language));
                              final loc = AppLocalizations.of(ctx, settingCode: langCode);
                              final appTheme = ctx.appTheme;
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.volume_up_rounded,
                                          size: 16, color: Color(0xFF10B981)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'HiTech Voice Assistant is speaking...',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: appTheme.text,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: appTheme.error,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          minimumSize: const Size(0, 28),
                                        ),
                                        onPressed: () => cRef
                                            .read(voiceServiceProvider.notifier)
                                            .stopSpeaking(),
                                        icon: const Icon(Icons.stop_rounded, size: 15),
                                        label: Text(
                                          loc.tr('voice_stop_speaking'),
                                          style: GoogleFonts.inter(
                                              fontSize: 11, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                            InputBar(
                              isBusy: chatState.isBusy,
                              isStreaming: chatState.isStreaming,
                              initialDraftText: ref.watch(pendingChatDraftProvider),
                              onDraftConsumed: () {
                                ref.read(pendingChatDraftProvider.notifier).state = null;
                              },
                              hintText: AppLocalizations.of(
                                context,
                                settingCode: ref.watch(
                                    settingsControllerProvider.select((s) => s.language)),
                              ).tr('chat_input_hint'),
                              onAttach: () => _showAttachmentPicker(context),
                              onVoice: () => VoiceConsultationDialog.show(
                                context,
                                onSend: (text) => chatCtrl.sendMessage(text),
                                onVoiceExchange: (userQ, assistantReply) =>
                                    chatCtrl.sendLocalToolResult(
                                  userText: userQ,
                                  answerMarkdown: assistantReply,
                                ),
                                onCommandResult: (result, rawQuery) {
                                  if (result.type ==
                                          VoiceCommandType.createTaskOrReminder &&
                                      result.reminderDraft != null) {
                                    ref.read(activeReminderDraftProvider.notifier).state =
                                        result.reminderDraft;
                                  } else if (result.type != VoiceCommandType.generalChat) {
                                    chatCtrl.sendLocalToolResult(
                                      userText: rawQuery,
                                      answerMarkdown: result.displayMarkdown,
                                    );
                                  }
                                },
                              ),
                              onSend: (text) {
                                final clean = text.trim();
                                if (clean.isEmpty) return;

                                if (chatState.isBusy) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('HiTech is currently generating a response. Tap Stop (square) to cancel.'),
                                      behavior: SnackBarBehavior.floating,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                  return;
                                }

                                final enableSmartTools = ref.read(settingsControllerProvider).enableSmartTools;

                                // 1. Deterministic Local Tools Evaluation (0 cloud quota, sub-ms execution)
                                if (enableSmartTools) {
                                  final toolResult = LocalToolsService.tryEvaluate(clean);
                                  if (toolResult != null) {
                                    chatCtrl.sendLocalToolResult(
                                      userText: clean,
                                      answerMarkdown: toolResult.toMarkdown(),
                                    );
                                    setState(() => _stagedFiles.clear());
                                    return;
                                  }
                                }

                                // 1B. Smart Reminder Intent (Hindi / Hinglish / English natural dates) -> Confirm Card
                                final reminderDraft = ReminderParserService.parse(clean);
                                if (reminderDraft != null) {
                                  ref.read(activeReminderDraftProvider.notifier).state =
                                      reminderDraft;
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }

                                // 1C. Direct Voice / Text Shortcuts (Briefing summary or Pending Tasks list)
                                final cmdRouted = VoiceCommandRouter.route(
                                  transcript: clean,
                                  briefingState: ref.read(briefingControllerProvider),
                                  languageSettingCode:
                                      ref.read(settingsControllerProvider).language,
                                  todayMeetingsSummary:
                                      ref.read(calendarMeetingsProvider).buildSpeechSummary(),
                                );
                                if (cmdRouted.type == VoiceCommandType.readBriefing ||
                                    cmdRouted.type == VoiceCommandType.listPendingTasks) {
                                  chatCtrl.sendLocalToolResult(
                                    userText: clean,
                                    answerMarkdown: cmdRouted.displayMarkdown,
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }

                                final cmd = clean.toLowerCase().split(' ').first;

                                // 2. Module B Slash Commands & Smart Tools
                                if (cmd == '/prompts' || cmd == '/prompt' || cmd == '/template' || cmd == '/templates') {
                                  PromptLibraryDialog.show(
                                    context,
                                    onSelectPrompt: (filled) => chatCtrl.sendMessage(filled),
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/capture' || cmd == '/clip' || cmd == '/clipboard') {
                                  QuickCaptureDialog.show(
                                    context,
                                    onAnalyze: (prompt) => chatCtrl.sendMessage(prompt),
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/screen' || cmd == '/vision' || cmd == '/screenhelp') {
                                  _handleScreenAwareHelp();
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/export') {
                                  final currentConv = listState.conversations.where((c) => c.id == activeId).firstOrNull;
                                  if (currentConv != null) {
                                    ConversationExportDialog.show(context, currentConv);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('No active conversation to export. Start a chat first.'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/calc' || cmd == '/calculate') {
                                  final expr = clean.replaceFirst(RegExp(r'^/(?:calc|calculate)\s*', caseSensitive: false), '').trim();
                                  if (expr.isNotEmpty) {
                                    final toolRes = LocalToolsService.tryEvaluate(expr);
                                    if (toolRes != null) {
                                      chatCtrl.sendLocalToolResult(userText: clean, answerMarkdown: toolRes.toMarkdown());
                                      setState(() => _stagedFiles.clear());
                                      return;
                                    }
                                  }
                                }
                                if (cmd == '/timer') {
                                  final expr = clean.replaceFirst(RegExp(r'^/timer\s*', caseSensitive: false), '').trim();
                                  if (expr.isNotEmpty) {
                                    final toolRes = LocalToolsService.tryEvaluate('timer $expr');
                                    if (toolRes != null) {
                                      chatCtrl.sendLocalToolResult(userText: clean, answerMarkdown: toolRes.toMarkdown());
                                      setState(() => _stagedFiles.clear());
                                      return;
                                    }
                                  }
                                }
                                if (cmd == '/remember') {
                                  final fact = clean.replaceFirst(RegExp(r'^/remember\s*', caseSensitive: false), '').trim();
                                  if (fact.isNotEmpty) {
                                    ref.read(memoryControllerProvider.notifier).addMemory(
                                      text: fact,
                                      category: MemoryCategory.preference,
                                    );
                                    chatCtrl.sendLocalToolResult(
                                      userText: clean,
                                      answerMarkdown: '### 🧠 Memory Saved\n\n*Your preference has been saved to on-device storage:*\n\n> "$fact"\n\n*Future chats will keep this in mind.*',
                                    );
                                    setState(() => _stagedFiles.clear());
                                    return;
                                  } else {
                                    chatCtrl.sendMessage('/memory');
                                    setState(() => _stagedFiles.clear());
                                    return;
                                  }
                                }
                                if (cmd == '/forget') {
                                  chatCtrl.sendLocalToolResult(
                                    userText: clean,
                                    answerMarkdown: '### 🧹 On-Device Memory\n\nTo view, edit, or delete saved memories, visit the **Memory** screen from the sidebar.',
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/summarize') {
                                  final body = clean.replaceFirst(RegExp(r'^/summarize\s*', caseSensitive: false), '').trim();
                                  final prompt = body.isNotEmpty
                                      ? 'Provide a clear, concise summary of the following:\n\n$body'
                                      : 'Please summarize our conversation so far, highlighting core decisions, open risks, and immediate next steps.';
                                  chatCtrl.sendMessage(prompt);
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                const slashPrompts = <String, String>{
                                  '/translate': 'Translate the following into clear Hindi & Hinglish:\n\n',
                                  '/rewrite': 'Rewrite the following text with polish, clarity, and conciseness:\n\n',
                                  '/explain': 'Explain the following concept with first-principles clarity and practical examples:\n\n',
                                  '/brainstorm': 'Brainstorm 5 high-impact, strategic approaches for:\n\n',
                                };
                                if (slashPrompts.containsKey(cmd)) {
                                  final body = clean.replaceFirst(RegExp(r'^/\w+\s*', caseSensitive: false), '').trim();
                                  if (body.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Please include text after $cmd (e.g. "$cmd Quantum Computing")'),
                                        behavior: SnackBarBehavior.floating,
                                        duration: const Duration(seconds: 3),
                                      ),
                                    );
                                    setState(() => _stagedFiles.clear());
                                    return;
                                  }
                                  chatCtrl.sendMessage('${slashPrompts[cmd]}$body');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }

                                if (cmd == '/clear' || cmd == '/new') {
                                  ref.read(conversationListControllerProvider.notifier).clearSelection();
                                  chatCtrl.newChat();
                                  ref.read(documentControllerProvider).removeAttachment();
                                  setState(() => _stagedFiles.clear());
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('✨ Chat cleared — ready for a fresh conversation'),
                                      behavior: SnackBarBehavior.floating,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                  return;
                                }
                                if (cmd == '/voice') {
                                  VoiceConsultationDialog.show(
                                    context,
                                    onSend: (t) => chatCtrl.sendMessage(t),
                                    onVoiceExchange: (userQ, assistantReply) =>
                                        chatCtrl.sendLocalToolResult(
                                      userText: userQ,
                                      answerMarkdown: assistantReply,
                                    ),
                                    onCommandResult: (result, rawQuery) {
                                      if (result.type ==
                                              VoiceCommandType.createTaskOrReminder &&
                                          result.reminderDraft != null) {
                                        ref
                                            .read(activeReminderDraftProvider.notifier)
                                            .state = result.reminderDraft;
                                      } else if (result.type !=
                                          VoiceCommandType.generalChat) {
                                        chatCtrl.sendLocalToolResult(
                                          userText: rawQuery,
                                          answerMarkdown: result.displayMarkdown,
                                        );
                                      }
                                    },
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/quick') {
                                  QuickAskDialog.show(context);
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/shortcuts' || cmd == '/shortcut') {
                                  ShortcutsCheatSheetDialog.show(context);
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/briefing' || cmd == '/brief') {
                                  chatCtrl.sendMessage('/briefing');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/vault') {
                                  chatCtrl.sendMessage('/vault');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/memory') {
                                  chatCtrl.sendMessage('/memory');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/workflows' || cmd == '/workflow') {
                                  chatCtrl.sendMessage('/workflows');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/settings') {
                                  context.go('/settings');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/help' || cmd == '/commands' || cmd == '/command') {
                                  chatCtrl.sendMessage('/help');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/persona') {
                                  final arg = clean.replaceFirst(RegExp(r'^/persona\s*', caseSensitive: false), '').trim();
                                  String next;
                                  if (arg.isNotEmpty) {
                                    final valid = ['Friendly Advisor', 'Tech Strategist', 'Concise Helper'];
                                    next = valid.firstWhere(
                                      (p) => p.toLowerCase().contains(arg.toLowerCase()),
                                      orElse: () => 'Friendly Advisor',
                                    );
                                  } else {
                                    final current = ref.read(settingsControllerProvider).selectedPersona;
                                    next = current == 'Friendly Advisor'
                                        ? 'Tech Strategist'
                                        : current == 'Tech Strategist'
                                            ? 'Concise Helper'
                                            : 'Friendly Advisor';
                                  }
                                  ref.read(settingsControllerProvider.notifier).setSelectedPersona(next);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Switched persona to: $next'),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/image' || cmd == '/generate') {
                                  final prompt = clean.replaceFirst(RegExp(r'^/(image|generate)\s*', caseSensitive: false), '').trim();
                                  if (prompt.isNotEmpty) {
                                    ref.read(imageStudioControllerProvider.notifier).setPrompt(prompt);
                                    ref.read(imageStudioControllerProvider.notifier).setTab(0);
                                    ref.read(imageStudioControllerProvider.notifier).generateImage();
                                  } else {
                                    ref.read(imageStudioControllerProvider.notifier).setTab(0);
                                  }
                                  context.go('/image-studio');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/enhance' || cmd == '/clear-image') {
                                  ref.read(imageStudioControllerProvider.notifier).setTab(1);
                                  context.go('/image-studio');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/edit' || cmd == '/edit-image') {
                                  ref.read(imageStudioControllerProvider.notifier).setTab(2);
                                  context.go('/image-studio');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }
                                if (cmd == '/studio') {
                                  context.go('/image-studio');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }

                                if (cmd == '/plan' || cmd == '/planmyday' || cmd == '/dailyplan' || cmd == '/schedule') {
                                  chatCtrl.sendMessage('Plan my day');
                                  setState(() => _stagedFiles.clear());
                                  return;
                                }

                                final attachedDoc = ref.read(activeAttachedDocumentProvider);
                                if (attachedDoc != null) {
                                  final langCode =
                                      ref.read(settingsControllerProvider).language;
                                  final augmented = ref
                                      .read(documentLibraryProvider.notifier)
                                      .buildGroundedPrompt(
                                        doc: attachedDoc,
                                        userPrompt: text,
                                        languageDirective:
                                            LanguageService.buildLanguageInstruction(
                                          settingCode: langCode,
                                          latestUserInput: text,
                                        ),
                                      );
                                  chatCtrl.sendMessage(augmented);
                                } else if (ChatImageIntentDetector.isImageGenerationRequest(clean)) {
                                  chatCtrl.generateInlineImage(
                                    userText: clean,
                                    prompt: clean,
                                    style: ChatImageIntentDetector.detectStyle(clean),
                                    aspect: ChatImageIntentDetector.detectAspect(clean),
                                  );
                                  setState(() => _stagedFiles.clear());
                                  return;
                                } else {
                                  final fileText = _stagedFiles.isNotEmpty
                                      ? ' [Attached: ${_stagedFiles.join(", ")}]'
                                      : '';
                                  final briefingCtx = ref.read(activeBriefingContextProvider);
                                  if (briefingCtx != null) {
                                    final augmented = briefingCtx.toAugmentedPrompt('$text$fileText');
                                    ref.read(activeBriefingContextProvider.notifier).state = null;
                                    chatCtrl.sendMessage(augmented);
                                  } else {
                                    chatCtrl.sendMessage('$text$fileText');
                                  }
                                }
                                setState(() => _stagedFiles.clear());
                              },
                              onStop: () => chatCtrl.stopGeneration(),
                              onImageStudio: () => context.go('/image-studio'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Drag Over Active Visual Cue
              if (_isDragging)
                Positioned.fill(
                  child: Container(
                    color: (isDark ? AppColors.onyxBackground : AppColors.pearlBackground).withValues(alpha: 0.88),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated).withValues(alpha: 0.95),
                          borderRadius: AppRadius.lgBorderRadius,
                          border: Border.all(
                            color: goldColor,
                            width: 2.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: goldColor.withValues(alpha: 0.25),
                              blurRadius: 20.0,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.file_upload_outlined, size: 48.0, color: goldColor),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Drop files to stage attachments',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 18.0,
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            Text(
                              'HiTech Intelligence processes documents safely on-device',
                              style: GoogleFonts.inter(
                                fontSize: 12.0,
                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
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
      ),
    );
  }
}
