export interface SetNewPasswordValidationInput {
  currentPassword: string;
  newPassword: string;
  confirmPassword: string;
}

export interface SetNewPasswordValidationErrors {
  currentPassword?: 'required';
  newPassword?: 'required' | 'min_length' | 'max_length' | 'same_as_current';
  confirmPassword?: 'required' | 'mismatch';
}

export interface PasswordStrengthInfo {
  score: 0 | 1 | 2 | 3 | 4;
  minLength: boolean;
  hasMixedCase: boolean;
  hasNumber: boolean;
  hasSymbol: boolean;
  differsFromCurrent: boolean;
}

function asRecord(val: unknown): Record<string, unknown> | null {
  return val !== null && typeof val === 'object' && !Array.isArray(val)
    ? (val as Record<string, unknown>)
    : null;
}

function collectErrorSignals(body: unknown): string {
  if (typeof body === 'string') return body.toUpperCase();
  const map = asRecord(body);
  if (!map) return '';

  const parts: string[] = [];
  for (const key of ['code', 'error', 'error_code', 'detail', 'message', 'status']) {
    const val = map[key];
    if (typeof val === 'string') {
      parts.push(val);
    } else if (val && typeof val === 'object' && !Array.isArray(val)) {
      const nested = asRecord(val);
      if (nested) {
        for (const nk of ['code', 'error', 'error_code', 'detail', 'message']) {
          if (typeof nested[nk] === 'string') parts.push(nested[nk] as string);
        }
      }
    }
  }
  if (Array.isArray(map.detail)) {
    for (const item of map.detail) {
      const nested = asRecord(item);
      if (nested) {
        if (typeof nested.msg === 'string') parts.push(nested.msg);
        if (typeof nested.message === 'string') parts.push(nested.message);
      }
    }
  }
  const data = asRecord(map.data);
  if (data) {
    for (const key of ['code', 'error', 'error_code', 'detail', 'message']) {
      if (typeof data[key] === 'string') parts.push(data[key] as string);
    }
  }
  return parts.join(' ').toUpperCase();
}

export function isKeycloakNotConfiguredMessage(message: string): boolean {
  const upper = message.trim().toUpperCase();
  if (!upper) return false;
  return (
    (upper.includes('KEYCLOAK') && upper.includes('NOT CONFIGURED')) ||
    upper.includes('KEYCLOAK_NOT_CONFIGURED') ||
    upper.includes('KEYCLOAK AUTHENTICATION IS NOT CONFIGURED') ||
    upper.includes('AUTHENTICATION IS NOT CONFIGURED')
  );
}

export function isKeycloakNotConfiguredResponse(
  status: number | null,
  body: unknown,
): boolean {
  if (status !== null && status >= 200 && status < 300) {
    const map = asRecord(body);
    const statusStr = typeof map?.status === 'string' ? map.status.toLowerCase() : '';
    const codeNum = typeof map?.code === 'number' ? map.code : 0;
    if (statusStr !== 'error' && codeNum < 400) {
      return false;
    }
  }
  const signals = collectErrorSignals(body);
  return isKeycloakNotConfiguredMessage(signals);
}

export function isPasswordChangeRequiredResponse(
  status: number | null,
  body: unknown,
): boolean {
  if (status !== 403) return false;
  const signals = collectErrorSignals(body);
  return (
    signals.includes('PASSWORD_CHANGE_REQUIRED') ||
    signals.includes('MUST_CHANGE_PASSWORD') ||
    signals.includes('PASSWORD CHANGE REQUIRED')
  );
}

export function extractMustChangePassword(payload: unknown): boolean {
  const root = asRecord(payload);
  if (!root) return false;

  const data = asRecord(root.data) ?? root;
  const user = asRecord(data.user) ?? asRecord(root.user);

  const candidates = [
    data.must_change_password,
    data.mustChangePassword,
    user?.must_change_password,
    user?.mustChangePassword,
    root.must_change_password,
    root.mustChangePassword,
  ];

  for (const value of candidates) {
    if (typeof value === 'boolean') return value;
  }
  return false;
}

export function validateSetNewPasswordForm(
  input: SetNewPasswordValidationInput,
): SetNewPasswordValidationErrors {
  const errors: SetNewPasswordValidationErrors = {};

  if (!input.currentPassword || input.currentPassword.length === 0) {
    errors.currentPassword = 'required';
  }

  if (!input.newPassword || input.newPassword.length === 0) {
    errors.newPassword = 'required';
  } else if (input.newPassword.length < 8) {
    errors.newPassword = 'min_length';
  } else if (input.newPassword.length > 128) {
    errors.newPassword = 'max_length';
  } else if (input.currentPassword && input.newPassword === input.currentPassword) {
    errors.newPassword = 'same_as_current';
  }

  if (!input.confirmPassword || input.confirmPassword.length === 0) {
    errors.confirmPassword = 'required';
  } else if (input.confirmPassword !== input.newPassword) {
    errors.confirmPassword = 'mismatch';
  }

  return errors;
}

export function getPasswordStrength(
  newPassword: string,
  currentPassword = '',
): PasswordStrengthInfo {
  const minLength = newPassword.length >= 8;
  const hasMixedCase = /[a-z]/.test(newPassword) && /[A-Z]/.test(newPassword);
  const hasNumber = /\d/.test(newPassword);
  const hasSymbol = /[^A-Za-z0-9]/.test(newPassword);
  const differsFromCurrent =
    newPassword.length > 0 && (!currentPassword || newPassword !== currentPassword);

  if (!newPassword) {
    return {
      score: 0,
      minLength: false,
      hasMixedCase: false,
      hasNumber: false,
      hasSymbol: false,
      differsFromCurrent: false,
    };
  }

  let points = 0;
  if (minLength) points += 1;
  if (hasMixedCase) points += 1;
  if (hasNumber) points += 1;
  if (hasSymbol || newPassword.length >= 12) points += 1;

  const clamped = Math.min(4, Math.max(1, points)) as 1 | 2 | 3 | 4;
  return {
    score: clamped,
    minLength,
    hasMixedCase,
    hasNumber,
    hasSymbol,
    differsFromCurrent,
  };
}
