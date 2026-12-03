import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buildProfileUpdatePayload,
  EMPTY_PROFILE_FORM,
  formatRoleLabel,
  getDisplayUsername,
  isProfileFormDirty,
} from './profileUtils';

test('buildProfileUpdatePayload trims values and preserves empty strings to clear backend fields', () => {
  const payload = buildProfileUpdatePayload({
    firstName: '  Thor  ',
    lastName: ' Nith ',
    phoneNumber: '   ',
    avatarUrl: '',
    bio: '  ',
  });

  assert.deepEqual(payload, {
    first_name: 'Thor',
    last_name: 'Nith',
    phone_number: '',
    bio: '',
    avatar_url: '',
    preferences: null,
  });
});

test('formatRoleLabel normalizes uppercase roles and strips _ROLE suffix', () => {
  assert.equal(formatRoleLabel('SUPER_ADMIN'), 'Super Admin');
  assert.equal(formatRoleLabel('ADMIN_ROLE'), 'Admin');
  assert.equal(formatRoleLabel('editor-user'), 'Editor User');
  assert.equal(formatRoleLabel(undefined), 'User');
});

test('getDisplayUsername hides username when it duplicates email', () => {
  assert.equal(getDisplayUsername('user@example.com', 'USER@EXAMPLE.COM'), null);
  assert.equal(getDisplayUsername('thornith', 'user@example.com'), 'thornith');
  assert.equal(getDisplayUsername('  ', 'user@example.com'), null);
});

test('isProfileFormDirty detects field edits and missing profiles', () => {
  assert.equal(isProfileFormDirty(EMPTY_PROFILE_FORM, EMPTY_PROFILE_FORM, false), false);
  assert.equal(isProfileFormDirty(EMPTY_PROFILE_FORM, EMPTY_PROFILE_FORM, true), true);
  assert.equal(
    isProfileFormDirty({ ...EMPTY_PROFILE_FORM, bio: 'Hello' }, EMPTY_PROFILE_FORM, false),
    true,
  );
});
