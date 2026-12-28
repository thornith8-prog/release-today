import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

Future<String?> saveAudioFileToDevice({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: mimeType,
          name: filename,
        ),
      ],
    ),
  );
  return filename;
}
