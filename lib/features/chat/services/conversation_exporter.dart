import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

/// Exports conversations into formatted Markdown or pure-Dart luxury styled PDF documents
class ConversationExporter {
  static final _dateFormat = DateFormat('MMMM d, yyyy · h:mm a');

  /// Formats a conversation into a publication-grade Markdown transcript
  static String exportToMarkdown(Conversation conversation) {
    final buffer = StringBuffer();

    buffer.writeln('# ${conversation.title}');
    buffer.writeln();
    buffer.writeln('> **HiTech Sovereign Intelligence Transcript**');
    buffer.writeln('> ');
    buffer.writeln('> - **Created:** ${_dateFormat.format(conversation.createdAt)}');
    buffer.writeln('> - **Last Updated:** ${_dateFormat.format(conversation.updatedAt)}');
    buffer.writeln('> - **Total Messages:** ${conversation.messages.length}');
    if (conversation.isVault) {
      buffer.writeln('> - **Security Classification:** 🔒 ZERO-KNOWLEDGE PRIVATE VAULT (DECRYPTED ON-DEVICE)');
    } else {
      buffer.writeln('> - **Security Classification:** 🛡️ ON-DEVICE LOCAL PERSISTENCE');
    }
    if (conversation.folder != null) {
      buffer.writeln('> - **Folder:** ${conversation.folder}');
    }
    if (conversation.tags.isNotEmpty) {
      buffer.writeln('> - **Tags:** ${conversation.tags.join(', ')}');
    }
    buffer.writeln();
    buffer.writeln('---');
    buffer.writeln();

    for (int i = 0; i < conversation.messages.length; i++) {
      final msg = conversation.messages[i];
      final isUser = msg.role == MessageRole.user;
      final roleTitle = isUser ? '👤 Executive User' : '🤖 HiTech Luxury Core';
      final timestampStr = _dateFormat.format(msg.createdAt);

      buffer.writeln('### $roleTitle');
      buffer.writeln('*$timestampStr*');
      buffer.writeln();
      buffer.writeln(msg.text);
      buffer.writeln();
      buffer.writeln('---');
      buffer.writeln();
    }

    buffer.writeln();
    buffer.writeln('Generated on ${_dateFormat.format(DateTime.now())} by HiTech Luxury AI Assistant.');

    return buffer.toString();
  }

  /// Builds a valid standard PDF-1.4 binary document from the conversation
  static List<int> exportToPdf(Conversation conversation) {
    final pdf = _PureDartPdfBuilder();

    pdf.addTitle('HiTech Sovereign AI · Executive Transcript');
    pdf.addHeaderSubtitle(conversation.title);
    pdf.addMetadataLine('Created: ${_dateFormat.format(conversation.createdAt)} | Messages: ${conversation.messages.length}');
    if (conversation.isVault) {
      pdf.addMetadataLine('Security: ZERO-KNOWLEDGE PRIVATE VAULT (AES-256-GCM)');
    }
    pdf.addHorizontalRule();

    for (final msg in conversation.messages) {
      final isUser = msg.role == MessageRole.user;
      final sender = isUser ? 'EXECUTIVE USER' : 'HITECH LUXURY CORE';
      final time = DateFormat('h:mm a').format(msg.createdAt);

      pdf.addMessage(sender: sender, timestamp: time, text: msg.text, isUser: isUser);
    }

    return pdf.build();
  }

  /// Verifies whether exporting this conversation requires an active Vault unlock
  static bool requiresVaultUnlock(Conversation conversation, bool isVaultUnlocked) {
    if (conversation.isVault && !isVaultUnlocked) {
      return true;
    }
    return false;
  }
}

/// Pure-Dart vector PDF generator implementing standard PDF 1.4 syntax
class _PureDartPdfBuilder {
  final List<_PdfContentItem> _items = [];

  void addTitle(String title) {
    _items.add(_PdfContentItem(type: _ItemType.title, text: title));
  }

