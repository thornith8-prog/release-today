import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  AlertTriangle,
  Calendar,
  Camera,
  CheckCircle2,
  ChevronRight,
  Image as ImageIcon,
  Loader2,
  Mail,
  Phone,
  RefreshCw,
  Save,
  Shield,
  SlidersHorizontal,
  Trash2,
  Upload,
  User,
  X,
} from 'lucide-react';
import { AuthStorage } from '../core/storage';
import { useApp } from '../context/AppContext';
import { ApiException, ProfileRepository } from '../services/repositories';
import {
  toSafeHttpUrl,
  type UserProfile,
} from '../types/models';
import {
  buildProfileMultipartFormData,
  EMPTY_PROFILE_FORM,
  formatMemberDate,
  formatPhotoFileSize,
  formatRoleLabel,
  formFromProfile,
  getDisplayUsername,
  isProfileFormDirty,
  PROFILE_PHOTO_ACCEPT,
  validateProfilePhotoFile,
  type ProfileFormState,
} from '../utils/profileUtils';
import { SignOutIcon } from './SidebarIcons';

export function ProfileDialog() {
  const navigate = useNavigate();
  const {
    user,
    userProfile,
    profileLoading,
    profileMissing: contextProfileMissing,
    profileError,
    refreshUserProfile,
    language,
    profileDialogOpen,
    closeProfileDialog,
    syncUserProfile,
    logout,
    deleteAccount,
    showToast,
    onlineRecoveryCount,
    adsConfig,
    updateUserAdPreference,
    t,
  } = useApp();

  const [profile, setProfile] = useState<UserProfile | null>(null);
  const [profileMissing, setProfileMissing] = useState(false);
  const [form, setForm] = useState<ProfileFormState>(EMPTY_PROFILE_FORM);
  const [initialForm, setInitialForm] = useState<ProfileFormState>(EMPTY_PROFILE_FORM);
  const [saving, setSaving] = useState(false);
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [avatarError, setAvatarError] = useState(false);
  const [selectedPhoto, setSelectedPhoto] = useState<File | null>(null);
  const [photoPreviewUrl, setPhotoPreviewUrl] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<{ avatarUrl?: string; photo?: string }>({});
  const [updatingAdsPref, setUpdatingAdsPref] = useState(false);
  const [confirmingDelete, setConfirmingDelete] = useState(false);
  const [deleting, setDeleting] = useState(false);

  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const wasOpenRef = useRef(false);
  const isDirtyRef = useRef(false);

  const buildSeededForm = useCallback((): ProfileFormState => {
    const stored = AuthStorage.user;
    return {
      firstName: stored?.firstName ?? '',
      lastName: stored?.lastName ?? '',
      phoneNumber: '',
      avatarUrl: stored?.avatarUrl ?? user?.avatarUrl ?? '',
      bio: '',
    };
  }, [user?.avatarUrl]);

  useEffect(() => {
    if (!selectedPhoto) {
      setPhotoPreviewUrl(null);
      return;
    }
    const objectUrl = URL.createObjectURL(selectedPhoto);
    setPhotoPreviewUrl(objectUrl);
    return () => {
      URL.revokeObjectURL(objectUrl);
    };
  }, [selectedPhoto]);

  const clearSelectedPhoto = useCallback(() => {
    setSelectedPhoto(null);
    setFieldErrors((prev) => ({ ...prev, photo: undefined }));
    if (fileInputRef.current) {
      fileInputRef.current.value = '';
    }
  }, []);

  const hasUser = user !== null;

  // Hydrate immediately when dialog opens, then revalidate silently in the background
  useEffect(() => {
    if (profileDialogOpen && hasUser && !wasOpenRef.current) {
      wasOpenRef.current = true;
      setSubmitError(null);
      setFieldErrors({});
      setAvatarError(false);
      clearSelectedPhoto();

      if (userProfile) {
        const nextForm = formFromProfile(userProfile);
        setProfile(userProfile);
        setProfileMissing(false);
        setForm(nextForm);
        setInitialForm(nextForm);
      } else if (contextProfileMissing) {
        setProfile(null);
        setProfileMissing(true);
        setForm(EMPTY_PROFILE_FORM);
        setInitialForm(EMPTY_PROFILE_FORM);
      } else {
        const seeded = buildSeededForm();
        setProfile(null);
        setProfileMissing(false);
        setForm(seeded);
        setInitialForm(seeded);
      }

      void refreshUserProfile({ force: true, expectedUserId: user?.userId });
    } else if (!profileDialogOpen && wasOpenRef.current) {
      wasOpenRef.current = false;
      setSaving(false);
      setDeleting(false);
      setConfirmingDelete(false);
      setSubmitError(null);
      setFieldErrors({});
      clearSelectedPhoto();
    }
  }, [
    buildSeededForm,
    clearSelectedPhoto,
    contextProfileMissing,
    hasUser,
    profileDialogOpen,
    refreshUserProfile,
    user?.userId,
    userProfile,
  ]);

  // Apply fresh preloaded/revalidated profile data without wiping dirty user edits
  useEffect(() => {
    if (!profileDialogOpen || !hasUser) return;
    if (userProfile) {
      setProfile(userProfile);
      setProfileMissing(false);
      if (!isDirtyRef.current) {
        const nextForm = formFromProfile(userProfile);
        setForm(nextForm);
        setInitialForm(nextForm);
        setAvatarError(false);
      }
    } else if (contextProfileMissing && !isDirtyRef.current) {
      setProfile(null);
      setProfileMissing(true);
      setForm(EMPTY_PROFILE_FORM);
      setInitialForm(EMPTY_PROFILE_FORM);
    }
  }, [contextProfileMissing, hasUser, profileDialogOpen, userProfile]);

  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (profileDialogOpen && hasUser && !profile && !contextProfileMissing && !profileLoading) {
      void refreshUserProfile({ force: true, expectedUserId: user?.userId });
    }
  }, [
    contextProfileMissing,
    hasUser,
    onlineRecoveryCount,
    profile,
    profileDialogOpen,
    profileLoading,
    refreshUserProfile,
    user?.userId,
  ]);

  useEffect(() => {
    if (!profileDialogOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !saving && !deleting) {
        closeProfileDialog();
      }
    };
    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [profileDialogOpen, saving, deleting, closeProfileDialog]);

  if (!profileDialogOpen || !user) return null;

  const busy = saving || deleting;
  const loading = profileLoading && !profile && !profileMissing;
  const loadError = !profile && !profileMissing ? profileError : null;
  const isRefreshing = profileLoading && (Boolean(profile) || profileMissing);

  const isDirty = isProfileFormDirty(
    form,
    initialForm,
    profileMissing,
    selectedPhoto !== null,
  );
  isDirtyRef.current = isDirty;

  const previewAvatarUrl =
    photoPreviewUrl ??
    toSafeHttpUrl(form.avatarUrl) ??
    profile?.avatarUrl ??
    user.avatarUrl ??
    null;
  const fullNamePreview = [form.firstName.trim(), form.lastName.trim()]
    .filter(Boolean)
    .join(' ');
  const displayName = fullNamePreview || user.name;
  const displayEmail = profile?.email || user.email || '';
  const displayUsername = getDisplayUsername(profile?.username, displayEmail);
  const displayRole = formatRoleLabel(profile?.role);
  const memberSince = formatMemberDate(profile?.createdAt, language);
  const avatarInitial = (displayName.trim()[0] ?? 'U').toUpperCase();

  const handlePhotoFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0] ?? null;
    if (!file) return;
    const validation = validateProfilePhotoFile(file);
    if (!validation.ok) {
      setFieldErrors((prev) => ({ ...prev, photo: t(validation.errorKey) }));
      e.target.value = '';
      return;
    }
    setAvatarError(false);
    setFieldErrors((prev) => ({ ...prev, photo: undefined, avatarUrl: undefined }));
    setSelectedPhoto(file);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (busy || loading) return;

    const trimmedAvatar = form.avatarUrl.trim();
    if (!selectedPhoto && trimmedAvatar.length > 0 && !toSafeHttpUrl(trimmedAvatar)) {
      setFieldErrors({ avatarUrl: t('profile_invalid_avatar_url') });
      return;
    }

    if (selectedPhoto) {
      const validation = validateProfilePhotoFile(selectedPhoto);
      if (!validation.ok) {
        setFieldErrors({ photo: t(validation.errorKey) });
        return;
      }
    }

    setFieldErrors({});
    setSubmitError(null);
    setSaving(true);

    const multipartPayload = buildProfileMultipartFormData(
      form,
      profile?.preferences ?? null,
      selectedPhoto,
    );

    try {
      let updated: UserProfile;
      if (profileMissing) {
        updated = await ProfileRepository.create(multipartPayload);
      } else {
        try {
          updated = await ProfileRepository.update(multipartPayload);
        } catch (err) {
          if (err instanceof ApiException && err.statusCode === 404) {
            updated = await ProfileRepository.create(multipartPayload);
          } else {
            throw err;
          }
        }
      }

      setProfile(updated);
      setProfileMissing(false);
      const nextForm = formFromProfile(updated);
      setForm(nextForm);
      setInitialForm(nextForm);
      clearSelectedPhoto();
      setAvatarError(false);
      syncUserProfile(updated);
      showToast(t('profile_updated'));
      closeProfileDialog();
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setSubmitError(msg || t('profile_update_failed'));
    } finally {
      setSaving(false);
    }
  };

  const handleSignOut = () => {
    if (busy) return;
    closeProfileDialog();
    logout();
  };

  const handleDeleteAccount = async () => {
    if (busy) return;
    setSubmitError(null);
    setDeleting(true);
    try {
      await deleteAccount();
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setSubmitError(msg || t('profile_delete_account_failed'));
      setDeleting(false);
    }
  };

  const handleToggleAdsPreference = async () => {
    if (
      busy ||
      !adsConfig ||
      updatingAdsPref ||
      adsConfig.adminAdsDisabled ||
      !adsConfig.globalAdsEnabled
    ) {
      return;
    }
    const nextEnabled = !adsConfig.userAdsEnabled;
    setUpdatingAdsPref(true);
    try {
      await updateUserAdPreference(nextEnabled);
      showToast(t('ads_preference_updated'));
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      showToast(msg || t('ads_preference_update_failed'));
    } finally {
      setUpdatingAdsPref(false);
    }
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget && !busy) {
          closeProfileDialog();
        }
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="profile-dialog-title"
        className="w-full max-w-[520px] max-h-[90vh] overflow-y-auto rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-5 sm:p-7 shadow-2xl"
      >
        <div className="flex items-start justify-between gap-3">
          <div>
            <h2
              id="profile-dialog-title"
              className="text-2xl font-bold tracking-tight text-[var(--color-ink)]"
            >
              {t('profile_title')}
            </h2>
            <div className="mt-1 flex items-center gap-2 text-sm text-[var(--color-muted)]">
              <span>{t('profile_subtitle')}</span>
              {isRefreshing && (
                <Loader2
                  className="h-3.5 w-3.5 shrink-0 animate-spin text-[var(--color-muted)]"
                  aria-label={t('profile_loading')}
                />
              )}
            </div>
          </div>
          <button
            type="button"
            title={t('close')}
            aria-label={t('close')}
            disabled={busy}
            onClick={closeProfileDialog}
            className="rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Account identity summary */}
        <div className="mt-5 flex items-center gap-3.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)]/70 p-3.5">
          <button
            type="button"
            disabled={loading || busy || Boolean(loadError)}
            onClick={() => fileInputRef.current?.click()}
            title={selectedPhoto ? t('profile_photo_change') : t('profile_photo_upload')}
            aria-label={selectedPhoto ? t('profile_photo_change') : t('profile_photo_upload')}
            className="group relative flex h-14 w-14 shrink-0 items-center justify-center rounded-full bg-[var(--color-avatar)] text-xl font-semibold text-white cursor-pointer disabled:cursor-default"
          >
            <span className="flex h-full w-full items-center justify-center overflow-hidden rounded-full">
              {previewAvatarUrl && !avatarError ? (
                <img
                  src={previewAvatarUrl}
                  alt={displayName}
                  referrerPolicy="no-referrer"
                  onError={() => setAvatarError(true)}
                  className="h-full w-full object-cover"
                />
              ) : (
                <span>{avatarInitial}</span>
              )}
            </span>
            {!loading && !loadError && (
              <span className="absolute -bottom-0.5 -right-0.5 flex h-6 w-6 items-center justify-center rounded-full border-2 border-[var(--color-surface)] bg-[var(--color-ink)] text-[var(--color-surface)] shadow-sm transition-transform group-hover:scale-105">
                <Camera className="h-3 w-3" />
              </span>
            )}
          </button>
          <div className="min-w-0 flex-1">
            <div className="flex flex-wrap items-center gap-2">
              <span className="truncate text-base font-semibold text-[var(--color-ink)]">
                {displayName}
              </span>
              {(profile?.isVerified ?? user.isVerified) && (
                <span className="inline-flex items-center gap-1 rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] px-2 py-0.5 text-[11px] font-medium text-[var(--color-badge)]">
                  <CheckCircle2 className="h-3 w-3 shrink-0" />
                  <span>{t('verified_account')}</span>
                </span>
              )}
            </div>
            {displayEmail && (
              <div className="mt-0.5 flex items-center gap-1.5 truncate text-xs text-[var(--color-muted)]">
                <Mail className="h-3.5 w-3.5 shrink-0" />
                <span className="truncate">{displayEmail}</span>
              </div>
            )}
            <div className="mt-1.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-[11px] text-[var(--color-muted)]">
              {displayUsername && (
                <span className="inline-flex items-center gap-1">
                  <User className="h-3 w-3 shrink-0" />
                  <span>@{displayUsername}</span>
                </span>
              )}
              <span className="inline-flex items-center gap-1">
                <Shield className="h-3 w-3 shrink-0" />
                <span>{displayRole}</span>
              </span>
              {memberSince && (
                <span className="inline-flex items-center gap-1">
                  <Calendar className="h-3 w-3 shrink-0" />
                  <span>
                    {t('profile_member_since')}: {memberSince}
                  </span>
                </span>
              )}
            </div>
          </div>
        </div>

        {loading ? (
          <div className="mt-6 flex flex-col items-center justify-center gap-3 py-10 text-sm text-[var(--color-muted)]">
            <Loader2 className="h-6 w-6 animate-spin text-[var(--color-ink)]" />
            <span>{t('profile_loading')}</span>
          </div>
        ) : loadError ? (
          <div className="mt-5 space-y-4">
            <div
              className="rounded-xl border p-3.5 text-sm"
              style={{
                backgroundColor: 'color-mix(in srgb, var(--color-danger) 8%, transparent)',
                borderColor: 'color-mix(in srgb, var(--color-danger) 35%, transparent)',
                color: 'var(--color-danger)',
              }}
            >
              {loadError}
            </div>
            <div className="flex items-center justify-between gap-3 pt-1">
              <button
                type="button"
                onClick={handleSignOut}
                className="inline-flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-medium text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer"
              >
                <SignOutIcon className="h-4 w-4" />
                <span>{t('sign_out')}</span>
              </button>
              <button
                type="button"
                onClick={() => void refreshUserProfile({ force: true, expectedUserId: user?.userId })}
                className="inline-flex items-center gap-2 rounded-full bg-[var(--color-ink)] px-5 py-2.5 text-sm font-semibold text-[var(--color-surface)] hover:opacity-90 cursor-pointer"
              >
                <RefreshCw className="h-4 w-4" />
                <span>{t('retry')}</span>
              </button>
            </div>
          </div>
        ) : (
          <form onSubmit={handleSubmit} className="mt-5 flex flex-col">
            {submitError && (
              <div
                className="mb-4 rounded-lg border p-3 text-[13px]"
                style={{
                  backgroundColor: 'color-mix(in srgb, var(--color-danger) 8%, transparent)',
                  borderColor: 'color-mix(in srgb, var(--color-danger) 35%, transparent)',
                  color: 'var(--color-danger)',
                }}
              >
                {submitError}
              </div>
            )}

            <div className="space-y-3.5">
              <div className="grid grid-cols-1 gap-3.5 sm:grid-cols-2">
                <div>
                  <label
                    htmlFor="profile-first-name"
                    className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
                  >
                    {t('profile_first_name')}
                  </label>
                  <div className="relative">
                    <User className="pointer-events-none absolute left-3.5 top-1/2 h-[17px] w-[17px] -translate-y-1/2 text-[var(--color-muted)]" />
                    <input
                      id="profile-first-name"
                      type="text"
                      maxLength={100}
                      disabled={busy}
                      value={form.firstName}
                      onChange={(e) =>
                        setForm((prev) => ({ ...prev, firstName: e.target.value }))
                      }
                      placeholder={t('profile_first_name_hint')}
                      className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-2.5 pl-10 pr-3.5 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                    />
                  </div>
                </div>

                <div>
                  <label
                    htmlFor="profile-last-name"
                    className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
                  >
                    {t('profile_last_name')}
                  </label>
                  <div className="relative">
                    <User className="pointer-events-none absolute left-3.5 top-1/2 h-[17px] w-[17px] -translate-y-1/2 text-[var(--color-muted)]" />
                    <input
                      id="profile-last-name"
                      type="text"
                      maxLength={100}
                      disabled={busy}
                      value={form.lastName}
                      onChange={(e) =>
                        setForm((prev) => ({ ...prev, lastName: e.target.value }))
                      }
                      placeholder={t('profile_last_name_hint')}
                      className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-2.5 pl-10 pr-3.5 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                    />
                  </div>
                </div>
              </div>

              <div>
                <label
                  htmlFor="profile-phone"
                  className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
                >
                  {t('profile_phone')}
                </label>
                <div className="relative">
                  <Phone className="pointer-events-none absolute left-3.5 top-1/2 h-[17px] w-[17px] -translate-y-1/2 text-[var(--color-muted)]" />
                  <input
                    id="profile-phone"
                    type="tel"
                    maxLength={50}
                    disabled={busy}
                    value={form.phoneNumber}
                    onChange={(e) =>
                      setForm((prev) => ({ ...prev, phoneNumber: e.target.value }))
                    }
                    placeholder={t('profile_phone_hint')}
                    className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-2.5 pl-10 pr-3.5 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                  />
                </div>
              </div>

              <div>
                <div className="mb-1.5 flex items-center justify-between gap-2">
                  <span className="block text-xs font-medium text-[var(--color-muted)]">
                    {t('profile_photo_label')}
                  </span>
                  <span className="text-[11px] text-[var(--color-muted)]">
                    {t('profile_photo_formats')}
                  </span>
                </div>
                <input
                  ref={fileInputRef}
                  id="profile-photo-input"
                  type="file"
                  accept={PROFILE_PHOTO_ACCEPT}
                  disabled={busy}
                  onChange={handlePhotoFileChange}
                  className="hidden"
                />
                <div className="flex flex-wrap items-center gap-2 rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] px-3 py-2">
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() => fileInputRef.current?.click()}
                    className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] px-3 py-1.5 text-xs font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
                  >
                    <Upload className="h-3.5 w-3.5" />
                    <span>
                      {selectedPhoto ? t('profile_photo_change') : t('profile_photo_upload')}
                    </span>
                  </button>

                  {selectedPhoto ? (
                    <div className="flex min-w-0 flex-1 items-center justify-between gap-2">
                      <span className="truncate text-xs text-[var(--color-ink)]">
                        {selectedPhoto.name}{' '}
                        <span className="text-[var(--color-muted)]">
                          ({formatPhotoFileSize(selectedPhoto.size)})
                        </span>
                      </span>
                      <button
                        type="button"
                        disabled={busy}
                        onClick={clearSelectedPhoto}
                        aria-label={t('profile_photo_remove')}
                        title={t('profile_photo_remove')}
                        className="inline-flex shrink-0 items-center gap-1 rounded-md px-2 py-1 text-xs font-medium text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer disabled:opacity-50"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                        <span>{t('profile_photo_remove')}</span>
                      </button>
                    </div>
                  ) : (
                    <span className="truncate text-xs text-[var(--color-muted)]">
                      {t('profile_photo_formats')}
                    </span>
                  )}
                </div>
                {fieldErrors.photo && (
                  <p className="mt-1 text-xs text-[var(--color-danger)]">
                    {fieldErrors.photo}
                  </p>
                )}
              </div>

              <div>
                <label
                  htmlFor="profile-avatar-url"
                  className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
                >
                  {t('profile_avatar_url')}
                </label>
                <div className="relative">
                  <ImageIcon className="pointer-events-none absolute left-3.5 top-1/2 h-[17px] w-[17px] -translate-y-1/2 text-[var(--color-muted)]" />
                  <input
                    id="profile-avatar-url"
                    type="text"
                    inputMode="url"
                    maxLength={500}
                    disabled={busy}
                    value={form.avatarUrl}
                    onChange={(e) => {
                      if (selectedPhoto) {
                        clearSelectedPhoto();
                      }
                      setAvatarError(false);
                      setFieldErrors((prev) => ({ ...prev, avatarUrl: undefined }));
                      setForm((prev) => ({ ...prev, avatarUrl: e.target.value }));
                    }}
                    placeholder={t('profile_avatar_hint')}
                    className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-2.5 pl-10 pr-9 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                  />
                  {form.avatarUrl.length > 0 && (
                    <button
                      type="button"
                      disabled={busy}
                      aria-label={t('close')}
                      onClick={() => {
                        setAvatarError(false);
                        setFieldErrors((prev) => ({ ...prev, avatarUrl: undefined }));
                        setForm((prev) => ({ ...prev, avatarUrl: '' }));
                      }}
                      className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded-full p-1 text-[var(--color-muted)] hover:bg-[var(--color-line)]/60 hover:text-[var(--color-ink)] cursor-pointer"
                    >
                      <X className="h-3.5 w-3.5" />
                    </button>
                  )}
                </div>
                {fieldErrors.avatarUrl && (
                  <p className="mt-1 text-xs text-[var(--color-danger)]">
                    {fieldErrors.avatarUrl}
                  </p>
                )}
              </div>

              <div>
                <div className="mb-1 flex items-center justify-between">
                  <label
                    htmlFor="profile-bio"
                    className="block text-xs font-medium text-[var(--color-muted)]"
                  >
                    {t('profile_bio')}
                  </label>
                  <span className="text-[11px] tabular-nums text-[var(--color-muted)]">
                    {form.bio.length}/1000
                  </span>
                </div>
                <textarea
                  id="profile-bio"
                  rows={3}
                  maxLength={1000}
                  disabled={busy}
                  value={form.bio}
                  onChange={(e) =>
                    setForm((prev) => ({ ...prev, bio: e.target.value }))
                  }
                  placeholder={t('profile_bio_hint')}
                  className="w-full resize-none rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] p-3 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                />
              </div>

              {adsConfig && (
                <div className="flex items-center justify-between gap-4 border-t border-[var(--color-line)] pt-3.5">
                  <div className="min-w-0 flex-1">
                    <span className="block text-xs font-medium text-[var(--color-ink)]">
                      {t('ads_preference_label')}
                    </span>
                    <span className="mt-0.5 block text-xs text-[var(--color-muted)]">
                      {adsConfig.adminAdsDisabled
                        ? t('ads_disabled_by_admin')
                        : !adsConfig.globalAdsEnabled
                          ? t('ads_disabled_globally')
                          : t('ads_preference_desc')}
                    </span>
                  </div>
                  <button
                    type="button"
                    role="switch"
                    aria-checked={adsConfig.userAdsEnabled && !adsConfig.adminAdsDisabled && adsConfig.globalAdsEnabled}
                    aria-label={t('ads_preference_label')}
                    disabled={
                      busy ||
                      updatingAdsPref ||
                      adsConfig.adminAdsDisabled ||
                      !adsConfig.globalAdsEnabled
                    }
                    onClick={() => void handleToggleAdsPreference()}
                    className={`relative inline-flex h-6 w-11 shrink-0 items-center rounded-full transition-colors duration-150 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--color-accent)] cursor-pointer disabled:cursor-not-allowed disabled:opacity-50 ${
                      adsConfig.userAdsEnabled && !adsConfig.adminAdsDisabled && adsConfig.globalAdsEnabled
                        ? 'bg-[var(--color-ink)]'
                        : 'bg-[var(--color-line)]'
                    }`}
                  >
                    <span
                      className={`inline-block h-4 w-4 rounded-full bg-[var(--color-surface)] shadow-sm transition-transform duration-150 ${
                        adsConfig.userAdsEnabled && !adsConfig.adminAdsDisabled && adsConfig.globalAdsEnabled
                          ? 'translate-x-6'
                          : 'translate-x-1'
                      }`}
                    />
                  </button>
                </div>
              )}

              <div className="border-t border-[var(--color-line)] pt-3.5">
                <button
                  type="button"
                  data-testid="profile-open-memory-btn"
                  disabled={busy}
                  onClick={() => {
                    closeProfileDialog();
                    navigate('/memory');
                  }}
                  className="flex w-full items-center justify-between gap-3 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)]/70 px-3.5 py-2.5 text-left transition-colors hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
                >
                  <div className="flex min-w-0 items-center gap-2.5">
                    <SlidersHorizontal className="h-4 w-4 shrink-0 text-[var(--color-muted)]" />
                    <div className="min-w-0">
                      <span className="block truncate text-xs font-semibold text-[var(--color-ink)]">
                        {t('profile_manage_memory')}
                      </span>
                      <span className="mt-0.5 block truncate text-[11px] text-[var(--color-muted)]">
                        {t('profile_manage_memory_desc')}
                      </span>
                    </div>
                  </div>
                  <ChevronRight className="h-4 w-4 shrink-0 text-[var(--color-muted)]" />
                </button>
              </div>

              {/* Delete account (DELETE /auth/account) */}
              <div className="border-t border-[var(--color-line)] pt-3.5">
                {!confirmingDelete ? (
                  <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-[var(--color-line)] bg-[var(--color-field)]/50 px-3.5 py-2.5">
                    <div className="min-w-0 flex-1">
                      <span className="block text-xs font-semibold text-[var(--color-danger)]">
                        {t('profile_delete_account')}
                      </span>
                      <span className="mt-0.5 block text-[11px] text-[var(--color-muted)]">
                        {t('profile_delete_account_desc')}
                      </span>
                    </div>
                    <button
                      type="button"
                      data-testid="profile-delete-account-btn"
                      disabled={busy}
                      onClick={() => {
                        setSubmitError(null);
                        setConfirmingDelete(true);
                      }}
                      className="inline-flex shrink-0 items-center gap-1.5 rounded-lg border border-[var(--color-danger)]/40 px-3 py-1.5 text-xs font-semibold text-[var(--color-danger)] transition-colors hover:bg-[var(--color-danger)]/10 cursor-pointer disabled:opacity-50"
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                      <span>{t('profile_delete_account')}</span>
                    </button>
                  </div>
                ) : (
                  <div
                    role="alertdialog"
                    aria-labelledby="profile-delete-confirm-title"
                    className="rounded-xl border p-3.5"
                    style={{
                      backgroundColor: 'color-mix(in srgb, var(--color-danger) 7%, transparent)',
                      borderColor: 'color-mix(in srgb, var(--color-danger) 38%, transparent)',
                    }}
                  >
                    <div className="flex items-start gap-2.5">
                      <AlertTriangle
                        className="mt-0.5 h-4 w-4 shrink-0"
                        style={{ color: 'var(--color-danger)' }}
                      />
                      <div className="min-w-0 flex-1">
                        <h3
                          id="profile-delete-confirm-title"
                          className="text-xs font-semibold"
                          style={{ color: 'var(--color-danger)' }}
                        >
                          {t('profile_delete_account_confirm_title')}
                        </h3>
                        <p className="mt-1 text-[11px] leading-relaxed text-[var(--color-muted)]">
                          {t('profile_delete_account_confirm_desc')}
                        </p>
                        <div className="mt-3 flex flex-wrap items-center justify-end gap-2">
                          <button
                            type="button"
                            disabled={deleting}
                            onClick={() => setConfirmingDelete(false)}
                            className="rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 py-1.5 text-xs font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
                          >
                            {t('cancel')}
                          </button>
                          <button
                            type="button"
                            data-testid="profile-delete-account-confirm-btn"
                            disabled={deleting}
                            onClick={() => void handleDeleteAccount()}
                            className="inline-flex items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-semibold text-white transition-opacity hover:opacity-90 cursor-pointer disabled:opacity-60"
                            style={{ backgroundColor: 'var(--color-danger)' }}
                          >
                            {deleting ? (
                              <>
                                <Loader2 className="h-3.5 w-3.5 animate-spin" />
                                <span>{t('profile_deleting_account')}</span>
                              </>
                            ) : (
                              <>
                                <Trash2 className="h-3.5 w-3.5" />
                                <span>{t('profile_delete_account_confirm_btn')}</span>
                              </>
                            )}
                          </button>
                        </div>
                      </div>
                    </div>
                  </div>
                )}
              </div>
            </div>

            <div className="mt-6 flex flex-wrap items-center justify-between gap-3 border-t border-[var(--color-line)] pt-4">
              <button
                type="button"
                disabled={busy}
                onClick={handleSignOut}
                className="inline-flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-medium text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer disabled:opacity-50"
              >
                <SignOutIcon className="h-[18px] w-[18px]" />
                <span>{t('sign_out')}</span>
              </button>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  disabled={busy}
                  onClick={closeProfileDialog}
                  className="rounded-full px-4 py-2 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
                >
                  {t('cancel')}
                </button>
                <button
                  type="submit"
                  disabled={busy || !isDirty}
                  className="inline-flex h-10 items-center justify-center gap-2 rounded-full bg-[var(--color-ink)] px-5 text-sm font-semibold text-[var(--color-surface)] transition-opacity hover:opacity-90 cursor-pointer disabled:cursor-not-allowed disabled:opacity-45"
                >
                  {saving ? (
                    <>
                      <Loader2 className="h-4 w-4 animate-spin" />
                      <span>{t('profile_saving')}</span>
                    </>
                  ) : (
                    <>
                      <Save className="h-4 w-4" />
                      <span>{t('profile_save')}</span>
                    </>
                  )}
                </button>
              </div>
            </div>
          </form>
        )}
      </div>
    </div>
  );
}
