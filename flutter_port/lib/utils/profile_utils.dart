import 'package:intl/intl.dart';

import '../models/models.dart';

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

UserProfileUpdatePayload buildProfileUpdatePayload(ProfileFormState form) {
  String? normalize(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  return UserProfileUpdatePayload(
    firstName: normalize(form.firstName),
    lastName: normalize(form.lastName),
    phoneNumber: normalize(form.phoneNumber),
    avatarUrl: normalize(form.avatarUrl),
    bio: normalize(form.bio),
  );
}

bool isProfileFormDirty(ProfileFormState form, UserProfile? profile) {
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

String formatMemberDate(String? isoDate, String lang) {
  if (isoDate == null || isoDate.trim().isEmpty) return '';
  final parsed = DateTime.tryParse(isoDate.trim());
  if (parsed == null) return isoDate.trim();
  try {
    final locale = lang == 'km' ? 'km' : 'en_US';
    return DateFormat.yMMMd(locale).format(parsed.toLocal());
  } catch (_) {
    return DateFormat.yMMMd('en_US').format(parsed.toLocal());
  }
}
