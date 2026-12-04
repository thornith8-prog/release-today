import test from 'node:test';
import assert from 'node:assert/strict';
import {
  MAX_KHMER_TTS_CHARS,
  MAX_VOICE_SECONDS,
  buildVoiceDownloadFilename,
  buildVoiceSocialShareUrl,
  clampKhmerTtsText,
  computeWaveformBars,
  containsKhmerScript,
  countUnicodeChars,
  estimateVoiceDurationSeconds,
  formatAudioTime,
  getAudioExtensionFromMime,
  isHuggingFaceSpaceUrl,
  mapVoiceGenderToApiValue,
  normalizeHuggingFaceEndpointUrl,
  normalizeKhmerVoiceGender,
  parseGradioSseAudioUrl,
  pickGradioEndpointName,
  resolveGradioCallUrl,
  validateKhmerTtsInput,
} from './khmerTtsUtils';

test('MAX_KHMER_TTS_CHARS aligns with 40-second voice budget', () => {
  assert.equal(MAX_VOICE_SECONDS, 40);
  assert.equal(MAX_KHMER_TTS_CHARS, 360);
});

test('validateKhmerTtsInput rejects empty, non-Khmer, and over-limit inputs', () => {
  const empty = validateKhmerTtsInput('   ');
  assert.equal(empty.valid, false);
  assert.equal(empty.errorKey, 'fun_error_empty');

  const englishOnly = validateKhmerTtsInput('Hello world from Cambodia');
  assert.equal(englishOnly.valid, false);
  assert.equal(englishOnly.errorKey, 'fun_error_khmer_required');

  const overLimit = validateKhmerTtsInput('ក'.repeat(MAX_KHMER_TTS_CHARS + 5));
  assert.equal(overLimit.valid, false);
  assert.equal(overLimit.errorKey, 'fun_error_too_long');
  assert.equal(overLimit.remainingChars, 0);
  assert.equal(overLimit.estimatedSeconds, MAX_VOICE_SECONDS);
});

test('validateKhmerTtsInput accepts valid Khmer text within 40s limit', () => {
  const sample = 'សួស្តីអ្នកទាំងអស់គ្នា! ថ្ងៃនេះអាកាសធាតុល្អណាស់។';
  const res = validateKhmerTtsInput(sample);
  assert.equal(res.valid, true);
  assert.equal(res.errorKey, null);
  assert.equal(res.charCount, countUnicodeChars(sample));
  assert.ok(res.estimatedSeconds >= 1 && res.estimatedSeconds <= MAX_VOICE_SECONDS);
  assert.equal(containsKhmerScript(sample), true);
});

test('clampKhmerTtsText enforces character cap cleanly', () => {
  const longText = 'ខ'.repeat(410);
  const clamped = clampKhmerTtsText(longText);
  assert.equal(countUnicodeChars(clamped), MAX_KHMER_TTS_CHARS);
});

test('estimateVoiceDurationSeconds scales with length and caps at 40s', () => {
  assert.equal(estimateVoiceDurationSeconds(''), 0);
  const shortSec = estimateVoiceDurationSeconds('សួស្តី');
  const mediumSec = estimateVoiceDurationSeconds('សួស្តីអ្នកទាំងអស់គ្នា។ '.repeat(5));
  const maxSec = estimateVoiceDurationSeconds('ក'.repeat(360));
  assert.ok(shortSec >= 1 && shortSec < mediumSec);
  assert.equal(maxSec, MAX_VOICE_SECONDS);
});

test('audio MIME mapping, download filename, and time formatting', () => {
  assert.equal(getAudioExtensionFromMime('audio/flac; charset=binary'), 'flac');
  assert.equal(getAudioExtensionFromMime('audio/wav'), 'wav');
  assert.equal(getAudioExtensionFromMime('audio/mpeg'), 'mp3');

  const filename = buildVoiceDownloadFilename('audio/flac', new Date(2026, 11, 4, 9, 5, 7));
  assert.equal(filename, 'khmer-voice-20261204-090507.flac');

  assert.equal(formatAudioTime(0), '00:00');
  assert.equal(formatAudioTime(9.8), '00:09');
  assert.equal(formatAudioTime(40), '00:40');
});

