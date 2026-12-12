import assert from 'node:assert/strict';
import test from 'node:test';
import {
  isKeycloakNotConfiguredMessage,
  isKeycloakNotConfiguredResponse,
} from './authFlowUtils.ts';

test('isKeycloakNotConfiguredResponse detects FastAPI 503 Keycloak detail', () => {
  assert.equal(
    isKeycloakNotConfiguredResponse(503, {
      detail: 'Keycloak authentication is not configured',
    }),
    true,
  );
});

test('isKeycloakNotConfiguredResponse detects 500/401/error-envelope variants', () => {
  assert.equal(
    isKeycloakNotConfiguredResponse(500, {
      message: 'Keycloak authentication is not configured.',
    }),
    true,
  );
  assert.equal(
    isKeycloakNotConfiguredResponse(401, {
      error_code: 'KEYCLOAK_NOT_CONFIGURED',
      detail: 'Authentication unavailable',
    }),
    true,
  );
  assert.equal(
    isKeycloakNotConfiguredResponse(200, {
      status: 'error',
      code: 503,
      message: 'Keycloak authentication is not configured',
    }),
    true,
  );
  assert.equal(
    isKeycloakNotConfiguredResponse(503, 'Keycloak authentication is not configured'),
    true,
  );
});

test('isKeycloakNotConfiguredResponse ignores normal 200 and regular auth errors', () => {
  assert.equal(
    isKeycloakNotConfiguredResponse(200, {
      status: 'success',
      data: { message: 'Keycloak authentication is not configured' },
    }),
    false,
  );
  assert.equal(
    isKeycloakNotConfiguredResponse(401, {
      detail: 'Invalid authentication token: Not enough segments',
      error_code: 'INVALID_TOKEN',
    }),
    false,
  );
  assert.equal(
    isKeycloakNotConfiguredMessage('Invalid email or password.'),
    false,
  );
});
