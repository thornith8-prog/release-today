const int kMeetingMaxUploadBytes = 25 * 1024 * 1024; // 25 MB

const Set<String> kMeetingAcceptedMimeTypes = {
  'audio/wav',
  'audio/wave',
  'audio/x-wav',
  'audio/mpeg',
  'audio/mp3',
  'audio/mp4',
  'audio/m4a',
  'audio/x-m4a',
  'audio/aac',
  'audio/webm',
  'audio/ogg',
  'audio/flac',
  'audio/x-flac',
  'video/webm',
};

const Set<String> kMeetingAcceptedExtensions = {
  'wav',
  'mp3',
  'm4a',
  'aac',
  'webm',
  'ogg',
  'oga',
  'opus',
  'flac',
  'mp4',
};

enum MeetingFileValidationError {
  emptyFile,
  fileTooLarge,
  unsupportedType,
}

class MeetingFileValidationResult {
  const MeetingFileValidationResult.ok()
      : ok = true,
        error = null;

  const MeetingFileValidationResult.fail(this.error) : ok = false;

  final bool ok;
  final MeetingFileValidationError? error;
}

MeetingFileValidationResult validateMeetingAudioFile({
  required int sizeBytes,
  String? mimeType,
  String? filename,
}) {
  if (sizeBytes <= 0) {
    return const MeetingFileValidationResult.fail(
      MeetingFileValidationError.emptyFile,
    );
  }
  if (sizeBytes > kMeetingMaxUploadBytes) {
    return const MeetingFileValidationResult.fail(
      MeetingFileValidationError.fileTooLarge,
    );
  }

  final normalizedMime =
      (mimeType ?? '').split(';').first.trim().toLowerCase();
  final rawName = (filename ?? '').trim();
  final dotIdx = rawName.lastIndexOf('.');
  final ext = dotIdx >= 0 && dotIdx < rawName.length - 1
      ? rawName.substring(dotIdx + 1).trim().toLowerCase()
      : '';

  final mimeOk = normalizedMime.startsWith('audio/') ||
      kMeetingAcceptedMimeTypes.contains(normalizedMime);
  final extOk = ext.isNotEmpty && kMeetingAcceptedExtensions.contains(ext);

  if (!mimeOk && !extOk) {
    return const MeetingFileValidationResult.fail(
      MeetingFileValidationError.unsupportedType,
    );
  }
  return const MeetingFileValidationResult.ok();
}

String mimeTypeFromAudioFilename(String filename, {String fallback = 'audio/wav'}) {
  final dotIdx = filename.lastIndexOf('.');
  final ext = dotIdx >= 0 && dotIdx < filename.length - 1
      ? filename.substring(dotIdx + 1).trim().toLowerCase()
      : '';
  switch (ext) {
    case 'wav':
      return 'audio/wav';
    case 'mp3':
      return 'audio/mpeg';
    case 'm4a':
    case 'mp4':
      return 'audio/mp4';
    case 'aac':
      return 'audio/aac';
    case 'webm':
      return 'audio/webm';
    case 'ogg':
    case 'oga':
    case 'opus':
      return 'audio/ogg';
    case 'flac':
      return 'audio/flac';
    default:
      return fallback;
  }
}

