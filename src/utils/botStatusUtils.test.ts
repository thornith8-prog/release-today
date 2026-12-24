import assert from 'node:assert/strict';
import test from 'node:test';
import {
  DEFAULT_TELEGRAM_BOT_URL,
  isBotServiceComingSoonStatus,
  normalizeBotPath,
  normalizeTelegramBotUrl,
} from './botStatusUtils.ts';

test('isBotServiceComingSoonStatus returns true only for 500 and 502 status codes', () => {
  assert.equal(isBotServiceComingSoonStatus(500), true);
  assert.equal(isBotServiceComingSoonStatus(502), true);
  assert.equal(isBotServiceComingSoonStatus(200), false);
  assert.equal(isBotServiceComingSoonStatus(401), false);
  assert.equal(isBotServiceComingSoonStatus(404), false);
  assert.equal(isBotServiceComingSoonStatus(503), false);
  assert.equal(isBotServiceComingSoonStatus(null), false);
  assert.equal(isBotServiceComingSoonStatus(undefined), false);
});

test('normalizeTelegramBotUrl strips /v1, /v1/*, /api/bot/*, quotes, trailing slashes, and adds https scheme', () => {
  assert.equal(normalizeTelegramBotUrl(''), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/v1'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/v1/'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/v1/status'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/v1/join/'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/v1/leave'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('bot.releasetoday.online/v1/join'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('"https://bot.releasetoday.online/v1"'), DEFAULT_TELEGRAM_BOT_URL);
  assert.equal(normalizeTelegramBotUrl('https://bot.releasetoday.online/api/bot/status'), DEFAULT_TELEGRAM_BOT_URL);
});

test('normalizeBotPath enforces leading slash, removes trailing slash, and converts legacy paths to /v1/*', () => {
  assert.equal(normalizeBotPath('', 'status'), '/v1/status');
  assert.equal(normalizeBotPath('/v1/status/', 'status'), '/v1/status');
  assert.equal(normalizeBotPath('v1/status', 'status'), '/v1/status');
  assert.equal(normalizeBotPath('/bot/status', 'status'), '/v1/status');
  assert.equal(normalizeBotPath('/api/bot/join/', 'join'), '/v1/join');
  assert.equal(normalizeBotPath('/leave', 'leave'), '/v1/leave');
});
