import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

Future<String?> downloadImageBytes(
  Uint8List bytes, {
  required String fileName,
  String format = 'png',
}) async {
  try {
    String? outputPath = await FilePicker.saveFile(
      dialogTitle: 'Save Image',
      fileName: fileName.endsWith('.$format') ? fileName : '$fileName.$format',
      type: FileType.custom,
      allowedExtensions: [format, 'png', 'jpg', 'jpeg'],
    );

    if (outputPath != null && outputPath.isNotEmpty) {
      if (!outputPath.toLowerCase().endsWith('.$format')) {
        outputPath = '$outputPath.$format';
      }
      final file = File(outputPath);
      await file.writeAsBytes(bytes);
      return outputPath;
    }
  } catch (_) {
    // Return null on cancel or error
  }
  return null;
}
