import 'dart:math' as math;
import 'dart:typed_data';

const int kMaxVoiceSeconds = 40;
const int kKhmerCharsPerSecond = 9;
const int kMaxKhmerTtsChars = kMaxVoiceSeconds * kKhmerCharsPerSecond; // 360
const int kWaveformBarCount = 52;

enum KhmerVoiceGender { woman, man }

enum VoiceSharePlatform { telegram, facebook, x, linkedin }

/// Normalizes any voice selection string to the strict allowlist (woman | man).
KhmerVoiceGender normalizeKhmerVoiceGender(Object? raw) {
  if (raw is! String) return KhmerVoiceGender.woman;
  final normalized = raw.trim().toLowerCase();
  if (normalized == 'man' || normalized == 'boy' || normalized == 'male') {
    return KhmerVoiceGender.man;
  }
  return KhmerVoiceGender.woman;
}

/// Maps UI voice selection to the upstream Khmer TTS API voice identifier.
String mapVoiceGenderToApiValue(KhmerVoiceGender gender) {
  return gender == KhmerVoiceGender.man ? 'Boy' : 'Girl';
}

/// Maps UI voice selection to the proxy API payload voice value.
String mapVoiceGenderToProxyValue(KhmerVoiceGender gender) {
  return gender == KhmerVoiceGender.man ? 'man' : 'woman';
}

final RegExp _khmerScriptRegex = RegExp(r'[\u1780-\u17FF\u19E0-\u19FF]');
final RegExp _controlCharsRegex =
    RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]');
final RegExp _pausePunctuationRegex = RegExp(r'[។៕.,!?;:\n]');

class KhmerTtsValidationResult {
  const KhmerTtsValidationResult({
    required this.valid,
    required this.errorKey,
    required this.charCount,
    required this.estimatedSeconds,
    required this.remainingChars,
  });

  final bool valid;
  final String? errorKey;
  final int charCount;
  final int estimatedSeconds;
  final int remainingChars;
}

class KhmerVoicePreset {
  const KhmerVoicePreset({
    required this.id,
    required this.labelKey,
    required this.text,
  });

  final String id;
  final String labelKey;
  final String text;
}

const List<KhmerVoicePreset> kKhmerVoicePresets = [
  KhmerVoicePreset(
    id: 'greeting',
    labelKey: 'fun_preset_greeting',
    text:
        'សួស្តីអ្នកទាំងអស់គ្នា! សូមស្វាគមន៍មកកាន់ Release Today ថ្ងៃនេះសូមជូនពរអ្នកជួបតែសំណាងល្អ និងសុខភាពល្អ។',
  ),
  KhmerVoicePreset(
    id: 'headline',
    labelKey: 'fun_preset_news',
    text:
        'ព័ត៌មានទាន់ហេតុការណ៍ថ្ងៃនេះ! បច្ចេកវិទ្យាបញ្ញាសិប្បនិម្មិតកំពុងជួយឱ្យការអាន និងស្ដាប់ភាសាខ្មែរកាន់តែងាយស្រួល និងរហ័សជាងមុន។',
  ),
  KhmerVoicePreset(
    id: 'proverb',
    labelKey: 'fun_preset_proverb',
    text:
        'តក់ៗពេញបំពង់ ឆុងៗកំពប់អស់។ ការព្យាយាមបន្តិចម្ដងៗជារៀងរាល់ថ្ងៃ នឹងនាំយើងទៅដល់ភាពជោគជ័យពិតប្រាកដ។',
  ),
  KhmerVoicePreset(
    id: 'fun_note',
    labelKey: 'fun_preset_fun',
    text:
        'តោះសាកល្បងស្តាប់សំឡេងខ្មែរលេងៗ! អ្នកអាចវាយអក្សរខ្មែរ រួចបង្កើតជាសំឡេង ទាញយក ឬចែករំលែកទៅមិត្តភក្តិបានភ្លាមៗ។',
  ),
];

/// Strips non-printable control characters while preserving Khmer text, spaces, and newlines.
String sanitizeKhmerTtsText(String raw) {
  return raw.replaceAll(_controlCharsRegex, '').replaceAll('\r\n', '\n');
}

