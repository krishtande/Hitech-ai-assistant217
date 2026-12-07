import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/documents/models/attached_document.dart';
import 'package:hitech/features/documents/state/document_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/staggered_entrance.dart';

/// Dedicated Documents Library & Q&A Hub (/documents)
class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showCreateNoteDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _CreateNoteDialog(
        onSave: (title, body) async {
          final created = await ref
              .read(documentLibraryProvider.notifier)
              .createTextNote(title: title, content: body);
          if (created != null && mounted) {
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                content: Text(
                    'Saved note "${created.name}" (${created.chunks.length} section(s))'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
      ),
    );
  }

  void _showDocumentInspector(BuildContext context, AttachedDocument doc) {
    final appTheme = context.appTheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 620),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: GlassCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.menu_book_rounded, color: appTheme.primary, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: appTheme.text,
                              ),
                            ),
                            Text(
                              '${doc.formattedSize} · ${doc.pageCount} pages · ${doc.chunks.length} indexed sections',
                              style: GoogleFonts.inter(fontSize: 12, color: appTheme.mutedText),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        color: appTheme.mutedText,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      itemCount: doc.chunks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final chunk = doc.chunks[idx];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: appTheme.surface.withValues(alpha: 0.65),
                            borderRadius: AppRadius.smBorderRadius,
                            border: Border.all(color: appTheme.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: appTheme.primary.withValues(alpha: 0.14),
                                  borderRadius: AppRadius.pillBorderRadius,
                                ),
                                child: Text(
                                  'Source: ${chunk.sourceLabel}',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: appTheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                chunk.text,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: appTheme.text,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GoldButton(
                      text: 'Ask Questions in Chat',
                      icon: Icons.chat_bubble_outline_rounded,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        ref.read(documentLibraryProvider.notifier).selectDocumentForChat(doc.id);
                        context.go('/chat');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AttachedDocument doc) async {
    final appTheme = context.appTheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: appTheme.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorderRadius,
          side: BorderSide(color: appTheme.border),
        ),
        title: Text(
          'Delete Document?',
          style: TextStyle(color: appTheme.text, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Remove "${doc.name}" from your saved documents library?',
          style: TextStyle(color: appTheme.mutedText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: appTheme.mutedText)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Delete', style: TextStyle(color: appTheme.error)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(documentLibraryProvider.notifier).deleteDocument(doc.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final docLib = ref.watch(documentLibraryProvider);
    final activeDoc = ref.watch(activeAttachedDocumentProvider);
    final settings = ref.watch(settingsControllerProvider);
    final loc = AppLocalizations.of(context, settingCode: settings.language);
    final appTheme = context.appTheme;

    final filtered = docLib.documents.where((d) {
      if (_searchQuery.isEmpty) return true;
      return d.name.toLowerCase().contains(_searchQuery) ||
          d.extractedText.toLowerCase().contains(_searchQuery);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.tr('docs_title'),
                        style: AppTheme.withDevanagariFallback(
                          GoogleFonts.playfairDisplay(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: appTheme.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        loc.tr('docs_subtitle'),
                        style: AppTheme.withDevanagariFallback(
                          GoogleFonts.inter(fontSize: 13.5, color: appTheme.mutedText),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      GhostButton(
                        text: loc.tr('docs_new_note'),
                        icon: Icons.note_add_outlined,
                        onPressed: docLib.isProcessing
                            ? null
                            : () => _showCreateNoteDialog(context),
                      ),
                      GoldButton(
                        text: loc.tr('docs_upload_btn'),
                        icon: Icons.upload_file_rounded,
                        onPressed: docLib.isProcessing
                            ? null
                            : () async {
                                final uploaded = await ref
                                    .read(documentLibraryProvider.notifier)
                                    .pickAndUploadDocument(attachToChat: false);
                                if (uploaded != null && mounted) {
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Uploaded "${uploaded.name}" (${uploaded.pageCount} pages, ${uploaded.chunks.length} sections)',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Large file / extraction progress indicator
              if (docLib.isProcessing) ...[
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: appTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              docLib.processingMessage ?? 'Processing document...',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: appTheme.text,
                              ),
                            ),
                          ),
                          Text(
                            '${(docLib.processingProgress * 100).round()}%',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: appTheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: docLib.processingProgress > 0
                              ? docLib.processingProgress
                              : null,
                          minHeight: 6,
                          color: appTheme.primary,
                          backgroundColor: appTheme.surface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Extraction Error Alert with Retry
              if (docLib.errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: appTheme.error.withValues(alpha: 0.12),
                    borderRadius: AppRadius.mdBorderRadius,
                    border: Border.all(color: appTheme.error.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: appTheme.error, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          docLib.errorMessage!,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: appTheme.text,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: docLib.isProcessing
                            ? null
                            : () => ref
                                .read(documentLibraryProvider.notifier)
                                .pickAndUploadDocument(attachToChat: false),
                        child: Text(
                          'Retry',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            color: appTheme.primary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        color: appTheme.mutedText,
                        onPressed: () =>
                            ref.read(documentLibraryProvider.notifier).clearError(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Search filter + active document banner
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: appTheme.mutedText, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(color: appTheme.text, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Search uploaded documents & extracted text...',
                          hintStyle: TextStyle(color: appTheme.mutedText, fontSize: 13.5),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: appTheme.primary.withValues(alpha: 0.12),
                        borderRadius: AppRadius.pillBorderRadius,
                      ),
                      child: Text(
                        '${docLib.documents.length} Saved',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: appTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Document List or Empty State
              if (docLib.isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (filtered.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.folder_open_rounded,
                          size: 48,
                          color: appTheme.primary.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _searchQuery.isEmpty
                              ? loc.tr('docs_empty')
                              : 'No documents match "$_searchQuery".',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: appTheme.mutedText,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final doc = filtered[index];
                    final isSelectedForChat = activeDoc?.id == doc.id;
                    final ext = doc.extension.toUpperCase();
                    final snippet = doc.extractedText
                        .replaceAll(RegExp(r'\s+'), ' ')
                        .trim();
                    final preview = snippet.length > 160
                        ? '${snippet.substring(0, 160)}...'
                        : snippet;

                    return StaggeredEntrance(
                      index: index,
                      child: GlassCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: appTheme.primary.withValues(alpha: 0.14),
                                  borderRadius: AppRadius.smBorderRadius,
                                  border: Border.all(
                                    color: appTheme.primary.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  ext,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: appTheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          doc.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: appTheme.text,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: (doc.chunks.isNotEmpty
                                                    ? appTheme.primary
                                                    : appTheme.error)
                                                .withValues(alpha: 0.14),
                                            borderRadius: AppRadius.pillBorderRadius,
                                          ),
                                          child: Text(
                                            doc.chunks.isNotEmpty
                                                ? 'Indexed · ${doc.pageCount}p'
                                                : 'Unindexed',
                                            style: GoogleFonts.inter(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: doc.chunks.isNotEmpty
                                                  ? appTheme.primary
                                                  : appTheme.error,
                                            ),
                                          ),
                                        ),
                                        if (isSelectedForChat)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                              borderRadius: AppRadius.pillBorderRadius,
                                            ),
                                            child: Text(
                                              'Active in Chat',
                                              style: GoogleFonts.inter(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF10B981),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${doc.formattedSize} · ${doc.pageCount} page(s) · ${doc.chunks.length} indexed section(s)',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: appTheme.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Inspect extracted chunks',
                                icon: const Icon(Icons.visibility_outlined, size: 20),
                                color: appTheme.mutedText,
                                onPressed: () => _showDocumentInspector(context, doc),
                              ),
                              IconButton(
                                tooltip: 'Delete document',
                                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                                color: appTheme.error,
                                onPressed: () => _confirmDelete(context, doc),
                              ),
                            ],
                          ),
                          if (preview.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              preview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                height: 1.45,
                                color: appTheme.mutedText,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: appTheme.primary,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                ),
                                onPressed: () {
                                  ref
                                      .read(documentLibraryProvider.notifier)
                                      .selectDocumentForChat(doc.id);
                                  context.go('/chat');
                                },
                                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                                label: Text(loc.tr('docs_ask_in_chat')),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: appTheme.text,
                                  side: BorderSide(color: appTheme.border),
                                ),
                                onPressed: () => _showDocumentInspector(context, doc),
                                icon: const Icon(Icons.source_outlined, size: 16),
                                label: const Text('View Sections'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateNoteDialog extends StatefulWidget {
  final Future<void> Function(String title, String content) onSave;

  const _CreateNoteDialog({required this.onSave});

  @override
  State<_CreateNoteDialog> createState() => _CreateNoteDialogState();
}

class _CreateNoteDialogState extends State<_CreateNoteDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _contentCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    return AlertDialog(
      backgroundColor: appTheme.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgBorderRadius,
        side: BorderSide(color: appTheme.border),
      ),
      title: Row(
        children: [
          Icon(Icons.note_add_rounded, color: appTheme.primary, size: 22),
          const SizedBox(width: 8),
          Text(
            'Create Document Note',
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: appTheme.text,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('create_note_title_field'),
              controller: _titleCtrl,
              style: TextStyle(color: appTheme.text),
              decoration: InputDecoration(
                labelText: 'Note Title',
                hintText: 'e.g. Board Meeting Notes',
                labelStyle: TextStyle(color: appTheme.mutedText),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('create_note_content_field'),
              controller: _contentCtrl,
              maxLines: 7,
              style: TextStyle(color: appTheme.text),
              decoration: InputDecoration(
                labelText: 'Note Content',
                hintText: 'Paste or write your notes here to query them with citations...',
                alignLabelWithHint: true,
                labelStyle: TextStyle(color: appTheme.mutedText),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: appTheme.mutedText)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: appTheme.primary,
            foregroundColor: Colors.black,
          ),
          onPressed: () async {
            final title = _titleCtrl.text.trim();
            final body = _contentCtrl.text.trim();
            if (body.isEmpty) return;
            Navigator.of(context).pop();
            await widget.onSave(title, body);
          },
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Save Note'),
        ),
      ],
    );
  }
}
