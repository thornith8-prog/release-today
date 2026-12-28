import 'dart:io';

import 'package:path_provider/path_provider.dart';

String _sanitizeRecordingFilename(String raw) {
  final base = raw.split(RegExp(r'[/\\]')).last.trim();
  final cleaned = base
      .replaceAll('..', '')
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  return cleaned.isNotEmpty ? cleaned : 'meeting-recording.m4a';
}

Future<String> createTempMeetingRecordingPath(String filename) async {
  final dir = await getTemporaryDirectory();
  final safeName = _sanitizeRecordingFilename(filename);
  return '${dir.path}${Platform.pathSeparator}$safeName';
}

Future<void> deleteTempMeetingRecordingPath(String? path) async {
  if (path == null || path.trim().isEmpty) return;
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {
    // Best-effort cleanup
  }
}