/// Counts Unicode code points (safe for Khmer combining marks and emoji).
int countUnicodeChars(String text) {
  return sanitizeKhmerTtsText(text).runes.length;
}

/// Clamps user input cleanly to [maxChars] Unicode code points.
String clampKhmerTtsText(String text, {int maxChars = kMaxKhmerTtsChars}) {
  final clean = sanitizeKhmerTtsText(text);
  final runes = clean.runes.toList(growable: false);
  if (runes.length <= maxChars) return clean;
  return String.fromCharCodes(runes.take(maxChars));
}

/// Checks whether the input contains at least one Khmer Unicode character.
bool containsKhmerScript(String text) {
  return _khmerScriptRegex.hasMatch(text);
}

/// Estimates spoken audio duration in seconds (capped visually at [kMaxVoiceSeconds])
/// using Khmer speaking cadence (~9 chars/sec) plus brief punctuation pauses.
int estimateVoiceDurationSeconds(String text) {
  final trimmed = sanitizeKhmerTtsText(text).trim();
  if (trimmed.isEmpty) return 0;

  final compactLength =
      trimmed.replaceAll(RegExp(r'\s+'), ' ').runes.length;
  final pauseCount = _pausePunctuationRegex.allMatches(trimmed).length;
  final pauseSeconds = pauseCount * 0.25;
  final rawSeconds = (compactLength / kKhmerCharsPerSecond) + pauseSeconds;

  return rawSeconds.round().clamp(1, kMaxVoiceSeconds);
}

/// Validates Khmer text input against the 40-second (360-character) limit and script rules.
KhmerTtsValidationResult validateKhmerTtsInput(String rawText) {
  final sanitized = sanitizeKhmerTtsText(rawText);
  final trimmed = sanitized.trim();
  final charCount = sanitized.runes.length;
  final remainingChars = math.max(0, kMaxKhmerTtsChars - charCount);
  final estimatedSeconds = estimateVoiceDurationSeconds(trimmed);

  if (trimmed.isEmpty) {
    return const KhmerTtsValidationResult(
      valid: false,
      errorKey: 'fun_error_empty',
      charCount: 0,
      estimatedSeconds: 0,
      remainingChars: kMaxKhmerTtsChars,
    );
  }

  if (charCount > kMaxKhmerTtsChars) {
    return KhmerTtsValidationResult(
      valid: false,
      errorKey: 'fun_error_too_long',
      charCount: charCount,
      estimatedSeconds: kMaxVoiceSeconds,
      remainingChars: 0,
    );
  }

  if (!containsKhmerScript(trimmed)) {
    return KhmerTtsValidationResult(
      valid: false,
      errorKey: 'fun_error_khmer_required',
      charCount: charCount,
      estimatedSeconds: estimatedSeconds,
      remainingChars: remainingChars,
    );
  }

  return KhmerTtsValidationResult(
    valid: true,
    errorKey: null,
    charCount: charCount,
    estimatedSeconds: estimatedSeconds,
    remainingChars: remainingChars,
  );
}

/// Maps an audio MIME type returned by the TTS API to a safe file extension.
String getAudioExtensionFromMime(String mimeType) {
  final normalized = mimeType.split(';').first.trim().toLowerCase();
  if (normalized == 'audio/wav' ||
      normalized == 'audio/x-wav' ||
      normalized == 'audio/wave') {
    return 'wav';
  }
  if (normalized == 'audio/mpeg' || normalized == 'audio/mp3') {
    return 'mp3';
  }
  if (normalized == 'audio/ogg') {
    return 'ogg';
  }
  if (normalized == 'audio/webm') {
    return 'webm';
  }
  if (normalized == 'audio/flac' || normalized == 'audio/x-flac') {
    return 'flac';
  }
  return 'wav';
}

/// Builds a clean, portable filename for downloading generated audio.
String buildVoiceDownloadFilename(String mimeType, [DateTime? now]) {
  final ext = getAudioExtensionFromMime(mimeType);
  final dt = now ?? DateTime.now();
  String pad(int n) => n.toString().padLeft(2, '0');
  final stamp =
      '${dt.year}${pad(dt.month)}${pad(dt.day)}-${pad(dt.hour)}${pad(dt.minute)}${pad(dt.second)}';
  return 'khmer-voice-$stamp.$ext';
}

