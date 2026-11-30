import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/models/calendar_meeting.dart';
import 'package:hitech/features/briefing/models/weekly_report_data.dart';
import 'package:hitech/features/briefing/services/briefing_pdf_service.dart';

/// Modal bottom sheet that generates a HiTech-branded Executive PDF
/// (Daily Briefing or Weekly Report) and exposes Save, Share, and Print Preview
/// across Web, Mobile, and Desktop with loading, empty, and error states.
class BriefingExportSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final String filename;
  final List<String> includedSections;
  final Future<Uint8List> Function() pdfBuilder;

  const BriefingExportSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.filename,
    required this.includedSections,
    required this.pdfBuilder,
  });

  static Future<void> showDaily(
    BuildContext context, {
    required BriefingDigest digest,
    required List<ExecutiveTask> tasks,
    required List<CalendarMeeting> meetings,
    required String vaultSummary,
    Set<String> pinnedSignalIds = const {},
  }) {
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return _openSheet(
      context,
      BriefingExportSheet(
        title: 'Export Executive Briefing PDF',
        subtitle: digest.dateString,
        filename: 'HiTech_Executive_Briefing_$stamp.pdf',
        includedSections: [
          'KPI Summary',
          'Vault Status',
          '${digest.signals.length} Signals',
          '${meetings.length} Meetings',
          '${tasks.length} Tasks',
        ],
        pdfBuilder: () => BriefingPdfService.buildDailyBriefingPdf(
          digest: digest,
          tasks: tasks,
          meetings: meetings,
          vaultSummary: vaultSummary,
          pinnedSignalIds: pinnedSignalIds,
        ),
      ),
    );
  }

  static Future<void> showWeekly(
    BuildContext context, {
    required WeeklyReportSummary summary,
    String vaultSummary = 'Encrypted Sovereign Vault active',
  }) {
    final periodSlug = summary.period == WeeklyPeriod.thisWeek ? 'This_Week' : 'Last_Week';
    return _openSheet(
      context,
      BriefingExportSheet(
        title: 'Export Weekly Report PDF',
        subtitle: summary.rangeLabel,
        filename: 'HiTech_Weekly_Report_$periodSlug.pdf',
        includedSections: [
          '7-Day Mon-Sun Trend',
          '${summary.totalCompleted} Completed',
          '${summary.totalPending} Pending',
          '${summary.totalSignals} Signals',
          '${summary.completionRatePercent.round()}% Completion',
        ],
        pdfBuilder: () => BriefingPdfService.buildWeeklyReportPdf(
          summary: summary,
          vaultSummary: vaultSummary,
        ),
      ),
    );
  }

  static Future<void> _openSheet(BuildContext context, BriefingExportSheet sheet) {
    final appTheme = context.appTheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
        side: BorderSide(color: appTheme.border),
      ),
      builder: (_) => sheet,
    );
  }

  @override
  State<BriefingExportSheet> createState() => _BriefingExportSheetState();
}

class _BriefingExportSheetState extends State<BriefingExportSheet> {
  final GlobalKey _shareButtonKey = GlobalKey();
  bool _isGenerating = true;
  bool _isActionBusy = false;
  Uint8List? _pdfBytes;
  String? _errorMessage;
  String? _statusFeedback;

  @override
  void initState() {
    super.initState();
    _generatePdf();
  }

