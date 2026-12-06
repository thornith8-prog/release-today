import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import {
  buildProfileMultipartFormData,
  buildProfileUpdatePayload,
  EMPTY_PROFILE_FORM,
  formatPhotoFileSize,
  isProfileFormDirty,
  PROFILE_PHOTO_MAX_BYTES,
  validateProfilePhotoFile,
} from './profileUtils';

describe('validateProfilePhotoFile', () => {
  it('accepts JPEG, PNG, WebP, and GIF within 5 MB limit', () => {
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'avatar.jpg', type: 'image/jpeg', size: 120_000 }),
      { ok: true },
    );
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'avatar.png', type: 'image/png', size: 512_000 }),
      { ok: true },
    );
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'avatar.webp', type: 'image/webp', size: 2_048_000 }),
      { ok: true },
    );
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'avatar.gif', type: 'image/gif', size: PROFILE_PHOTO_MAX_BYTES }),
      { ok: true },
    );
  });

  it('falls back to filename extension when browser omits MIME type', () => {
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'portrait.WEBP', type: '', size: 42_000 }),
      { ok: true },
    );
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'notes.pdf', type: '', size: 42_000 }),
      { ok: false, errorKey: 'profile_photo_invalid_type' },
    );
  });

  it('rejects empty, oversized, and unsupported file types', () => {
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'empty.png', type: 'image/png', size: 0 }),
      { ok: false, errorKey: 'profile_photo_empty' },
    );
    assert.deepEqual(
      validateProfilePhotoFile({
        name: 'huge.jpg',
        type: 'image/jpeg',
        size: PROFILE_PHOTO_MAX_BYTES + 1,
      }),
      { ok: false, errorKey: 'profile_photo_too_large' },
    );
    assert.deepEqual(
      validateProfilePhotoFile({ name: 'vector.svg', type: 'image/svg+xml', size: 4_096 }),
      { ok: false, errorKey: 'profile_photo_invalid_type' },
    );
  });
});

describe('formatPhotoFileSize', () => {
  it('formats bytes, kilobytes, and megabytes cleanly', () => {
    assert.equal(formatPhotoFileSize(0), '0 B');
    assert.equal(formatPhotoFileSize(512), '512 B');
    assert.equal(formatPhotoFileSize(204_800), '200 KB');
    assert.equal(formatPhotoFileSize(2.5 * 1024 * 1024), '2.5 MB');
  });
});

describe('buildProfileMultipartFormData', () => {
  it('appends text fields, avatar_url, and JSON-encoded preferences when no photo is attached', () => {
    const fd = buildProfileMultipartFormData(
      {
        firstName: '  Sok  ',
        lastName: '  Dara ',
        phoneNumber: ' +855 12 345 678 ',
        avatarUrl: ' https://cdn.example.com/old.png ',
        bio: '  News reader  ',
      },
      { theme: 'dark', notifications: true },
      null,
    );

    assert.equal(fd.get('first_name'), 'Sok');
    assert.equal(fd.get('last_name'), 'Dara');
    assert.equal(fd.get('phone_number'), '+855 12 345 678');
    assert.equal(fd.get('bio'), 'News reader');
    assert.equal(fd.get('avatar_url'), 'https://cdn.example.com/old.png');
    assert.equal(fd.get('preferences'), JSON.stringify({ theme: 'dark', notifications: true }));
    assert.equal(fd.get('photo'), null);
  });

  it('appends photo file and omits avatar_url when uploading a profile photo', () => {
    const pngBytes = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    const photoBlob = new Blob([pngBytes], { type: 'image/png' });
    const fd = buildProfileMultipartFormData(
      {
        firstName: 'Sok',
        lastName: 'Dara',
        phoneNumber: '',
        avatarUrl: 'https://cdn.example.com/stale.png',
        bio: '',
      },
      null,
      photoBlob,
      'my-avatar.png',
    );

    assert.equal(fd.get('first_name'), 'Sok');
    assert.equal(fd.get('last_name'), 'Dara');
    assert.equal(fd.get('avatar_url'), null);
    assert.equal(fd.get('preferences'), null);
    const uploaded = fd.get('photo');
    assert.ok(uploaded instanceof Blob);
    assert.equal((uploaded as File).name, 'my-avatar.png');
    assert.equal(uploaded.size, pngBytes.length);
  });
});

describe('isProfileFormDirty & buildProfileUpdatePayload', () => {
  it('marks form dirty when a photo is selected even if text fields are unchanged', () => {
    assert.equal(isProfileFormDirty(EMPTY_PROFILE_FORM, EMPTY_PROFILE_FORM, false, false), false);
    assert.equal(isProfileFormDirty(EMPTY_PROFILE_FORM, EMPTY_PROFILE_FORM, false, true), true);
    assert.equal(isProfileFormDirty(EMPTY_PROFILE_FORM, EMPTY_PROFILE_FORM, true, false), true);
  });

  it('keeps JSON update payload builder consistent with trimmed fields', () => {
    const payload = buildProfileUpdatePayload(
      {
        firstName: ' Alice ',
        lastName: ' Kim ',
        phoneNumber: ' 012345 ',
        avatarUrl: ' https://example.com/a.jpg ',
        bio: ' Bio ',
      },
      { lang: 'km' },
    );
    assert.deepEqual(payload, {
      first_name: 'Alice',
      last_name: 'Kim',
      phone_number: '012345',
      avatar_url: 'https://example.com/a.jpg',
      bio: 'Bio',
      preferences: { lang: 'km' },
    });
  });
});