/// Formats seconds as MM:SS with stable tabular digits.
String formatAudioTime(double seconds) {
  if (!seconds.isFinite || seconds <= 0) return '00:00';
  final clamped = math.min(seconds.floor(), 3599);
  final mins = clamped ~/ 60;
  final secs = clamped % 60;
  return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

/// Formats a byte count cleanly as B, KB, or MB.
String formatAudioFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  return '${(kb / 1024).toStringAsFixed(2)} MB';
}

/// Builds safe social share URLs pointing back to the Khmer Voice Studio page with an excerpt.
String buildVoiceSocialShareUrl(
  VoiceSharePlatform platform,
  String pageUrl,
  String khmerText,
) {
  final cleanTrimmed = sanitizeKhmerTtsText(khmerText).trim();
  final runes = cleanTrimmed.runes.toList(growable: false);
  final snippet = String.fromCharCodes(runes.take(90));
  final shareText = snippet.isNotEmpty
      ? 'Listen to my Khmer AI voice clip on Release Today: "$snippet${runes.length > 90 ? '…' : ''}"'
      : 'Try the Khmer Voice Generator on Release Today!';

  final encodedUrl = Uri.encodeComponent(pageUrl);
  final encodedText = Uri.encodeComponent(shareText);

  switch (platform) {
    case VoiceSharePlatform.telegram:
      return 'https://t.me/share/url?url=$encodedUrl&text=$encodedText';
    case VoiceSharePlatform.facebook:
      return 'https://www.facebook.com/sharer/sharer.php?u=$encodedUrl&quote=$encodedText';
    case VoiceSharePlatform.linkedin:
      return 'https://www.linkedin.com/sharing/share-offsite/?url=$encodedUrl';
    case VoiceSharePlatform.x:
      return 'https://x.com/intent/tweet?url=$encodedUrl&text=$encodedText';
  }
}

/// Generates a balanced aesthetic idle waveform curve for empty/loading states.
List<double> buildIdleWaveformBars([int barCount = kWaveformBarCount]) {
  if (barCount <= 0) return const [];
  return List<double>.generate(barCount, (idx) {
    final denom = math.max(1, barCount - 1);
    final phase = (idx / denom) * math.pi;
    final wave = math.sin(phase) * (0.45 + 0.32 * math.sin(idx * 0.72));
    final value = (0.16 + wave.abs()).clamp(0.14, 0.86);
    return double.parse(value.toStringAsFixed(2));
  }, growable: false);
}

/// Downsamples raw PCM samples into a fixed number of normalized bar heights (0.12 .. 1.0)
/// for the interactive audio waveform player.
List<double> computeWaveformBars(
  List<double> samples, {
  int barCount = kWaveformBarCount,
}) {
  if (barCount <= 0) return const [];
  if (samples.isEmpty) {
    return List<double>.filled(barCount, 0.18, growable: false);
  }

  final blockSize = math.max(1, samples.length ~/ barCount);
  final rawPeaks = List<double>.filled(barCount, 0.0);
  var maxPeak = 0.0;

  for (var i = 0; i < barCount; i++) {
    final start = i * blockSize;
    if (start >= samples.length) break;
    final end = math.min(samples.length, start + blockSize);
    var peak = 0.0;
    for (var j = start; j < end; j++) {
      final abs = samples[j].abs();
      if (abs > peak) peak = abs;
    }
    rawPeaks[i] = peak;
    if (peak > maxPeak) maxPeak = peak;
  }

  final normalizer = maxPeak > 0.001 ? maxPeak : 1.0;
  return List<double>.generate(barCount, (i) {
    final scaled = rawPeaks[i] / normalizer;
    return double.parse((0.12 + scaled * 0.88).toStringAsFixed(3));
  }, growable: false);
}

class WavAnalysisResult {
  const WavAnalysisResult({
    required this.waveform,
    this.durationSeconds,
  });

