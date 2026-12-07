import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

Future<Directory?> _historyDir() async {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return null;
  }
  try {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}${Platform.pathSeparator}image_studio_history');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  } catch (_) {
    return null;
  }
}

Future<bool> writeHistoryImageFile(String id, Uint8List bytes) async {
  try {
    final dir = await _historyDir();
    if (dir == null) return false;
    final file = File('${dir.path}${Platform.pathSeparator}$id.png');
    await file.writeAsBytes(bytes, flush: true);
    return true;
  } catch (_) {
    return false;
  }
}

Future<Uint8List?> readHistoryImageFile(String id) async {
  try {
    final dir = await _historyDir();
    if (dir == null) return null;
    final file = File('${dir.path}${Platform.pathSeparator}$id.png');
    if (!await file.exists()) return null;
    final data = await file.readAsBytes();
    return data.isEmpty ? null : data;
  } catch (_) {
    return null;
  }
}

Future<void> deleteHistoryImageFile(String id) async {
  try {
    final dir = await _historyDir();
    if (dir == null) return;
    final file = File('${dir.path}${Platform.pathSeparator}$id.png');
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

Future<void> clearAllHistoryImageFiles() async {
  try {
    final dir = await _historyDir();
    if (dir != null && await dir.exists()) {
      await dir.delete(recursive: true);
    }
  } catch (_) {}
}
