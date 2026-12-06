import 'dart:typed_data';

import 'audio_file_saver_stub.dart'
    if (dart.library.io) 'audio_file_saver_io.dart' as impl;

/// Saves generated voice audio bytes to the device (Downloads/Documents on mobile & desktop,
/// or share/download sheet on web) and returns the saved path or filename.
Future<String?> saveAudioFileToDevice({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) {
  return impl.saveAudioFileToDevice(
    bytes: bytes,
    filename: filename,
    mimeType: mimeType,
  );
}