test('buildVoiceSocialShareUrl builds valid HTTPS share links', () => {
  const url = 'https://www.releasetoday.online/for-fun';
  const tg = buildVoiceSocialShareUrl('telegram', url, 'សួស្តី');
  const fb = buildVoiceSocialShareUrl('facebook', url, 'សួស្តី');
  const x = buildVoiceSocialShareUrl('x', url, 'សួស្តី');
  const li = buildVoiceSocialShareUrl('linkedin', url, 'សួស្តី');

  assert.ok(tg.startsWith('https://t.me/share/url?'));
  assert.ok(fb.startsWith('https://www.facebook.com/sharer/sharer.php?'));
  assert.ok(x.startsWith('https://x.com/intent/tweet?'));
  assert.ok(li.startsWith('https://www.linkedin.com/sharing/share-offsite/?'));
});

test('computeWaveformBars returns normalized bar heights within [0.12, 1.0]', () => {
  const samples = new Float32Array(100);
  for (let i = 0; i < samples.length; i += 1) {
    samples[i] = Math.sin(i * 0.25);
  }
  const bars = computeWaveformBars(samples, 20);
  assert.equal(bars.length, 20);
  for (const b of bars) {
    assert.ok(b >= 0.12 && b <= 1.0);
  }
});

test('Hugging Face Space & Gradio SSE helpers enforce same-origin HTTPS audio URLs', () => {
  assert.equal(isHuggingFaceSpaceUrl('https://myuser-khmer-tts.hf.space'), true);
  assert.equal(isHuggingFaceSpaceUrl('https://router.huggingface.co/hf-inference/models/x'), false);

  assert.equal(
    resolveGradioCallUrl('https://myuser-khmer-tts.hf.space/'),
    'https://myuser-khmer-tts.hf.space/gradio_api/call/predict',
  );
  assert.equal(
    resolveGradioCallUrl('https://myuser-khmer-tts.hf.space/gradio_api/call/tts'),
    'https://myuser-khmer-tts.hf.space/gradio_api/call/tts',
  );

  const validSse = [
    'event: generating',
    'data: null',
    'event: complete',
    'data: [{"url":"https://myuser-khmer-tts.hf.space/gradio_api/file=/tmp/out.wav"}]',
  ].join('\n');
  assert.equal(
    parseGradioSseAudioUrl(validSse, 'https://myuser-khmer-tts.hf.space'),
    'https://myuser-khmer-tts.hf.space/gradio_api/file=/tmp/out.wav',
  );

  // Reject cross-origin URLs to prevent SSRF
  const ssrfSse = [
    'event: complete',
    'data: [{"url":"https://evil.example.com/audio.wav"}]',
  ].join('\n');
  assert.equal(
    parseGradioSseAudioUrl(ssrfSse, 'https://myuser-khmer-tts.hf.space'),
    null,
  );

  // Normalize Hub Space web URL to runtime *.hf.space host
  assert.equal(
    normalizeHuggingFaceEndpointUrl('https://huggingface.co/spaces/My_User/khmer_tts'),
    'https://my-user-khmer-tts.hf.space',
  );

  // Pick Gradio named endpoint cleanly
  assert.equal(
    pickGradioEndpointName({ named_endpoints: { '/synthesize': {}, '/health': {} } }),
    'synthesize',
  );
  assert.equal(pickGradioEndpointName({}), 'predict');

  // Direct REST /api/tts Space URLs must NOT be routed through Gradio SSE
  assert.equal(
    isHuggingFaceSpaceUrl('https://thornith-khmer-to-speech.hf.space/api/tts'),
    false,
  );
});

test('voice gender normalization and upstream API mapping', () => {
  assert.equal(normalizeKhmerVoiceGender('woman'), 'woman');
  assert.equal(normalizeKhmerVoiceGender('Girl'), 'woman');
  assert.equal(normalizeKhmerVoiceGender('man'), 'man');
  assert.equal(normalizeKhmerVoiceGender('Boy'), 'man');
  assert.equal(normalizeKhmerVoiceGender('male'), 'man');
  assert.equal(normalizeKhmerVoiceGender('unknown'), 'woman');
  assert.equal(normalizeKhmerVoiceGender(undefined), 'woman');

  assert.equal(mapVoiceGenderToApiValue('woman'), 'Girl');
  assert.equal(mapVoiceGenderToApiValue('man'), 'Boy');
});
