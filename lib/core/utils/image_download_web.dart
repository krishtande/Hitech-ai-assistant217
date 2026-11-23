// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> downloadImageBytes(
  Uint8List bytes, {
  required String fileName,
  String format = 'png',
}) async {
  try {
    final mimeType = format.toLowerCase() == 'jpg' || format.toLowerCase() == 'jpeg'
        ? 'image/jpeg'
        : 'image/png';
    final fullFileName = fileName.endsWith('.$format') ? fileName : '$fileName.$format';

    final blob = html.Blob([bytes], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', fullFileName)
      ..style.display = 'none';

    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);

    return fullFileName;
  } catch (_) {
    return null;
  }
}
