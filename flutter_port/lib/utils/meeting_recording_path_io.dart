import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> createTempMeetingRecordingPath(String filename) async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}${Platform.pathSeparator}$filename';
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
