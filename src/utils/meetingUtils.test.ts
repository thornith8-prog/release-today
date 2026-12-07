import test from 'node:test';
import assert from 'node:assert/strict';
import {
  MEETING_MAX_UPLOAD_BYTES,
  analyzeVoiceTune,
  buildMeetingSummaryFilename,
  buildMeetingTranscriptFilename,
  countTranscriptStats,
  encodeMonoPcmToWav,
  extractSummaryText,
  extractTranscriptText,
  formatAudioSize,
  formatMeetingDuration,
  shouldAutoOpenMicPermissionDialog,
  tokenizeForStream,
  validateMeetingAudioFile,
} from './meetingUtils.ts';

test('formatMeetingDuration formats mm:ss and hh:mm:ss cleanly', () => {
  assert.equal(formatMeetingDuration(0), '00:00');
  assert.equal(formatMeetingDuration(-5), '00:00');
  assert.equal(formatMeetingDuration(65), '01:05');
  assert.equal(formatMeetingDuration(3661), '01:01:01');
});

test('formatAudioSize formats KB and MB cleanly', () => {
  assert.equal(formatAudioSize(0), '0 KB');
  assert.equal(formatAudioSize(512), '1 KB');
  assert.equal(formatAudioSize(1024 * 250), '250 KB');
  assert.equal(formatAudioSize(1024 * 1024 * 2.5), '2.5 MB');
});

test('validateMeetingAudioFile accepts valid audio types and rejects empty/oversized/non-audio files', () => {
  assert.deepEqual(
    validateMeetingAudioFile({ size: 2048, type: 'audio/wav', name: 'clip.wav' }),
    { ok: true },
  );
  assert.deepEqual(
    validateMeetingAudioFile({ size: 4096, type: 'audio/webm;codecs=opus', name: 'rec.webm' }),
    { ok: true },
  );
  assert.deepEqual(
    validateMeetingAudioFile({ size: 4096, type: '', name: 'voice.m4a' }),
    { ok: true },
  );
  assert.deepEqual(
    validateMeetingAudioFile({ size: 0, type: 'audio/wav', name: 'empty.wav' }),
    { ok: false, code: 'EMPTY_FILE' },
  );
  assert.deepEqual(
    validateMeetingAudioFile({
      size: MEETING_MAX_UPLOAD_BYTES + 1,
      type: 'audio/mp3',
      name: 'huge.mp3',
    }),
    { ok: false, code: 'FILE_TOO_LARGE' },
  );
  assert.deepEqual(
    validateMeetingAudioFile({ size: 1024, type: 'application/pdf', name: 'notes.pdf' }),
    { ok: false, code: 'UNSUPPORTED_TYPE' },
  );
});

test('extractTranscriptText handles plain strings, flat objects, nested data, and arrays', () => {
  assert.equal(extractTranscriptText('  Hello meeting  '), 'Hello meeting');
  assert.equal(extractTranscriptText({ text: 'សួស្តីក្រុមការងារ' }), 'សួស្តីក្រុមការងារ');
  assert.equal(extractTranscriptText({ transcript: 'Action item 1' }), 'Action item 1');
  assert.equal(
    extractTranscriptText({ data: { result: 'Nested extraction' } }),
    'Nested extraction',
  );
  assert.equal(
    extractTranscriptText([{ text: 'Part one.' }, { text: 'Part two.' }]),
    'Part one. Part two.',
  );
  assert.equal(extractTranscriptText({}), '');
});

test('tokenizeForStream preserves full English and Khmer text losslessly', () => {
  const english = 'Today we agreed to launch the Khmer meeting recorder on Friday.';
  const enTokens = tokenizeForStream(english);
  assert.ok(enTokens.length >= 8);
  assert.equal(enTokens.join(''), english);

  const khmer = 'សួស្តីអ្នកទាំងអស់គ្នាថ្ងៃនេះយើងពិភាក្សាអំពីគម្រោងថ្មីរបស់ក្រុមហ៊ុនយើង។';
  const kmTokens = tokenizeForStream(khmer);
  assert.ok(kmTokens.length > 3, 'long continuous Khmer text should split into streamable chunks');
  assert.equal(kmTokens.join(''), khmer);
});

test('countTranscriptStats counts words and Unicode characters accurately', () => {
  assert.deepEqual(countTranscriptStats(''), { words: 0, characters: 0 });
  assert.deepEqual(countTranscriptStats('Hello world'), { words: 2, characters: 11 });
});

test('buildMeetingTranscriptFilename creates deterministic timestamped .txt filename', () => {
  const fixedDate = new Date(2026, 4, 9, 14, 7);
  assert.equal(
    buildMeetingTranscriptFilename(fixedDate),
    'meeting-transcript-20260509-1407.txt',
  );
});

