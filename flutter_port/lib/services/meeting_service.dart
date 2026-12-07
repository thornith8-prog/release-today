import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../core/env.dart';
import '../models/models.dart';
import '../utils/meeting_utils.dart';
import '../utils/network_utils.dart';
import 'api_client.dart';

class MeetingTranscriptionResult {
  const MeetingTranscriptionResult({
    required this.text,
    this.rawPayload,
  });

  final String text;
  final Object? rawPayload;
}

class MeetingTranscriptionException implements Exception {
  const MeetingTranscriptionException({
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

class MeetingService {
  MeetingService._();

  /// Uploads recorded or selected meeting audio via multipart/form-data
  /// to the Release Today server proxy (`/api/meeting`), which forwards to
  /// Hugging Face Space `thornith/khmer-to-speech/api/meeting` with server-side auth.
  static Future<MeetingTranscriptionResult> transcribeAudio({
    required Uint8List bytes,
    required String filename,
    String? mimeType,
  }) async {
    final uri = Uri.parse(Env.meetingApiUrl);
    final resolvedMime = (mimeType != null && mimeType.trim().isNotEmpty)
        ? mimeType.split(';').first.trim().toLowerCase()
        : mimeTypeFromAudioFilename(filename);

    MediaType? mediaType;
    try {
      mediaType = MediaType.parse(resolvedMime);
    } catch (_) {
      mediaType = MediaType('audio', 'wav');
    }

    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json, text/plain'
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: mediaType,
        ),
      );

    http.StreamedResponse streamed;
    try {
      streamed = await request.send().timeout(Env.meetingTimeout);
    } on TimeoutException {
      throw const MeetingTranscriptionException(
        code: 'UPSTREAM_TIMEOUT',
        message: 'Transcription timed out. Please try a shorter recording or retry.',
        canRetry: true,
      );
    } catch (err) {
      if (isLikelyNetworkError(err)) {
        ApiClient.onNetworkStatus?.call(false);
      }
      throw MeetingTranscriptionException(
        code: 'NETWORK_ERROR',
        message: isLikelyNetworkError(err)
            ? 'Network error. Please check your internet connection.'
            : err.toString(),
        canRetry: true,
      );
    }

    ApiClient.onNetworkStatus?.call(true);
    final response = await http.Response.fromStream(streamed);
    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    final rawBody = utf8.decode(response.bodyBytes, allowMalformed: true);

    Object? decoded;
    if (contentType.contains('application/json') ||
        rawBody.trimLeft().startsWith('{') ||
        rawBody.trimLeft().startsWith('[')) {
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        decoded = rawBody;
      }
    } else {
      decoded = rawBody;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final map = asMap(decoded);
      final code = toStr(map?['code']);
      final detail = toStr(
        map?['detail'] ?? map?['error'] ?? map?['message'],
      );

      final isWaking = code == 'SERVICE_WAKING_UP' ||
          response.statusCode == 502 ||
          response.statusCode == 503 ||
          response.statusCode == 504;
      final isAuth = code == 'HF_TOKEN_REQUIRED' ||
          code == 'UPSTREAM_AUTH_ERROR' ||
          response.statusCode == 401 ||
          response.statusCode == 403;

      throw MeetingTranscriptionException(
        code: isWaking
            ? 'SERVICE_WAKING_UP'
            : isAuth
                ? 'UPSTREAM_AUTH_ERROR'
                : code,
        statusCode: response.statusCode,
        message: (detail != null && detail.trim().isNotEmpty)
            ? detail.trim()
            : 'Meeting transcription failed (${response.statusCode}).',
        canRetry: isWaking || response.statusCode >= 500 || response.statusCode == 429,
      );
    }

    final extracted = extractTranscriptText(decoded);
    if (extracted.isEmpty) {
      throw const MeetingTranscriptionException(
        code: 'NO_SPEECH',
        message: 'No speech text was detected in this recording.',
        canRetry: true,
      );
    }

    return MeetingTranscriptionResult(
      text: extracted,
      rawPayload: decoded,
    );
  }

  /// Summarizes extracted meeting transcript text via the Release Today server
  /// proxy (`/api/meeting-summary`), which forwards to
  /// `https://huggingface.co/spaces/thornith/khmer-to-speech/api/summary`.
  static Future<MeetingTranscriptionResult> summarizeTranscript({
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const MeetingTranscriptionException(
        code: 'EMPTY_SUMMARY_INPUT',
        message: 'Transcript text is empty.',
        canRetry: false,
      );
    }

    final uri = Uri.parse(Env.meetingSummaryApiUrl);
    http.Response response;
    try {
      response = await http
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json, text/plain',
            },
            body: jsonEncode({'text': trimmed}),
          )
          .timeout(Env.meetingSummaryTimeout);
    } on TimeoutException {
      throw const MeetingTranscriptionException(
        code: 'UPSTREAM_TIMEOUT',
        message: 'Summary request timed out. Please try again.',
        canRetry: true,
      );
    } catch (err) {
      if (isLikelyNetworkError(err)) {
        ApiClient.onNetworkStatus?.call(false);
      }
      throw MeetingTranscriptionException(
        code: 'NETWORK_ERROR',
        message: isLikelyNetworkError(err)
            ? 'Network error. Please check your internet connection.'
            : err.toString(),
        canRetry: true,
      );
    }

    ApiClient.onNetworkStatus?.call(true);
    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    final rawBody = utf8.decode(response.bodyBytes, allowMalformed: true);

    Object? decoded;
    if (contentType.contains('application/json') ||
        rawBody.trimLeft().startsWith('{') ||
        rawBody.trimLeft().startsWith('[')) {
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        decoded = rawBody;
      }
    } else {
      decoded = rawBody;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final map = asMap(decoded);
      final code = toStr(map?['code']);
      final detail = toStr(
        map?['detail'] ?? map?['error'] ?? map?['message'],
      );

      final isWaking = code == 'SERVICE_WAKING_UP' ||
          response.statusCode == 502 ||
          response.statusCode == 503 ||
          response.statusCode == 504;
      final isAuth = code == 'HF_TOKEN_REQUIRED' ||
          code == 'MEETING_AUTH_REQUIRED' ||
          code == 'UPSTREAM_AUTH_ERROR' ||
          response.statusCode == 401 ||
          response.statusCode == 403;

      throw MeetingTranscriptionException(
        code: isWaking
            ? 'SERVICE_WAKING_UP'
            : isAuth
                ? 'MEETING_AUTH_REQUIRED'
                : code,
        statusCode: response.statusCode,
        message: (detail != null && detail.trim().isNotEmpty)
            ? detail.trim()
            : 'Meeting summary failed (${response.statusCode}).',
        canRetry:
            isWaking || response.statusCode >= 500 || response.statusCode == 429,
      );
    }

    final extracted = extractSummaryText(decoded);
    if (extracted.isEmpty) {
      throw const MeetingTranscriptionException(
        code: 'EMPTY_SUMMARY',
        message: 'No summary was returned for this transcript.',
        canRetry: true,
      );
    }

    return MeetingTranscriptionResult(
      text: extracted,
      rawPayload: decoded,
    );
  }
}
