import type { UserProfile, UserProfileUpdatePayload } from '../types/models';

export interface ProfileFormState {
  firstName: string;
  lastName: string;
  phoneNumber: string;
  avatarUrl: string;
  bio: string;
}

export const EMPTY_PROFILE_FORM: ProfileFormState = {
  firstName: '',
  lastName: '',
  phoneNumber: '',
  avatarUrl: '',
  bio: '',
};

export function formFromProfile(profile: UserProfile): ProfileFormState {
  return {
    firstName: profile.firstName ?? '',
    lastName: profile.lastName ?? '',
    phoneNumber: profile.phoneNumber ?? '',
    avatarUrl: profile.avatarUrl ?? '',
    bio: profile.bio ?? '',
  };
}

/**
 * Builds the PUT / POST /profile payload.
 * Sends empty strings ("") rather than null for cleared text fields so FastAPI's
 * partial-update handler persists deletions instead of ignoring null keys.
 */
export function buildProfileUpdatePayload(
  form: ProfileFormState,
  preferences: Record<string, unknown> | null = null,
): UserProfileUpdatePayload {
  return {
    first_name: form.firstName.trim(),
    last_name: form.lastName.trim(),
    phone_number: form.phoneNumber.trim(),
    bio: form.bio.trim(),
    avatar_url: form.avatarUrl.trim(),
    preferences,
  };
}

export function isProfileFormDirty(
  form: ProfileFormState,
  initialForm: ProfileFormState,
  profileMissing: boolean,
): boolean {
  return (
    profileMissing ||
    form.firstName !== initialForm.firstName ||
    form.lastName !== initialForm.lastName ||
    form.phoneNumber !== initialForm.phoneNumber ||
    form.avatarUrl !== initialForm.avatarUrl ||
    form.bio !== initialForm.bio
  );
}

export function formatRoleLabel(role?: string): string {
  if (!role || !role.trim()) return 'User';
  const cleaned = role
    .replace(/_ROLE$/i, '')
    .replace(/[_-]+/g, ' ')
    .trim()
    .toLowerCase();
  if (!cleaned) return 'User';
  return cleaned.replace(/\b\w/g, (ch) => ch.toUpperCase());
}

/**
 * Returns a clean username for display, omitting it when it duplicates the user's email.
 */
export function getDisplayUsername(
  username?: string | null,
  email?: string | null,
): string | null {
  const trimmedUsername = username?.trim() ?? '';
  if (!trimmedUsername) return null;
  const trimmedEmail = email?.trim() ?? '';
  if (trimmedEmail && trimmedUsername.toLowerCase() === trimmedEmail.toLowerCase()) {
    return null;
  }
  return trimmedUsername;
}

export function formatMemberDate(iso?: string, locale = 'en'): string | null {
  if (!iso) return null;
  const ms = Date.parse(iso);
  if (Number.isNaN(ms)) return null;
  try {
    return new Intl.DateTimeFormat(locale === 'km' ? 'km-KH' : 'en-US', {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
    }).format(new Date(ms));
  } catch {
    return new Date(ms).toLocaleDateString();
  }
}
