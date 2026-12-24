import 'dart:convert';
import 'dart:typed_data';

import '../models/models.dart';

const int profilePhotoMaxBytes = 5 * 1024 * 1024; // 5 MB
const List<String> profilePhotoAllowedExtensions = [
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
];

class ProfilePhotoSelection {
  const ProfilePhotoSelection({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

String? detectProfilePhotoMimeType(String filename, {String? mimeType}) {
  final rawMime = (mimeType ?? '').trim().toLowerCase();
  if (rawMime.isNotEmpty) {
    final normalized = rawMime == 'image/jpg' ? 'image/jpeg' : rawMime;
    if (normalized == 'image/jpeg' ||
        normalized == 'image/png' ||
        normalized == 'image/webp' ||
        normalized == 'image/gif') {
      return normalized;
    }
    return null;
  }

  final cleanName = filename.trim().toLowerCase();
  final dotIdx = cleanName.lastIndexOf('.');
  if (dotIdx < 0 || dotIdx == cleanName.length - 1) return null;
  switch (cleanName.substring(dotIdx + 1)) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'gif':
      return 'image/gif';
    default:
      return null;
  }
}

/// Returns `null` when valid, or a translation error key when invalid.
String? validateProfilePhoto({
  required String filename,
  required int byteLength,
  String? mimeType,
}) {
  if (byteLength <= 0) return 'profile_photo_empty';
  if (byteLength > profilePhotoMaxBytes) return 'profile_photo_too_large';
  if (detectProfilePhotoMimeType(filename, mimeType: mimeType) == null) {
    return 'profile_photo_invalid_type';
  }
  return null;
}

String formatPhotoFileSize(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).round();
    return '${kb < 1 ? 1 : kb} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class ProfileFormState {
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final String avatarUrl;
  final String bio;

  const ProfileFormState({
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    required this.avatarUrl,
    required this.bio,
  });

  static const ProfileFormState empty = ProfileFormState(
    firstName: '',
    lastName: '',
    phoneNumber: '',
    avatarUrl: '',
    bio: '',
  );

  ProfileFormState copyWith({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? avatarUrl,
    String? bio,
  }) {
    return ProfileFormState(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
    );
  }
}

ProfileFormState formFromProfile(UserProfile? profile) {
  if (profile == null) return ProfileFormState.empty;
  return ProfileFormState(
    firstName: profile.firstName ?? '',
    lastName: profile.lastName ?? '',
    phoneNumber: profile.phoneNumber ?? '',
    avatarUrl: profile.avatarUrl ?? '',
    bio: profile.bio ?? '',
  );
}

UserProfileUpdatePayload buildProfileUpdatePayload(
  ProfileFormState form, {
  Map<String, dynamic>? preferences,
}) {
  return UserProfileUpdatePayload(
    firstName: form.firstName.trim(),
    lastName: form.lastName.trim(),
    phoneNumber: form.phoneNumber.trim(),
    avatarUrl: form.avatarUrl.trim(),
    bio: form.bio.trim(),
    preferences: preferences,
  );
}

Map<String, String> buildProfileMultipartFieldsFromPayload(
  UserProfileUpdatePayload payload, {
  Map<String, dynamic>? preferences,
  bool hasSelectedPhoto = false,
}) {
  final fields = <String, String>{
    'first_name': (payload.firstName ?? '').trim(),
    'last_name': (payload.lastName ?? '').trim(),
    'phone_number': (payload.phoneNumber ?? '').trim(),
    'bio': (payload.bio ?? '').trim(),
  };
  if (!hasSelectedPhoto) {
    fields['avatar_url'] = (payload.avatarUrl ?? '').trim();
  }
  final resolvedPrefs = preferences ?? payload.preferences;
  if (resolvedPrefs != null) {
    fields['preferences'] = jsonEncode(resolvedPrefs);
  }
  return fields;
}

bool isProfileFormDirty(
  ProfileFormState form,
  UserProfile? profile, {
  bool profileMissing = false,
  bool hasSelectedPhoto = false,
}) {
  if (profileMissing || hasSelectedPhoto) return true;
  final base = formFromProfile(profile);
  return form.firstName.trim() != base.firstName.trim() ||
      form.lastName.trim() != base.lastName.trim() ||
      form.phoneNumber.trim() != base.phoneNumber.trim() ||
      form.avatarUrl.trim() != base.avatarUrl.trim() ||
      form.bio.trim() != base.bio.trim();
}

String formatRoleLabel(String? role) {
  if (role == null || role.trim().isEmpty) return 'Member';
  final normalized = role.trim().replaceAll(RegExp(r'_ROLE$', caseSensitive: false), '');
  return normalized
      .split(RegExp(r'[\s_-]+'))
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}')
      .join(' ');
}

bool isAdminRole(String? role) {
  if (role == null || role.trim().isEmpty) return false;
  final normalized = role
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), '_');
  return normalized.contains('ADMIN');
}

bool canViewAdminTools(UserProfile? profile, {String? fallbackRole}) {
  if (profile?.canAccessAdminPortal == true) return true;
  if (isAdminRole(profile?.role)) return true;
  if (profile != null && profile.roles.any(isAdminRole)) return true;
  return isAdminRole(fallbackRole);
}

String getDisplayUsername({
  String? username,
  String? firstName,
  String? lastName,
  String? email,
}) {
  final full = [firstName, lastName]
      .whereType<String>()
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .join(' ');
  if (full.isNotEmpty) return full;
  final cleanUsername = (username ?? '').trim();
  if (cleanUsername.isNotEmpty) return cleanUsername;
  final cleanEmail = (email ?? '').trim();
  if (cleanEmail.isNotEmpty) {
    return cleanEmail.split('@').first;
  }
  return 'User';
}

const List<String> _enMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> _kmMonths = [
  'មករា', 'កុម្ភៈ', 'មីនា', 'មេសា', 'ឧសភា', 'មិថុនា',
  'កក្កដា', 'សីហា', 'កញ្ញា', 'តុលា', 'វិច្ឆិកា', 'ធ្នូ',
];

String formatMemberDate(String? isoDate, String lang) {
  if (isoDate == null || isoDate.trim().isEmpty) return '';
  final parsed = DateTime.tryParse(isoDate.trim());
  if (parsed == null) return isoDate.trim();
  final local = parsed.toLocal();
  final months = lang == 'km' ? _kmMonths : _enMonths;
  final month = months[local.month - 1];
  return lang == 'km'
      ? '${local.day} $month ${local.year}'
      : '$month ${local.day}, ${local.year}';
}