  final List<double> waveform;
  final double? durationSeconds;
}

/// Pure Dart RIFF/WAVE PCM header & sample parser.
/// Extracts normalized waveform bars and exact duration without native audio decoding plugins.
WavAnalysisResult analyzeWavBytes(
  Uint8List bytes, {
  int barCount = kWaveformBarCount,
}) {
  if (bytes.length < 44) {
    return WavAnalysisResult(waveform: buildIdleWaveformBars(barCount));
  }

  String readAscii(int offset, int len) {
    if (offset + len > bytes.length) return '';
    return String.fromCharCodes(bytes.sublist(offset, offset + len));
  }

  if (readAscii(0, 4) != 'RIFF' || readAscii(8, 4) != 'WAVE') {
    return WavAnalysisResult(waveform: buildIdleWaveformBars(barCount));
  }

  final data = ByteData.sublistView(bytes);
  var audioFormat = 0;
  var numChannels = 1;
  var byteRate = 0;
  var bitsPerSample = 16;
  int? dataOffset;
  var dataLength = 0;

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final chunkId = readAscii(offset, 4);
    final chunkSize = data.getUint32(offset + 4, Endian.little);
    final payloadStart = offset + 8;

    if (chunkId == 'fmt ' && payloadStart + 16 <= bytes.length) {
      audioFormat = data.getUint16(payloadStart, Endian.little);
      numChannels =
          math.max(1, data.getUint16(payloadStart + 2, Endian.little));
      byteRate = data.getUint32(payloadStart + 8, Endian.little);
      bitsPerSample = data.getUint16(payloadStart + 14, Endian.little);
    } else if (chunkId == 'data') {
      dataOffset = payloadStart;
      dataLength = math.min(chunkSize, math.max(0, bytes.length - payloadStart));
      break;
    }

    final paddedSize = chunkSize + (chunkSize.isOdd ? 1 : 0);
    if (paddedSize <= 0) break;
    offset = payloadStart + paddedSize;
  }

  if (dataOffset == null || dataLength <= 0) {
    return WavAnalysisResult(waveform: buildIdleWaveformBars(barCount));
  }

  double? durationSeconds;
  if (byteRate > 0) {
    durationSeconds = (dataLength / byteRate).clamp(0.0, kMaxVoiceSeconds.toDouble());
  }

  final bytesPerSample = bitsPerSample ~/ 8;
  final frameSize = bytesPerSample * numChannels;
  if (bytesPerSample <= 0 || frameSize <= 0) {
    return WavAnalysisResult(
      waveform: buildIdleWaveformBars(barCount),
      durationSeconds: durationSeconds,
    );
  }

  final totalFrames = dataLength ~/ frameSize;
  if (totalFrames <= 0) {
    return WavAnalysisResult(
      waveform: buildIdleWaveformBars(barCount),
      durationSeconds: durationSeconds,
    );
  }

  // Cap sampled frames to ~6000 points for instant UI-thread waveform computation
  final targetSamples = math.min(totalFrames, barCount * 120);
  final stride = math.max(1, totalFrames ~/ targetSamples);
  final samples = <double>[];

  for (var frame = 0; frame < totalFrames; frame += stride) {
    final pos = dataOffset + (frame * frameSize);
    if (pos + bytesPerSample > bytes.length) break;

    if (audioFormat == 1 && bitsPerSample == 16) {
      samples.add(data.getInt16(pos, Endian.little) / 32768.0);
    } else if (audioFormat == 1 && bitsPerSample == 8) {
      samples.add((bytes[pos] - 128) / 128.0);
    } else if (audioFormat == 3 && bitsPerSample == 32) {
      final f = data.getFloat32(pos, Endian.little);
      samples.add(f.isFinite ? f.clamp(-1.0, 1.0) : 0.0);
    } else {
      return WavAnalysisResult(
        waveform: buildIdleWaveformBars(barCount),
        durationSeconds: durationSeconds,
      );
    }
  }

  return WavAnalysisResult(
    waveform: computeWaveformBars(samples, barCount: barCount),
    durationSeconds: durationSeconds,
  );
}