String formatMeetingDuration(int totalSeconds) {
  final safe = totalSeconds > 0 ? totalSeconds : 0;
  final hrs = safe ~/ 3600;
  final mins = (safe % 3600) ~/ 60;
  final secs = safe % 60;
  final mm = mins.toString().padLeft(2, '0');
  final ss = secs.toString().padLeft(2, '0');
  if (hrs > 0) {
    final hh = hrs.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
  return '$mm:$ss';
}

String formatAudioSize(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).round();
    return '${kb < 1 ? 1 : kb} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Recursively extracts the transcript string from common speech-to-text JSON payloads.
String extractTranscriptText(Object? payload) {
  if (payload is String) {
    return payload.trim();
  }
  if (payload is List) {
    final parts = payload
        .map(extractTranscriptText)
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.join(' ').trim();
  }
  if (payload is Map) {
    const keys = [
      'text',
      'transcript',
      'transcription',
      'result',
      'output',
      'content',
      'speech',
      'message',
      'data',
    ];
    for (final key in keys) {
      if (payload.containsKey(key) && payload[key] != null) {
        final extracted = extractTranscriptText(payload[key]);
        if (extracted.isNotEmpty) return extracted;
      }
    }
  }
  return '';
}

/// Recursively extracts summary text from common summarization JSON payloads.
String extractSummaryText(Object? payload) {
  if (payload is String) {
    return payload.trim();
  }
  if (payload is List) {
    final parts = payload
        .map(extractSummaryText)
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.join('\n').trim();
  }
  if (payload is Map) {
    const keys = [
      'summary',
      'summary_text',
      'summarized_text',
      'result',
      'output',
      'text',
      'content',
      'message',
      'data',
    ];
    for (final key in keys) {
      if (payload.containsKey(key) && payload[key] != null) {
        final extracted = extractSummaryText(payload[key]);
        if (extracted.isNotEmpty) return extracted;
      }
    }
  }
  return '';
}

/// Splits English, Khmer, or mixed-language transcripts into natural streaming chunks
/// while keeping Khmer dependent vowels and coeng subscripts attached cleanly.
List<String> tokenizeForStream(String text) {
  if (text.isEmpty) return const [];
  final matches = RegExp(r'(\S+|\s+)').allMatches(text);
  final tokens = <String>[];

  for (final match in matches) {
    final run = match.group(0) ?? '';
    if (run.isEmpty) continue;

    if (RegExp(r'^\s+$').hasMatch(run)) {
      if (tokens.isNotEmpty) {
        tokens[tokens.length - 1] = '${tokens.last}$run';
      } else {
        tokens.add(run);
      }
      continue;
    }

    final runes = run.runes.toList(growable: false);
    if (runes.length <= 10) {
      tokens.add(run);
      continue;
    }

    final buf = StringBuffer();
    var baseCount = 0;
    for (var i = 0; i < runes.length; i += 1) {
      final code = runes[i];
      final isKhmerDependent =
          (code >= 0x17B6 && code <= 0x17D3) || code == 0x17DD || code == 0x17D2;
      final prevWasCoeng = i > 0 && runes[i - 1] == 0x17D2;

      buf.writeCharCode(code);
      if (!isKhmerDependent && !prevWasCoeng) {
        baseCount += 1;
      }

      final nextCode = i + 1 < runes.length ? runes[i + 1] : 0;
      final nextIsDependent =
          (nextCode >= 0x17B6 && nextCode <= 0x17D3) ||
              nextCode == 0x17DD ||
              nextCode == 0x17D2;

      if (baseCount >= 4 && !nextIsDependent && code != 0x17D2) {
        tokens.add(buf.toString());
        buf.clear();
        baseCount = 0;
      }
    }
    if (buf.isNotEmpty) {
      tokens.add(buf.toString());
    }
  }

  return tokens;
}

class TranscriptStats {
  const TranscriptStats({required this.words, required this.characters});

  final int words;
  final int characters;
}

TranscriptStats countTranscriptStats(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    return const TranscriptStats(words: 0, characters: 0);
  }
  final words = trimmed
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .length;
  return TranscriptStats(
    words: words,
    characters: trimmed.runes.length,
  );
}

String buildMeetingTranscriptFilename([DateTime? now]) {
  final dt = now ?? DateTime.now();
  String pad(int n) => n.toString().padLeft(2, '0');
  final stamp =
      '${dt.year}${pad(dt.month)}${pad(dt.day)}-${pad(dt.hour)}${pad(dt.minute)}';
  return 'meeting-transcript-$stamp.txt';
}

String buildMeetingSummaryFilename([DateTime? now]) {
  final dt = now ?? DateTime.now();
  String pad(int n) => n.toString().padLeft(2, '0');
  final stamp =
      '${dt.year}${pad(dt.month)}${pad(dt.day)}-${pad(dt.hour)}${pad(dt.minute)}';
  return 'meeting-summary-$stamp.txt';
}