test('encodeMonoPcmToWav produces valid RIFF/WAVE 16-bit mono 16kHz PCM header and payload', () => {
  const sampleRate = 48000;
  const durationSec = 0.1;
  const samples = new Float32Array(Math.floor(sampleRate * durationSec));
  for (let i = 0; i < samples.length; i += 1) {
    samples[i] = Math.sin((2 * Math.PI * 440 * i) / sampleRate) * 0.5;
  }

  const wavBuffer = encodeMonoPcmToWav(samples, sampleRate, 16000);
  const view = new DataView(wavBuffer);
  const ascii = (offset: number, len: number) =>
    String.fromCharCode(...new Uint8Array(wavBuffer, offset, len));

  assert.equal(ascii(0, 4), 'RIFF');
  assert.equal(ascii(8, 4), 'WAVE');
  assert.equal(ascii(12, 4), 'fmt ');
  assert.equal(view.getUint16(20, true), 1); // PCM
  assert.equal(view.getUint16(22, true), 1); // Mono
  assert.equal(view.getUint32(24, true), 16000); // Downsampled to 16 kHz
  assert.equal(view.getUint16(34, true), 16); // 16-bit
  assert.equal(ascii(36, 4), 'data');
  const dataSize = view.getUint32(40, true);
  assert.equal(dataSize, 1600 * 2); // 0.1s * 16000 samples * 2 bytes
  assert.equal(wavBuffer.byteLength, 44 + dataSize);
});

test('analyzeVoiceTune distinguishes silence, deep bass voice, bright high voice, and onset transients', () => {
  const fftBins = 256;
  const sampleRate = 48000;
  const binHz = sampleRate / (2 * fftBins); // 93.75 Hz per bin

  // 1. Silence
  const silentTime = new Uint8Array(512).fill(128);
  const silentFreq = new Uint8Array(fftBins).fill(0);
  const silentMetrics = analyzeVoiceTune(silentTime, silentFreq, sampleRate, 0);
  assert.equal(silentMetrics.level, 0);
  assert.equal(silentMetrics.isSpeaking, false);
  assert.equal(silentMetrics.peakPulse, 0);

  // 2. Deep warm voice (~180 Hz energy)
  const bassFreq = new Uint8Array(fftBins).fill(0);
  const bassBin = Math.round(180 / binHz);
  bassFreq[bassBin] = 220;
  bassFreq[bassBin + 1] = 170;
  const spokenTime = new Uint8Array(512);
  for (let i = 0; i < spokenTime.length; i += 1) {
    spokenTime[i] = Math.round(128 + Math.sin((2 * Math.PI * 180 * i) / sampleRate) * 48);
  }
  const bassMetrics = analyzeVoiceTune(spokenTime, bassFreq, sampleRate, 0);
  assert.equal(bassMetrics.isSpeaking, true);
  assert.ok(bassMetrics.bass > bassMetrics.treble, 'deep voice should have higher bass than treble');
  assert.ok(bassMetrics.pitchNorm < 0.35, `deep voice pitchNorm expected <0.35, got ${bassMetrics.pitchNorm}`);
  assert.ok(bassMetrics.peakPulse > 0.25, 'speech onset from silence should trigger peakPulse');

  // 3. High bright voice (~1900 Hz energy)
  const highFreq = new Uint8Array(fftBins).fill(0);
  const highBin = Math.round(1900 / binHz);
  highFreq[highBin] = 220;
  highFreq[highBin + 1] = 190;
  const highMetrics = analyzeVoiceTune(spokenTime, highFreq, sampleRate, bassMetrics.level);
  assert.equal(highMetrics.isSpeaking, true);
  assert.ok(highMetrics.treble > highMetrics.bass, 'bright voice should have higher treble than bass');
  assert.ok(
    highMetrics.pitchNorm > bassMetrics.pitchNorm + 0.4,
    'high voice tune should map significantly higher than deep voice tune',
  );
});

test('extractSummaryText parses summary strings, nested JSON payloads, and arrays', () => {
  assert.equal(extractSummaryText('  Key takeaway  '), 'Key takeaway');
  assert.equal(extractSummaryText({ summary: 'សង្ខេបកិច្ចប្រជុំ' }), 'សង្ខេបកិច្ចប្រជុំ');
  assert.equal(
    extractSummaryText({ data: { summary_text: 'Nested summary text' } }),
    'Nested summary text',
  );
  assert.equal(
    extractSummaryText(['Point 1', 'Point 2']),
    'Point 1\nPoint 2',
  );
  assert.equal(extractSummaryText({}), '');
});

test('buildMeetingSummaryFilename creates deterministic timestamped .txt filename', () => {
  const fixedDate = new Date(2026, 4, 9, 14, 7);
  assert.equal(
    buildMeetingSummaryFilename(fixedDate),
    'meeting-summary-20260509-1407.txt',
  );
});

test('shouldAutoOpenMicPermissionDialog suppresses dialog once microphone is allowed', () => {
  assert.equal(
    shouldAutoOpenMicPermissionDialog({
      permissionState: 'granted',
      hasLabeledAudioInput: false,
      previouslyAllowed: false,
    }),
    false,
  );
  assert.equal(
    shouldAutoOpenMicPermissionDialog({
      permissionState: 'prompt',
      hasLabeledAudioInput: false,
      previouslyAllowed: true,
    }),
    false,
  );
  assert.equal(
    shouldAutoOpenMicPermissionDialog({
      permissionState: 'unknown',
      hasLabeledAudioInput: true,
      previouslyAllowed: false,
    }),
    false,
  );
  assert.equal(
    shouldAutoOpenMicPermissionDialog({
      permissionState: 'prompt',
      hasLabeledAudioInput: false,
      previouslyAllowed: false,
    }),
    true,
  );
  assert.equal(
    shouldAutoOpenMicPermissionDialog({
      permissionState: 'denied',
      hasLabeledAudioInput: true,
      previouslyAllowed: true,
    }),
    true,
  );
});


