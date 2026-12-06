import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/env.dart';
import '../models/models.dart';
import '../utils/khmer_tts_utils.dart';
import '../utils/network_utils.dart';
import 'api_client.dart';

class KhmerTtsAudioResult {
  const KhmerTtsAudioResult({
    required this.bytes,
    required this.mimeType,
    required this.waveform,
    required this.sourceText,
    required this.voice,
    this.durationHintSeconds,
  });

  final Uint8List bytes;
  final String mimeType;
  final List<double> waveform;
  final String sourceText;
  final KhmerVoiceGender voice;
  final double? durationHintSeconds;
}

class KhmerTtsException implements Exception {
  const KhmerTtsException({
    required this.message,
    this.code,
    this.statusCode,
    this.canRetry = false,
  });

  final String message;
  final String? code;
  final int? statusCode;
  final bool canRetry;

  @override
  String toString() => message;
}

class KhmerTtsService {
  KhmerTtsService._();

  static const int _maxAudioResponseBytes = 10 * 1024 * 1024; // 10 MB
  static final http.Client _http = http.Client();

  /// Generates ephemeral Khmer spoken audio via the Release Today server proxy
  /// (so private Space credentials remain exclusively server-side).
  static Future<KhmerTtsAudioResult> generateVoice({
    required String text,
    required KhmerVoiceGender voice,
  }) async {
    final trimmed = sanitizeKhmerTtsText(text).trim();
    final uri = Uri.parse(Env.khmerTtsUrl);

    http.Response response;
    try {
      response = await _http
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'audio/*, application/json',
            },
            body: jsonEncode({
              'text': trimmed,
              'voice': mapVoiceGenderToProxyValue(voice),
            }),
          )
          .timeout(Env.khmerTtsTimeout);
    } on TimeoutException {
      throw const KhmerTtsException(
        code: 'UPSTREAM_TIMEOUT',
        message: 'Voice generation timed out. Please try a shorter phrase or retry.',
        canRetry: true,
      );
    } catch (err) {
      if (isLikelyNetworkError(err)) {
        ApiClient.onNetworkStatus?.call(false);
      }
      throw KhmerTtsException(
        code: 'NETWORK_ERROR',
        message: isLikelyNetworkError(err)
            ? 'Network error. Please check your internet connection.'
            : err.toString(),
        canRetry: true,
      );
    }

    ApiClient.onNetworkStatus?.call(true);
    final contentType =
        (response.headers['content-type'] ?? '').toLowerCase();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? code;
      String? detail;
      if (contentType.contains('application/json') ||
          response.body.trimLeft().startsWith('{')) {
        try {
          final parsed = asMap(jsonDecode(response.body));
          code = toStr(parsed?['code']);
          detail = toStr(parsed?['detail'] ?? parsed?['error'] ?? parsed?['message']);
        } catch (_) {
          // Ignore malformed error JSON
        }
      }

      final canRetry = code == 'SERVICE_WAKING_UP' ||
          response.statusCode >= 500 ||
          response.statusCode == 429;

      throw KhmerTtsException(
        code: code,
        statusCode: response.statusCode,
        message: (detail != null && detail.trim().isNotEmpty)
            ? detail.trim()
            : 'Voice service returned status ${response.statusCode}.',
        canRetry: canRetry,
      );
    }

    final bytes = response.bodyBytes;
    if (bytes.isEmpty || bytes.length > _maxAudioResponseBytes) {
      throw const KhmerTtsException(
        code: 'INVALID_AUDIO_SIZE',
        message: 'Generated audio response was empty or exceeded safe size limits.',
        canRetry: true,
      );
    }

    final mimeType = contentType.startsWith('audio/')
        ? contentType.split(';').first.trim()
        : 'audio/wav';

    final analysis = analyzeWavBytes(bytes, barCount: kWaveformBarCount);

    return KhmerTtsAudioResult(
      bytes: bytes,
      mimeType: mimeType,
      waveform: analysis.waveform,
      sourceText: trimmed,
      voice: voice,
      durationHintSeconds: analysis.durationSeconds,
    );
  }
}