  void addHeaderSubtitle(String subtitle) {
    _items.add(_PdfContentItem(type: _ItemType.subtitle, text: subtitle));
  }

  void addMetadataLine(String meta) {
    _items.add(_PdfContentItem(type: _ItemType.metadata, text: meta));
  }

  void addHorizontalRule() {
    _items.add(const _PdfContentItem(type: _ItemType.rule, text: ''));
  }

  void addMessage({
    required String sender,
    required String timestamp,
    required String text,
    required bool isUser,
  }) {
    _items.add(_PdfContentItem(
      type: _ItemType.message,
      text: text,
      sender: sender,
      timestamp: timestamp,
      isUser: isUser,
    ));
  }

  List<int> build() {
    final streamBuffer = StringBuffer();

    // Standard page geometry: 612 x 792 points (Letter)
    const pageWidth = 612.0;
    const pageHeight = 792.0;
    const margin = 45.0;

    double y = pageHeight - margin;

    // Header styling: Champagne gold banner & branding
    streamBuffer.writeln('q'); // save state
    // Gold accent bar top: (0.83, 0.68, 0.21 is Champagne Gold #D4AF37)
    streamBuffer.writeln('0.831 0.686 0.216 rg');
    streamBuffer.writeln('$margin ${y - 4} ${pageWidth - (margin * 2)} 3 re f');
    streamBuffer.writeln('Q'); // restore state

    y -= 24;

    for (final item in _items) {
      if (y < 60) {
        // Page overflow prevention
        break;
      }

      switch (item.type) {
        case _ItemType.title:
          streamBuffer.writeln('BT');
          streamBuffer.writeln('/F2 15 Tf');
          streamBuffer.writeln('0.831 0.686 0.216 rg');
          streamBuffer.writeln('$margin $y Td');
          streamBuffer.writeln('(${_escapePdf(item.text)}) Tj');
          streamBuffer.writeln('ET');
          y -= 20;
          break;

        case _ItemType.subtitle:
          streamBuffer.writeln('BT');
          streamBuffer.writeln('/F2 13 Tf');
          streamBuffer.writeln('0.1 0.1 0.1 rg');
          streamBuffer.writeln('$margin $y Td');
          streamBuffer.writeln('(${_escapePdf(item.text)}) Tj');
          streamBuffer.writeln('ET');
          y -= 16;
          break;

        case _ItemType.metadata:
          streamBuffer.writeln('BT');
          streamBuffer.writeln('/F1 9 Tf');
          streamBuffer.writeln('0.45 0.45 0.45 rg');
          streamBuffer.writeln('$margin $y Td');
          streamBuffer.writeln('(${_escapePdf(item.text)}) Tj');
          streamBuffer.writeln('ET');
          y -= 13;
          break;

        case _ItemType.rule:
          streamBuffer.writeln('q');
          streamBuffer.writeln('0.88 0.88 0.88 RG');
          streamBuffer.writeln('0.8 w');
          streamBuffer.writeln('$margin $y m ${pageWidth - margin} $y l S');
          streamBuffer.writeln('Q');
          y -= 18;
          break;

        case _ItemType.message:
          final sender = item.sender ?? 'SPEAKER';
          final time = item.timestamp ?? '';
          final isUser = item.isUser ?? false;

          // Sender header
          streamBuffer.writeln('BT');
          streamBuffer.writeln('/F2 10 Tf');
          if (isUser) {
            streamBuffer.writeln('0.2 0.4 0.7 rg');
          } else {
            streamBuffer.writeln('0.7 0.55 0.15 rg');
          }
          streamBuffer.writeln('$margin $y Td');
          streamBuffer.writeln('(${_escapePdf('$sender · $time')}) Tj');
          streamBuffer.writeln('ET');
          y -= 14;

          // Message body (wrapped lines)
          final lines = _wrapText(item.text, 82);
          for (final line in lines) {
            if (y < 45) break;
            streamBuffer.writeln('BT');
            streamBuffer.writeln('/F1 9.5 Tf');
            streamBuffer.writeln('0.15 0.15 0.15 rg');
            streamBuffer.writeln('$margin $y Td');
            streamBuffer.writeln('(${_escapePdf(line)}) Tj');
            streamBuffer.writeln('ET');
            y -= 12;
          }
          y -= 10;
          break;
      }
    }

    final contentStream = streamBuffer.toString();
    final streamBytes = utf8.encode(contentStream);

    // Assemble valid PDF document
    final docBuffer = StringBuffer();
    docBuffer.writeln('%PDF-1.4');

    final offsets = <int>[];

    // Obj 1: Catalog
    offsets.add(docBuffer.length);
    docBuffer.writeln('1 0 obj');
    docBuffer.writeln('<< /Type /Catalog /Pages 2 0 R >>');
    docBuffer.writeln('endobj');

    // Obj 2: Pages
    offsets.add(docBuffer.length);
    docBuffer.writeln('2 0 obj');
    docBuffer.writeln('<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
    docBuffer.writeln('endobj');

    // Obj 3: Page
    offsets.add(docBuffer.length);
    docBuffer.writeln('3 0 obj');
    docBuffer.writeln('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R /F2 6 0 R >> >> >>');
    docBuffer.writeln('endobj');

    // Obj 4: Content Stream
    offsets.add(docBuffer.length);
    docBuffer.writeln('4 0 obj');
    docBuffer.writeln('<< /Length ${streamBytes.length} >>');
    docBuffer.writeln('stream');
    docBuffer.write(contentStream);
    docBuffer.writeln('endstream');
    docBuffer.writeln('endobj');

    // Obj 5: Font Regular (Helvetica)
    offsets.add(docBuffer.length);
    docBuffer.writeln('5 0 obj');
    docBuffer.writeln('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');
    docBuffer.writeln('endobj');

    // Obj 6: Font Bold (Helvetica-Bold)
    offsets.add(docBuffer.length);
    docBuffer.writeln('6 0 obj');
    docBuffer.writeln('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>');
    docBuffer.writeln('endobj');

    // Cross-Reference Table
    final xrefStart = docBuffer.length;
    docBuffer.writeln('xref');
    docBuffer.writeln('0 7');
    docBuffer.writeln('0000000000 65535 f ');
    for (final offset in offsets) {
      docBuffer.writeln('${offset.toString().padLeft(10, '0')} 00000 n ');
    }

    docBuffer.writeln('trailer');
    docBuffer.writeln('<< /Size 7 /Root 1 0 R >>');
    docBuffer.writeln('startxref');
    docBuffer.writeln('$xrefStart');
    docBuffer.write('%%EOF');

    return latin1.encode(docBuffer.toString());
  }

  static String _escapePdf(String text) {
    return text
        .replaceAll('\\', '\\\\')
        .replaceAll('(', '\\(')
        .replaceAll(')', '\\)')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' '); // ASCII printable only in standard Type1 font
  }

  static List<String> _wrapText(String text, int maxChars) {
    final lines = <String>[];
    for (final paragraph in text.split('\n')) {
      final words = paragraph.split(' ');
      var currentLine = StringBuffer();
      for (final w in words) {
        if (currentLine.length + w.length + 1 > maxChars) {
          if (currentLine.isNotEmpty) {
            lines.add(currentLine.toString());
            currentLine = StringBuffer();
          }
        }
        if (currentLine.isNotEmpty) currentLine.write(' ');
        currentLine.write(w);
      }
      if (currentLine.isNotEmpty) {
        lines.add(currentLine.toString());
      }
    }
    return lines;
  }
}

enum _ItemType { title, subtitle, metadata, rule, message }

class _PdfContentItem {
  final _ItemType type;
  final String text;
  final String? sender;
  final String? timestamp;
  final bool? isUser;

  const _PdfContentItem({
    required this.type,
    required this.text,
    this.sender,
    this.timestamp,
    this.isUser,
  });
}
