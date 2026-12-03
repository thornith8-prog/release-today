import test from 'node:test';
import assert from 'node:assert/strict';
import {
  extractMustChangePassword,
  getPasswordStrength,
  isPasswordChangeRequiredResponse,
  isTokenExpiredResponse,
  validateSetNewPasswordForm,
} from './authFlowUtils';

test('isTokenExpiredResponse detects 401 TOKEN_EXPIRED across envelope shapes', () => {
  assert.equal(
    isTokenExpiredResponse(401, { detail: { code: 'TOKEN_EXPIRED', message: 'Expired' } }),
    true,
  );
  assert.equal(isTokenExpiredResponse(401, { detail: 'TOKEN_EXPIRED' }), true);
  assert.equal(isTokenExpiredResponse(401, null), true);
  assert.equal(isTokenExpiredResponse(403, { detail: 'TOKEN_EXPIRED' }), false);
});

test('isPasswordChangeRequiredResponse detects 403 PASSWORD_CHANGE_REQUIRED only on 403', () => {
  assert.equal(
    isPasswordChangeRequiredResponse(403, {
      detail: { code: 'PASSWORD_CHANGE_REQUIRED', message: 'Must change password' },
    }),
    true,
  );
  assert.equal(
    isPasswordChangeRequiredResponse(403, { error_code: 'PASSWORD_CHANGE_REQUIRED' }),
    true,
  );
  assert.equal(
    isPasswordChangeRequiredResponse(403, { detail: 'Forbidden resource' }),
    false,
  );
  assert.equal(
    isPasswordChangeRequiredResponse(401, { code: 'PASSWORD_CHANGE_REQUIRED' }),
    false,
  );
});

test('extractMustChangePassword reads flag from TokenResponse, nested data, or user object', () => {
  assert.equal(
    extractMustChangePassword({
      data: {
        access_token: 'abc',
        must_change_password: true,
        user: { user_id: '1', must_change_password: true },
      },
    }),
    true,
  );
  assert.equal(
    extractMustChangePassword({
      data: { user: { user_id: '1', must_change_password: true } },
    }),
    true,
  );
  assert.equal(
    extractMustChangePassword({
      data: {
        access_token: 'fresh',
        must_change_password: false,
        user: { user_id: '1', must_change_password: false },
      },
    }),
    false,
  );
  assert.equal(extractMustChangePassword({ must_change_password: true }), true);
});

test('validateSetNewPasswordForm enforces current password, length, non-reuse, and match', () => {
  assert.deepEqual(
    validateSetNewPasswordForm({
      currentPassword: '',
      newPassword: 'short',
      confirmPassword: 'other',
    }),
    {
      currentPassword: 'required',
      newPassword: 'min_length',
      confirmPassword: 'mismatch',
    },
  );

  assert.deepEqual(
    validateSetNewPasswordForm({
      currentPassword: 'TempPass@123',
      newPassword: 'TempPass@123',
      confirmPassword: 'TempPass@123',
    }),
    {
      newPassword: 'same_as_current',
    },
  );

  assert.deepEqual(
    validateSetNewPasswordForm({
      currentPassword: 'TempPass@123',
      newPassword: 'NewStrongPass@2027',
      confirmPassword: 'NewStrongPass@2027',
    }),
    {},
  );
});

test('getPasswordStrength scores password complexity and checks non-reuse', () => {
  assert.equal(getPasswordStrength('').score, 0);
  const weak = getPasswordStrength('abcdefg', 'TempPass@1');
  assert.equal(weak.minLength, false);
  assert.equal(weak.score, 1);

  const strong = getPasswordStrength('ReleaseToday@2027', 'TempPass@1');
  assert.equal(strong.score, 4);
  assert.equal(strong.minLength, true);
  assert.equal(strong.hasMixedCase, true);
  assert.equal(strong.hasNumber, true);
  assert.equal(strong.hasSymbol, true);
  assert.equal(strong.differsFromCurrent, true);
});
