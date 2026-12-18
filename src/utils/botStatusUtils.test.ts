import assert from 'node:assert/strict';
import test from 'node:test';
import { isBotServiceComingSoonStatus } from './botStatusUtils.ts';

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
