import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

String _sanitizeAudioFilename(String raw) {
  final base = raw.split(RegExp(r'[/\\]')).last.trim();
  final cleaned = base
      .replaceAll('..', '')
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  return cleaned.isNotEmpty ? cleaned : 'audio.wav';
}

Future<String?> saveAudioFileToDevice({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  Directory? targetDir;
  try {
    targetDir = await getDownloadsDirectory();
  } catch (_) {
    targetDir = null;
  }
  targetDir ??= await getApplicationDocumentsDirectory();

  final safeName = _sanitizeAudioFilename(filename);
  final file = File('${targetDir.path}${Platform.pathSeparator}$safeName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
