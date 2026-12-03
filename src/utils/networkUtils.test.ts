import test from 'node:test';
import assert from 'node:assert/strict';
import {
  isLikelyNetworkError,
  shouldAutoRetryOnRecovery,
} from './networkUtils';

test('isLikelyNetworkError recognizes offline and fetch failures', () => {
  assert.equal(isLikelyNetworkError('No internet connection. Waiting to reconnect…'), true);
  assert.equal(isLikelyNetworkError(new Error('Unable to reach server. Please check your connection.')), true);
  assert.equal(isLikelyNetworkError(new TypeError('Failed to fetch')), true);
  assert.equal(isLikelyNetworkError(new Error('Invalid password')), false);
  assert.equal(isLikelyNetworkError(null), false);
});

test('shouldAutoRetryOnRecovery triggers when data is missing or errored and not already loading', () => {
  assert.equal(shouldAutoRetryOnRecovery({ hasData: false, error: null, isLoading: false }), true);
  assert.equal(shouldAutoRetryOnRecovery({ hasData: true, error: 'Failed to load', isLoading: false }), true);
  assert.equal(shouldAutoRetryOnRecovery({ hasData: true, error: null, isLoading: false }), false);
  assert.equal(shouldAutoRetryOnRecovery({ hasData: false, error: 'Failed', isLoading: true }), false);
});
