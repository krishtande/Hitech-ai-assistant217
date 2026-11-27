import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Rect;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/models/calendar_meeting.dart';
import 'package:hitech/features/briefing/models/weekly_report_data.dart';

/// Builds HiTech-branded PDF documents for Daily Briefing & Weekly Report
/// and executes cross-platform Save, Print Preview, and Share flows (Web / Mobile / Desktop).
class BriefingPdfService {
  BriefingPdfService._();

  static const PdfColor _obsidianBg = PdfColor.fromInt(0xFF10131D);
  static const PdfColor _goldAccent = PdfColor.fromInt(0xFFD4AF37);
  static const PdfColor _slateDark = PdfColor.fromInt(0xFF1E2433);
  static const PdfColor _mutedText = PdfColor.fromInt(0xFF5D657A);
  static const PdfColor _softSurface = PdfColor.fromInt(0xFFF5F6FA);
  static const PdfColor _borderLight = PdfColor.fromInt(0xFFDDE2EE);
  static const PdfColor _emerald = PdfColor.fromInt(0xFF0E9F6E);
  static const PdfColor _amber = PdfColor.fromInt(0xFFD97706);

  /// Strips emojis / unsupported non-Latin glyphs for crisp Type1 PDF Helvetica output.
  static String _safeText(String input) {
    final cleaned = input
        .replaceAll('—', ' - ')
        .replaceAll('–', ' - ')
        .replaceAll('•', '*')
        .replaceAll('₹', 'Rs. ')
        .replaceAll(RegExp(r'[^\x20-\x7E\n\r\t]'), '')
        .replaceAll(RegExp(r' {2,}'), ' ')
        .trim();
    return cleaned.isEmpty ? '-' : cleaned;
  }