  Future<void> _generatePdf() async {
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
      _statusFeedback = null;
    });
    try {
      final bytes = await widget.pdfBuilder();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() {
          _isGenerating = false;
          _errorMessage = 'Generated PDF buffer was empty.';
        });
        return;
      }
      setState(() {
        _pdfBytes = bytes;
        _isGenerating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGenerating = false;
        _errorMessage = 'Could not generate PDF: $e';
      });
    }
  }

  Future<void> _handleSave() async {
    final bytes = _pdfBytes;
    if (bytes == null || _isActionBusy) return;
    setState(() {
      _isActionBusy = true;
      _statusFeedback = null;
    });
    try {
      final outcome = await BriefingPdfService.savePdf(
        bytes: bytes,
        filename: widget.filename,
      );
      if (!mounted) return;
      setState(() {
        _isActionBusy = false;
        _statusFeedback = outcome;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isActionBusy = false;
        _statusFeedback = 'Save failed: $e';
      });
    }
  }

  Future<void> _handleShare() async {
    final bytes = _pdfBytes;
    if (bytes == null || _isActionBusy) return;
    setState(() {
      _isActionBusy = true;
      _statusFeedback = null;
    });
    Rect? origin;
    final box = _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      origin = box.localToGlobal(Offset.zero) & box.size;
    }
    try {
      final shared = await BriefingPdfService.sharePdf(
        bytes: bytes,
        filename: widget.filename,
        subject: widget.title,
        text: '${widget.title} (${widget.subtitle})',
        shareOrigin: origin,
      );
      if (!mounted) return;
      setState(() {
        _isActionBusy = false;
        _statusFeedback = shared
            ? (kIsWeb ? 'PDF download / share triggered.' : 'Share sheet opened.')
            : 'Share is unavailable on this device.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isActionBusy = false;
        _statusFeedback = 'Share failed: $e';
      });
    }
  }

  Future<void> _handlePrintPreview() async {
    final bytes = _pdfBytes;
    if (bytes == null || _isActionBusy) return;
    setState(() {
      _isActionBusy = true;
      _statusFeedback = null;
    });
    try {
      final ok = await BriefingPdfService.previewOrPrintPdf(
        bytes: bytes,
        title: widget.filename,
      );
      if (!mounted) return;
      setState(() {
        _isActionBusy = false;
        _statusFeedback = ok ? 'Print preview completed.' : 'Print preview cancelled.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isActionBusy = false;
        _statusFeedback = 'Preview failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final primaryBtnText = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22.0, 14.0, 22.0, 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: appTheme.border,
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
            const SizedBox(height: 14.0),
            Row(
              children: [
                Container(
                  width: 38.0,
                  height: 38.0,
                  decoration: BoxDecoration(
                    color: appTheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11.0),
                    border: Border.all(
                      color: appTheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: appTheme.primary,
                    size: 20.0,
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: GoogleFonts.inter(
                          color: appTheme.text,
                          fontSize: 16.0,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        widget.subtitle,
                        style: GoogleFonts.inter(
                          color: appTheme.mutedText,
                          fontSize: 12.0,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: appTheme.mutedText),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16.0),
            if (_isGenerating) ...[
              Container(
                padding: const EdgeInsets.all(22.0),
                decoration: BoxDecoration(
                  color: appTheme.surfaceHigh,
                  borderRadius: BorderRadius.circular(14.0),
                  border: Border.all(color: appTheme.border),
                ),
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: appTheme.primary,
                    ),
                    const SizedBox(height: 12.0),
                    Text(
                      'Rendering HiTech-branded PDF...',
                      style: GoogleFonts.inter(
                        color: appTheme.text,
                        fontSize: 13.0,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      'Compiling KPI stats, signals, schedule, and vault status',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: appTheme.mutedText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: appTheme.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14.0),
                  border: Border.all(color: appTheme.error.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.error_outline_rounded, color: appTheme.error, size: 18.0),
                        const SizedBox(width: 8.0),
                        Text(
                          'PDF Generation Failed',
                          style: GoogleFonts.inter(
                            color: appTheme.text,
                            fontSize: 13.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6.0),
                    Text(
                      _errorMessage!,
                      style: GoogleFonts.inter(
                        color: appTheme.mutedText,
                        fontSize: 12.0,
                      ),
                    ),
                    const SizedBox(height: 12.0),
                    ElevatedButton.icon(
                      onPressed: _generatePdf,
                      icon: const Icon(Icons.refresh_rounded, size: 16.0),
                      label: const Text('Retry'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: appTheme.primary,
                        foregroundColor: primaryBtnText,
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_pdfBytes != null) ...[
              _buildReadyCard(appTheme, _pdfBytes!),
              if (_statusFeedback != null) ...[
                const SizedBox(height: 12.0),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 9.0),
                  decoration: BoxDecoration(
                    color: appTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: appTheme.primary.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: appTheme.primary, size: 16.0),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: Text(
                          _statusFeedback!,
                          style: GoogleFonts.inter(
                            color: appTheme.text,
                            fontSize: 12.0,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16.0),
              Wrap(
                spacing: 10.0,
                runSpacing: 10.0,
                children: [
                  ElevatedButton.icon(
                    onPressed: _isActionBusy ? null : _handleSave,
                    icon: const Icon(Icons.download_rounded, size: 18.0),
                    label: Text(kIsWeb ? 'Download PDF' : 'Save PDF'), // ignore: prefer_const_constructors
                    style: ElevatedButton.styleFrom(
                      backgroundColor: appTheme.primary,
                      foregroundColor: primaryBtnText,
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: _shareButtonKey,
                    onPressed: _isActionBusy ? null : _handleShare,
                    icon: const Icon(Icons.share_rounded, size: 18.0),
                    label: const Text('Share'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appTheme.text,
                      side: BorderSide(color: appTheme.border),
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isActionBusy ? null : _handlePrintPreview,
                    icon: const Icon(Icons.print_rounded, size: 18.0),
                    label: const Text('Preview / Print'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appTheme.text,
                      side: BorderSide(color: appTheme.border),
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
                    ),
                  ),
                ],
              ),
              if (_isActionBusy) ...[
                const SizedBox(height: 12.0),
                LinearProgressIndicator(
                  minHeight: 2.5,
                  color: appTheme.primary,
                  backgroundColor: appTheme.border,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReadyCard(AppThemeExtension appTheme, Uint8List bytes) {
    final sizeKb = (bytes.length / 1024.0).toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: appTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_rounded, color: appTheme.success, size: 18.0),
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  widget.filename,
                  style: GoogleFonts.inter(
                    color: appTheme.text,
                    fontSize: 13.0,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: appTheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6.0),
                ),
                child: Text(
                  '$sizeKb KB',
                  style: GoogleFonts.inter(
                    color: appTheme.primary,
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10.0),
          Wrap(
            spacing: 6.0,
            runSpacing: 6.0,
            children: widget.includedSections.map((section) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: appTheme.surface,
                  borderRadius: BorderRadius.circular(7.0),
                  border: Border.all(color: appTheme.border),
                ),
                child: Text(
                  section,
                  style: GoogleFonts.inter(
                    color: appTheme.mutedText,
                    fontSize: 11.0,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
