import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/utils/khmer_tts_utils.dart';

Uint8List _buildTestPcm16Wav({
  required List<int> samples,
  int sampleRate = 16000,
}) {
  final dataSize = samples.length * 2;
  final totalSize = 44 + dataSize;
  final bytes = Uint8List(totalSize);
  final view = ByteData.sublistView(bytes);

  void writeAscii(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      bytes[offset + i] = text.codeUnitAt(i);
    }
  }

  writeAscii(0, 'RIFF');
  view.setUint32(4, totalSize - 8, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  view.setUint32(16, 16, Endian.little); // PCM fmt chunk size
  view.setUint16(20, 1, Endian.little); // PCM format
  view.setUint16(22, 1, Endian.little); // Mono
  view.setUint32(24, sampleRate, Endian.little);
  view.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
  view.setUint16(32, 2, Endian.little); // BlockAlign
  view.setUint16(34, 16, Endian.little); // BitsPerSample
  writeAscii(36, 'data');
  view.setUint32(40, dataSize, Endian.little);

  for (var i = 0; i < samples.length; i++) {
    view.setInt16(44 + i * 2, samples[i], Endian.little);
  }
  return bytes;
}

void main() {
  group('khmer_tts_utils', () {
    test('normalizes voice gender and maps to API values', () {
      expect(normalizeKhmerVoiceGender('man'), KhmerVoiceGender.man);
      expect(normalizeKhmerVoiceGender('Boy'), KhmerVoiceGender.man);
      expect(normalizeKhmerVoiceGender('male'), KhmerVoiceGender.man);
      expect(normalizeKhmerVoiceGender('woman'), KhmerVoiceGender.woman);
      expect(normalizeKhmerVoiceGender('Girl'), KhmerVoiceGender.woman);
      expect(normalizeKhmerVoiceGender(null), KhmerVoiceGender.woman);

      expect(mapVoiceGenderToApiValue(KhmerVoiceGender.woman), 'Girl');
      expect(mapVoiceGenderToApiValue(KhmerVoiceGender.man), 'Boy');
      expect(mapVoiceGenderToProxyValue(KhmerVoiceGender.woman), 'woman');
      expect(mapVoiceGenderToProxyValue(KhmerVoiceGender.man), 'man');
    });

    test('validates Khmer text and enforces 40s (360 char) limit', () {
      expect(validateKhmerTtsInput('   ').errorKey, 'fun_error_empty');
      expect(
        validateKhmerTtsInput('Hello world only English').errorKey,
        'fun_error_khmer_required',
      );

      final valid = validateKhmerTtsInput('សួស្តីអ្នកទាំងអស់គ្នា!');
      expect(valid.valid, isTrue);
      expect(valid.errorKey, isNull);
      expect(valid.estimatedSeconds, greaterThanOrEqualTo(1));

      final tooLong = 'ក' * (kMaxKhmerTtsChars + 5);
      final tooLongRes = validateKhmerTtsInput(tooLong);
      expect(tooLongRes.valid, isFalse);
      expect(tooLongRes.errorKey, 'fun_error_too_long');

      final clamped = clampKhmerTtsText(tooLong);
      expect(countUnicodeChars(clamped), kMaxKhmerTtsChars);
    });

    test('formats filenames, audio times, file sizes, and social URLs', () {
      final dt = DateTime(2026, 4, 15, 9, 5, 3);
      expect(
        buildVoiceDownloadFilename('audio/wav', dt),
        'khmer-voice-20260415-090503.wav',
      );
      expect(getAudioExtensionFromMime('audio/mpeg; charset=utf-8'), 'mp3');
      expect(formatAudioTime(0), '00:00');
      expect(formatAudioTime(40.9), '00:40');
      expect(formatAudioFileSize(512), '512 B');
      expect(formatAudioFileSize(2048), '2.0 KB');

      final tg = buildVoiceSocialShareUrl(
        VoiceSharePlatform.telegram,
        'https://www.releasetoday.online/for-fun',
        'សួស្តីកម្ពុជា',
      );
      expect(tg, startsWith('https://t.me/share/url?url='));
    });

    test('decodes 16-bit PCM WAV bytes into waveform bars and duration', () {
      final samples = List<int>.generate(
        16000,
        (i) => i < 8000 ? 4000 : 28000,
      );
      final wav = _buildTestPcm16Wav(samples: samples, sampleRate: 16000);
      final analysis = analyzeWavBytes(wav, barCount: 20);

      expect(analysis.waveform.length, 20);
      expect(analysis.durationSeconds, closeTo(1.0, 0.01));
      // Second half is louder than first half
      expect(analysis.waveform.last, greaterThan(analysis.waveform.first));
    });
  });
}