  /// Generates a formatted, branded PDF for the Executive Daily Briefing.
  static Future<Uint8List> buildDailyBriefingPdf({
    required BriefingDigest digest,
    required List<ExecutiveTask> tasks,
    required List<CalendarMeeting> meetings,
    required String vaultSummary,
    Set<String> pinnedSignalIds = const {},
  }) async {
    final doc = pw.Document(
      title: 'HiTech Executive Briefing - ${digest.dateString}',
      author: 'HiTech Sovereign Intelligence',
    );

    final pendingTasks = tasks.where((t) => !t.isCompleted).toList();
    final completedTasks = tasks.where((t) => t.isCompleted).toList();
    final highImpactCount = digest.signals
        .where((s) => s.impactLevel.toLowerCase() == 'high')
        .length;
    final generatedAt = DateFormat('dd MMM yyyy, h:mm a').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => ctx.pageNumber == 1
            ? _buildBrandedHeader(
                title: 'EXECUTIVE DAILY BRIEFING',
                subtitle: '${_safeText(digest.greeting)} | ${_safeText(digest.dateString)}',
                timestamp: 'Generated $generatedAt',
              )
            : _buildCompactHeader('HiTech Executive Briefing'),
        footer: (ctx) => _buildBrandedFooter(ctx),
        build: (ctx) => [
          pw.SizedBox(height: 14),
          // KPI Stats Row
          pw.Row(
            children: [
              _kpiBox('PENDING TASKS', '${pendingTasks.length}', _amber),
              pw.SizedBox(width: 8),
              _kpiBox('COMPLETED TASKS', '${completedTasks.length}', _emerald),
              pw.SizedBox(width: 8),
              _kpiBox('LIVE SIGNALS', '${digest.signals.length} ($highImpactCount High)', _goldAccent),
              pw.SizedBox(width: 8),
              _kpiBox('MEETINGS TODAY', '${meetings.length}', _obsidianBg),
            ],
          ),
          pw.SizedBox(height: 16),

          // Vault Status Banner
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _softSurface,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderLight),
            ),
            child: pw.Row(
              children: [
                pw.Text(
                  'SOVEREIGN VAULT: ',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _obsidianBg,
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    _safeText(vaultSummary),
                    style: const pw.TextStyle(fontSize: 9, color: _mutedText),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Executive Synthesis
          _sectionTitle('Executive Synthesis'),
          pw.SizedBox(height: 6),
          pw.Text(
            _safeText(digest.executiveSummary),
            style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 3, color: _slateDark),
          ),
          if (digest.keyTakeaways.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            for (final tk in digest.keyTakeaways.take(5))
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text(
                  '* ${_safeText(tk)}',
                  style: const pw.TextStyle(fontSize: 9.5, color: _mutedText),
                ),
              ),
          ],
          pw.SizedBox(height: 16),

          // Intelligence Signals
          _sectionTitle('Priority Intelligence Signals (${digest.signals.length})'),
          pw.SizedBox(height: 8),
          if (digest.signals.isEmpty)
            pw.Text('No signals captured today.', style: const pw.TextStyle(fontSize: 10, color: _mutedText))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: _obsidianBg),
              cellStyle: const pw.TextStyle(fontSize: 8.8, color: _slateDark),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              border: pw.TableBorder.all(color: _borderLight, width: 0.5),
              headers: ['Impact', 'Headline', 'Category', 'Pin'],
              data: digest.signals.take(10).map((s) {
                final pinned = pinnedSignalIds.contains(s.id) ? 'Pinned' : '-';
                return [
                  _safeText(s.impactLevel.toUpperCase()),
                  _safeText(s.headline),
                  _safeText(s.category),
                  pinned,
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 16),

          // Aaj Ki Meetings
          _sectionTitle("Today's Meetings (${meetings.length})"),
          pw.SizedBox(height: 6),
          if (meetings.isEmpty)
            pw.Text('No meetings or reminders scheduled today.',
                style: const pw.TextStyle(fontSize: 9.5, color: _mutedText))
          else
            for (final m in meetings.take(10))
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 4),
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _borderLight, width: 0.6),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  children: [
                    pw.SizedBox(
                      width: 85,
                      child: pw.Text(
                        _safeText(m.timeLabel),
                        style: const pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: _amber,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        _safeText(m.title),
                        style: const pw.TextStyle(fontSize: 9.5, color: _slateDark),
                      ),
                    ),
                    pw.Text(
                      _safeText(m.sourceDisplayLabel),
                      style: const pw.TextStyle(fontSize: 8, color: _mutedText),
                    ),
                  ],
                ),
              ),
          pw.SizedBox(height: 16),

          // Actionable Tasks
          _sectionTitle('Actionable Tasks (${tasks.length})'),
          pw.SizedBox(height: 6),
          if (tasks.isEmpty)
            pw.Text('No tasks recorded.', style: const pw.TextStyle(fontSize: 9.5, color: _mutedText))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: _obsidianBg),
              cellStyle: const pw.TextStyle(fontSize: 8.8, color: _slateDark),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              border: pw.TableBorder.all(color: _borderLight, width: 0.5),
              headers: ['Status', 'Task', 'Priority', 'Due'],
              data: tasks.take(15).map((t) {
                return [
                  t.isCompleted ? 'Done' : 'Pending',
                  _safeText(t.title),
                  _safeText(t.priority),
                  _safeText(t.dueTime),
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  /// Generates a formatted, branded PDF for the 7-day Weekly Intelligence Report.
  static Future<Uint8List> buildWeeklyReportPdf({
    required WeeklyReportSummary summary,
    String vaultSummary = 'Encrypted Sovereign Vault active',
  }) async {
    final doc = pw.Document(
      title: 'HiTech Weekly Report - ${summary.rangeLabel}',
      author: 'HiTech Sovereign Intelligence',
    );
    final generatedAt = DateFormat('dd MMM yyyy, h:mm a').format(DateTime.now());
    final periodTitle = summary.period == WeeklyPeriod.thisWeek
        ? 'THIS WEEK'
        : 'LAST WEEK';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _buildBrandedHeader(
          title: 'HITECH WEEKLY REPORT ($periodTitle)',
          subtitle: '7-Day Execution & Signal Telemetry | ${_safeText(summary.rangeLabel)}',
          timestamp: 'Generated $generatedAt',
        ),
        footer: (ctx) => _buildBrandedFooter(ctx),
        build: (ctx) => [
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              _kpiBox('COMPLETED TASKS', '${summary.totalCompleted}', _emerald),
              pw.SizedBox(width: 8),
              _kpiBox('PENDING TASKS', '${summary.totalPending}', _amber),
              pw.SizedBox(width: 8),
              _kpiBox(
                'COMPLETION RATE',
                '${summary.completionRatePercent.round()}%',
                _goldAccent,
              ),
              pw.SizedBox(width: 8),
              _kpiBox('TOTAL SIGNALS', '${summary.totalSignals}', _obsidianBg),
            ],
          ),
          pw.SizedBox(height: 18),

          _sectionTitle('Daily Trend Breakdown (Mon - Sun)'),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _obsidianBg),
            cellStyle: const pw.TextStyle(fontSize: 9.5, color: _slateDark),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            border: pw.TableBorder.all(color: _borderLight, width: 0.5),
            headers: ['Day', 'Date', 'Completed', 'Pending', 'Signals'],
            data: summary.days.map((d) {
              return [
                d.dayLabel,
                DateFormat('dd MMM').format(d.date),
                '${d.completedTasks}',
                '${d.pendingTasks}',
                '${d.signalsCount}',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 18),

          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _softSurface,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderLight),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Executive Reflection',
                  style: const pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _obsidianBg,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Completed ${summary.totalCompleted} of ${summary.totalTasks} tasks '
                  '(${summary.completionRatePercent.toStringAsFixed(0)}% completion) while tracking '
                  '${summary.totalSignals} intelligence signals across ${_safeText(summary.rangeLabel)}. '
                  '${_safeText(vaultSummary)}',
                  style: const pw.TextStyle(fontSize: 9.5, lineSpacing: 3, color: _mutedText),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Cross-platform Save: triggers browser file download on Web, or Save File dialog on Desktop/Mobile.
  static Future<String> savePdf({
    required Uint8List bytes,
    required String filename,
  }) async {
    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      return 'Downloaded $filename';
    }

    var savedPath = await FilePicker.saveFile(
      dialogTitle: 'Save Executive PDF',
      fileName: filename,
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      bytes: bytes,
    );

    if (savedPath == null || savedPath.trim().isEmpty) {
      return 'Save cancelled';
    }
    if (!savedPath.toLowerCase().endsWith('.pdf')) {
      savedPath = '$savedPath.pdf';
    }

    // On Desktop, FilePicker returns the destination path without writing bytes automatically.
    try {
      await XFile.fromData(
        bytes,
        mimeType: 'application/pdf',
        name: filename,
      ).saveTo(savedPath);
    } catch (_) {
      // Android/iOS already write via bytes param when supported
    }

    return 'Saved to $savedPath';
  }

  /// Cross-platform Print / PDF Preview dialog.
  static Future<bool> previewOrPrintPdf({
    required Uint8List bytes,
    required String title,
  }) async {
    return Printing.layoutPdf(
      name: title,
      onLayout: (_) async => bytes,
    );
  }

  /// Cross-platform Share sheet (`share_plus`), falling back to `Printing.sharePdf`.
  static Future<bool> sharePdf({
    required Uint8List bytes,
    required String filename,
    required String subject,
    required String text,
    Rect? shareOrigin,
  }) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'application/pdf',
              name: filename,
            ),
          ],
          subject: subject,
          text: text,
          sharePositionOrigin: shareOrigin,
        ),
      );
      if (result.status != ShareResultStatus.unavailable) {
        return true;
      }
    } catch (_) {
      // Fall back to printing share/download cleanly
    }
    return Printing.sharePdf(bytes: bytes, filename: filename);
  }

  static pw.Widget _buildBrandedHeader({
    required String title,
    required String subtitle,
    required String timestamp,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _obsidianBg,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _goldAccent, width: 1.2),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: const pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: _goldAccent,
                    letterSpacing: 1.0,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  subtitle,
                  style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.white),
                ),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'HITECH AI',
                style: const pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                timestamp,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey300),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCompactHeader(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            title,
            style: const pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _mutedText,
            ),
          ),
          pw.Text(
            'HiTech Sovereign Intelligence',
            style: const pw.TextStyle(fontSize: 8, color: _mutedText),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBrandedFooter(pw.Context ctx) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _borderLight, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Confidential * Prepared by HiTech Executive Core',
            style: const pw.TextStyle(fontSize: 8, color: _mutedText),
          ),
          pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: _mutedText),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionTitle(String text) {
    return pw.Row(
      children: [
        pw.Container(width: 4, height: 13, color: _goldAccent),
        pw.SizedBox(width: 6),
        pw.Text(
          text,
          style: const pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _obsidianBg,
          ),
        ),
      ],
    );
  }

  static pw.Widget _kpiBox(String label, String value, PdfColor accent) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(9),
        decoration: pw.BoxDecoration(
          color: _softSurface,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: _borderLight, width: 0.8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: _mutedText,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              _safeText(value),
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

