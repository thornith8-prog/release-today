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

export const PROFILE_PHOTO_MAX_BYTES = 5 * 1024 * 1024; // 5 MB
export const PROFILE_PHOTO_ALLOWED_MIME_TYPES = [
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/gif',
] as const;
export const PROFILE_PHOTO_ACCEPT = PROFILE_PHOTO_ALLOWED_MIME_TYPES.join(',');

const ALLOWED_PHOTO_EXTENSIONS = new Set(['jpg', 'jpeg', 'png', 'webp', 'gif']);

export type ProfilePhotoValidationError =
  | 'profile_photo_empty'
  | 'profile_photo_too_large'
  | 'profile_photo_invalid_type';

export interface ProfilePhotoFileLike {
  name?: string;
  type?: string;
  size: number;
}

export function validateProfilePhotoFile(
  file: ProfilePhotoFileLike,
): { ok: true } | { ok: false; errorKey: ProfilePhotoValidationError } {
  if (!Number.isFinite(file.size) || file.size <= 0) {
    return { ok: false, errorKey: 'profile_photo_empty' };
  }
  if (file.size > PROFILE_PHOTO_MAX_BYTES) {
    return { ok: false, errorKey: 'profile_photo_too_large' };
  }
  const mime = (file.type ?? '').trim().toLowerCase();
  if (mime) {
    const normalizedMime = mime === 'image/jpg' ? 'image/jpeg' : mime;
    if (
      (PROFILE_PHOTO_ALLOWED_MIME_TYPES as readonly string[]).includes(normalizedMime)
    ) {
      return { ok: true };
    }
    return { ok: false, errorKey: 'profile_photo_invalid_type' };
  }

  const name = (file.name ?? '').trim().toLowerCase();
  const ext = name.includes('.') ? name.split('.').pop() ?? '' : '';
  if (ALLOWED_PHOTO_EXTENSIONS.has(ext)) {
    return { ok: true };
  }
  return { ok: false, errorKey: 'profile_photo_invalid_type' };
}

export function formatPhotoFileSize(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  if (bytes < 1024) return `${Math.round(bytes)} B`;
  if (bytes < 1024 * 1024) return `${Math.max(1, Math.round(bytes / 1024))} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

/**
 * Builds the JSON PUT / POST /profile payload.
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

/**
 * Builds a multipart/form-data payload compatible with both PUT /profile and POST /profile.
 * When `photoFile` is supplied, appends `photo` and omits `avatar_url` so the backend's
 * uploaded photo URL is persisted cleanly without conflict.
 */
export function buildProfileMultipartFormData(
  form: ProfileFormState,
  preferences: Record<string, unknown> | null = null,
  photoFile: File | Blob | null = null,
  photoFilename?: string,
): FormData {
  const formData = new FormData();
  formData.append('first_name', form.firstName.trim());
  formData.append('last_name', form.lastName.trim());
  formData.append('phone_number', form.phoneNumber.trim());
  formData.append('bio', form.bio.trim());

  if (photoFile) {
    const resolvedName =
      photoFilename?.trim() ||
      (typeof File !== 'undefined' && photoFile instanceof File && photoFile.name.trim()) ||
      'profile-photo.jpg';
    formData.append('photo', photoFile, resolvedName);
  } else {
    formData.append('avatar_url', form.avatarUrl.trim());
  }

  if (preferences !== null && preferences !== undefined) {
    formData.append('preferences', JSON.stringify(preferences));
  }

  return formData;
}

export function isProfileFormDirty(
  form: ProfileFormState,
  initialForm: ProfileFormState,
  profileMissing: boolean,
  hasSelectedPhoto = false,
): boolean {
  return (
    profileMissing ||
    hasSelectedPhoto ||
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
