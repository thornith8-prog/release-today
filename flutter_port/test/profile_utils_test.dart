import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/models/models.dart';
import 'package:release_today/utils/profile_utils.dart';

void main() {
  group('validateProfilePhoto & detectProfilePhotoMimeType', () {
    test('accepts JPEG, PNG, WebP, and GIF within 5 MB limit', () {
      expect(
        validateProfilePhoto(filename: 'avatar.jpg', byteLength: 102400),
        isNull,
      );
      expect(
        validateProfilePhoto(filename: 'avatar.png', byteLength: 204800),
        isNull,
      );
      expect(
        validateProfilePhoto(filename: 'avatar.webp', byteLength: 512000),
        isNull,
      );
      expect(
        validateProfilePhoto(
          filename: 'avatar.gif',
          byteLength: profilePhotoMaxBytes,
        ),
        isNull,
      );
      expect(detectProfilePhotoMimeType('portrait.JPEG'), 'image/jpeg');
      expect(detectProfilePhotoMimeType('portrait.webp'), 'image/webp');
    });

    test('rejects empty, oversized, and unsupported files', () {
      expect(
        validateProfilePhoto(filename: 'empty.png', byteLength: 0),
        'profile_photo_empty',
      );
      expect(
        validateProfilePhoto(
          filename: 'huge.jpg',
          byteLength: profilePhotoMaxBytes + 1,
        ),
        'profile_photo_too_large',
      );
      expect(
        validateProfilePhoto(filename: 'doc.pdf', byteLength: 2048),
        'profile_photo_invalid_type',
      );
    });
  });

  group('buildProfileMultipartFieldsFromPayload', () {
    test('includes avatar_url and JSON-encoded preferences when no photo is attached', () {
      const form = ProfileFormState(
        firstName: ' Sok ',
        lastName: ' Dara ',
        phoneNumber: ' +855 12 345 678 ',
        avatarUrl: ' https://cdn.example.com/a.jpg ',
        bio: ' Reader ',
      );
      final payload = buildProfileUpdatePayload(
        form,
        preferences: {'theme': 'dark'},
      );
      final fields = buildProfileMultipartFieldsFromPayload(
        payload,
        hasSelectedPhoto: false,
      );

      expect(fields['first_name'], 'Sok');
      expect(fields['last_name'], 'Dara');
      expect(fields['phone_number'], '+855 12 345 678');
      expect(fields['bio'], 'Reader');
      expect(fields['avatar_url'], 'https://cdn.example.com/a.jpg');
      expect(fields['preferences'], jsonEncode({'theme': 'dark'}));
    });

    test('omits avatar_url when a new photo file is selected', () {
      const form = ProfileFormState(
        firstName: 'Sok',
        lastName: 'Dara',
        phoneNumber: '',
        avatarUrl: 'https://cdn.example.com/old.jpg',
        bio: '',
      );
      final fields = buildProfileMultipartFieldsFromPayload(
        buildProfileUpdatePayload(form),
        hasSelectedPhoto: true,
      );

      expect(fields.containsKey('avatar_url'), isFalse);
      expect(fields['first_name'], 'Sok');
    });
  });

  group('formatMemberDate', () {
    test('formats ISO dates cleanly in English and Khmer without intl', () {
      expect(formatMemberDate('2025-03-15T12:00:00Z', 'en'), 'Mar 15, 2025');
      expect(formatMemberDate('2025-03-15T12:00:00Z', 'km'), '15 មីនា 2025');
      expect(formatMemberDate('', 'en'), '');
    });
  });

  group('isProfileFormDirty & formatPhotoFileSize', () {
    test('marks form dirty when profile is missing or a photo is selected', () {
      const profile = UserProfile(
        userId: 'u1',
        username: 'tester',
        email: 'tester@example.com',
        role: 'USER_ROLE',
        roles: ['USER_ROLE'],
        permissions: [],
        canAccessAdminPortal: false,
        isActive: true,
        isVerified: true,
        firstName: 'Sok',
        lastName: 'Dara',
      );
      final form = formFromProfile(profile);

      expect(isProfileFormDirty(form, profile), isFalse);
      expect(
        isProfileFormDirty(form, profile, hasSelectedPhoto: true),
        isTrue,
      );
      expect(
        isProfileFormDirty(ProfileFormState.empty, null, profileMissing: true),
        isTrue,
      );
      expect(formatPhotoFileSize(204800), '200 KB');
      expect(
        ProfilePhotoSelection(
          bytes: Uint8List.fromList([1, 2, 3]),
          filename: 'a.png',
          mimeType: 'image/png',
        ).bytes.length,
        3,
      );
    });
  });
}
