import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/storage.dart';
import '../core/translations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/file_bytes_reader.dart';
import '../utils/profile_utils.dart';
import '../widgets/editorial_icons.dart';

class ProfileDialogOverlay extends StatefulWidget {
  const ProfileDialogOverlay({super.key});

  @override
  State<ProfileDialogOverlay> createState() => _ProfileDialogOverlayState();
}

class _ProfileDialogOverlayState extends State<ProfileDialogOverlay> {
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _avatarCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  UserProfile? _profile;
  UserAdPreference? _adPref;
  bool _profileMissing = false;
  bool _loading = false;
  bool _refreshing = false;
  bool _saving = false;
  bool _deleting = false;
  bool _confirmingDelete = false;
  bool _updatingAds = false;
  String? _loadError;
  String? _error;
  String? _photoError;
  ProfilePhotoSelection? _selectedPhoto;

  bool get _busy => _saving || _deleting;

  @override
  void initState() {
    super.initState();
    final state = context.appStateRead;
    final cachedProfile = state.userProfile;
    if (cachedProfile != null) {
      _profile = cachedProfile;
      _profileMissing = false;
      _applyForm(formFromProfile(cachedProfile));
      _loading = false;
    } else if (state.profileMissing) {
      _profile = null;
      _profileMissing = true;
      _loading = false;
    } else {
      final summary = AuthStorage.userSummary;
      if (summary != null) {
        _firstNameCtrl.text = summary.firstName ?? '';
        _lastNameCtrl.text = summary.lastName ?? '';
        _avatarCtrl.text = summary.avatarUrl ?? '';
      }
      _loading = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadProfile(isRetry: false);
      }
    });
  }

  void _applyForm(ProfileFormState form) {
    _firstNameCtrl.text = form.firstName;
    _lastNameCtrl.text = form.lastName;
    _phoneCtrl.text = form.phoneNumber;
    _avatarCtrl.text = form.avatarUrl;
    _bioCtrl.text = form.bio;
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    _avatarCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  ProfileFormState get _currentForm => ProfileFormState(
        firstName: _firstNameCtrl.text,
        lastName: _lastNameCtrl.text,
        phoneNumber: _phoneCtrl.text,
        avatarUrl: _avatarCtrl.text,
        bio: _bioCtrl.text,
      );

  bool get _isDirty => isProfileFormDirty(
        _currentForm,
        _profile,
        profileMissing: _profileMissing,
        hasSelectedPhoto: _selectedPhoto != null,
      );

  Future<void> _loadProfile({bool isRetry = true}) async {
    final state = context.appStateRead;
    final hasDisplayedData = _profile != null || _profileMissing;
    setState(() {
      if (isRetry || !hasDisplayedData) {
        _loading = !hasDisplayedData;
        _loadError = null;
        _error = null;
        _photoError = null;
        if (isRetry) {
          _selectedPhoto = null;
        }
      }
      _refreshing = hasDisplayedData;
    });

    final adPrefFuture = AdsRepository.getPreference()
        .then<UserAdPreference?>((v) => v)
        .catchError((_) => null);

    final refreshed = await state.refreshUserProfile(
      force: true,
      expectedUserId: state.user?.userId,
    );
    final adPref = await adPrefFuture;
    if (!mounted) return;

    if (refreshed != null) {
      final keepUserEdits = hasDisplayedData && _isDirty;
      if (!keepUserEdits) {
        _applyForm(formFromProfile(refreshed));
      }
      setState(() {
        _profile = refreshed;
        _adPref = adPref ?? _adPref;
        _profileMissing = false;
        _loadError = null;
        _loading = false;
        _refreshing = false;
      });
    } else if (state.profileMissing) {
      if (!hasDisplayedData || !_isDirty) {
        _firstNameCtrl.clear();
        _lastNameCtrl.clear();
        _phoneCtrl.clear();
        _avatarCtrl.clear();
        _bioCtrl.clear();
      }
      setState(() {
        _profile = null;
        _adPref = adPref ?? _adPref;
        _profileMissing = true;
        _loadError = null;
        _error = null;
        _loading = false;
        _refreshing = false;
      });
    } else {
      // Keep showing cached profile if silent background refresh fails
      setState(() {
        _adPref = adPref ?? _adPref;
        if (_profile == null && !_profileMissing) {
          _loadError = state.profileError ?? state.t('profile_load_failed');
        }
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<Uint8List?> _readPickedFileBytes(PlatformFile file) async {
    if (file.bytes != null && file.bytes!.isNotEmpty) {
      return file.bytes;
    }
    if (file.readStream != null) {
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.readStream!) {
        builder.add(chunk);
        if (builder.length > profilePhotoMaxBytes + 1) {
          break;
        }
      }
      final collected = builder.takeBytes();
      if (collected.isNotEmpty) return collected;
    }
    if (!kIsWeb && file.path != null && file.path!.trim().isNotEmpty) {
      return readFileBytesFromPath(file.path!);
    }
    return null;
  }

  Future<void> _pickProfilePhoto() async {
    if (_busy || _loading || _loadError != null) return;
    final state = context.appStateRead;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: profilePhotoAllowedExtensions,
        withData: true,
      );
      if (!mounted || picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;
      final filename =
          file.name.trim().isNotEmpty ? file.name.trim() : 'profile-photo.jpg';
      if (file.size > profilePhotoMaxBytes) {
        setState(() => _photoError = state.t('profile_photo_too_large'));
        return;
      }
      final bytes = await _readPickedFileBytes(file);
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _photoError = state.t('profile_photo_empty'));
        return;
      }
      final validationError = validateProfilePhoto(
        filename: filename,
        byteLength: bytes.length,
      );
      if (validationError != null) {
        setState(() => _photoError = state.t(validationError));
        return;
      }
      final mimeType = detectProfilePhotoMimeType(filename) ?? 'image/jpeg';
      setState(() {
        _selectedPhoto = ProfilePhotoSelection(
          bytes: bytes,
          filename: filename,
          mimeType: mimeType,
        );
        _photoError = null;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _photoError = state.t('profile_photo_invalid_type'));
    }
  }

  void _clearSelectedPhoto() {
    setState(() {
      _selectedPhoto = null;
      _photoError = null;
    });
  }

  Future<void> _saveProfile() async {
    final state = context.appStateRead;
    final avatarRaw = _avatarCtrl.text.trim();
    if (_selectedPhoto == null &&
        avatarRaw.isNotEmpty &&
        toSafeHttpUrl(avatarRaw) == null) {
      setState(() => _error = state.t('profile_invalid_avatar_url'));
      return;
    }

    if (_selectedPhoto != null) {
      final validationError = validateProfilePhoto(
        filename: _selectedPhoto!.filename,
        byteLength: _selectedPhoto!.bytes.length,
        mimeType: _selectedPhoto!.mimeType,
      );
      if (validationError != null) {
        setState(() => _photoError = state.t(validationError));
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
      _photoError = null;
    });
    try {
      final payload = buildProfileUpdatePayload(
        _currentForm,
        preferences: _profile?.preferences,
      );
      UserProfile updated;
      if (_profileMissing) {
        updated = await ProfileRepository.create(
          payload,
          photo: _selectedPhoto,
          preferences: _profile?.preferences,
        );
      } else {
        try {
          updated = await ProfileRepository.update(
            payload,
            photo: _selectedPhoto,
            preferences: _profile?.preferences,
          );
        } on ApiException catch (e) {
          if (e.statusCode == 404) {
            updated = await ProfileRepository.create(
              payload,
              photo: _selectedPhoto,
              preferences: _profile?.preferences,
            );
          } else {
            rethrow;
          }
        }
      }
      if (!mounted) return;
      final nextForm = formFromProfile(updated);
      _firstNameCtrl.text = nextForm.firstName;
      _lastNameCtrl.text = nextForm.lastName;
      _phoneCtrl.text = nextForm.phoneNumber;
      _avatarCtrl.text = nextForm.avatarUrl;
      _bioCtrl.text = nextForm.bio;
      await state.syncUserFromProfile(updated);
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _profileMissing = false;
        _selectedPhoto = null;
      });
      state.showToast(state.t('profile_updated'), type: ToastType.success);
      state.closeProfileDialog();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : state.t('profile_update_failed');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = state.t('profile_update_failed'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleAds(bool nextValue) async {
    if (_busy || _updatingAds) return;
    setState(() => _updatingAds = true);
    final updated = await context.appStateRead.updateAdPreference(nextValue);
    if (!mounted) return;
    setState(() {
      if (updated != null) _adPref = updated;
      _updatingAds = false;
    });
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;
    final state = context.appStateRead;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await state.deleteAccount();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : state.t('profile_delete_account_failed');
        _deleting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = state.t('profile_delete_account_failed');
        _deleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final user = state.user;
    final displayName = getDisplayUsername(
      username: _profile?.username,
      firstName: _firstNameCtrl.text.isNotEmpty
          ? _firstNameCtrl.text
          : _profile?.firstName,
      lastName: _lastNameCtrl.text.isNotEmpty
          ? _lastNameCtrl.text
          : _profile?.lastName,
      email: _profile?.email ?? user?.email,
    );
    final safeAvatar = toSafeHttpUrl(_avatarCtrl.text) ?? _profile?.avatarUrl;
    final dirty = !_loading && _isDirty;

    final adsAdminDisabled = _adPref?.adminAdsDisabled ??
        state.adsConfig?.adminAdsDisabled ??
        false;
    final adsGlobalDisabled = !(_adPref?.globalAdsEnabled ??
        state.adsConfig?.globalAdsEnabled ??
        true);
    final adsUserEnabled =
        _adPref?.userAdsEnabled ?? state.adsConfig?.userAdsEnabled ?? true;

    return Positioned.fill(
      child: Material(
        color: Colors.black.withAlpha(135),
        child: GestureDetector(
          onTap: _busy ? null : state.closeProfileDialog,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520, maxHeight: 700),
                child: Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.t('profile_title'),
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    color: c.ink,
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        state.t('profile_subtitle'),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.muted,
                                        ),
                                      ),
                                    ),
                                    if (_refreshing) ...[
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.8,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _busy ? null : state.closeProfileDialog,
                            tooltip: state.t('close'),
                            icon: Icon(Icons.close_rounded, color: c.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      Flexible(
                        child: _loading
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 44),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: c.accent,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      state.t('profile_loading'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Summary Card
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: c.field,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: c.line),
                                      ),
                                      child: Row(
                                        children: [
                                          _ProfileAvatarPreview(
                                            url: safeAvatar,
                                            previewBytes: _selectedPhoto?.bytes,
                                            name: displayName,
                                            onTap: (_busy || _loadError != null)
                                                ? null
                                                : _pickProfilePhoto,
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        displayName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 15.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: c.ink,
                                                        ),
                                                      ),
                                                    ),
                                                    if (_profile?.isVerified ==
                                                        true) ...[
                                                      const SizedBox(width: 6),
                                                      const Icon(
                                                        Icons.verified_rounded,
                                                        size: 16,
                                                        color: Colors.blue,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                if ((_profile?.email ??
                                                        user?.email ??
                                                        '')
                                                    .isNotEmpty)
                                                  Text(
                                                    _profile?.email ??
                                                        user!.email!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      color: c.muted,
                                                    ),
                                                  ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  children: [
                                                    _Badge(
                                                      label: formatRoleLabel(
                                                        _profile?.role,
                                                      ),
                                                    ),
                                                    if (_profile?.createdAt !=
                                                        null)
                                                      _Badge(
                                                        label:
                                                            '${state.t('profile_member_since')} ${formatMemberDate(_profile!.createdAt, state.language.code)}',
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    if (_loadError != null) ...[
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: c.danger.withAlpha(24),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: c.danger.withAlpha(90),
                                          ),
                                        ),
                                        child: Text(
                                          _loadError!,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: c.danger,
                                          ),
                                        ),
                                      ),
                                    ] else ...[
                                    if (_error != null) ...[
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: c.danger.withAlpha(24),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: c.danger.withAlpha(90),
                                          ),
                                        ),
                                        child: Text(
                                          _error!,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: c.danger,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],

                                    Row(
                                      children: [
                                        Expanded(
                                            child: _LabeledField(
                                              label: state.t('profile_first_name'),
                                              hint: state.t(
                                                'profile_first_name_hint',
                                              ),
                                              controller: _firstNameCtrl,
                                              maxLength: 100,
                                              enabled: !_busy,
                                              onChanged: (_) => setState(() {}),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: _LabeledField(
                                              label: state.t('profile_last_name'),
                                              hint: state.t(
                                                'profile_last_name_hint',
                                              ),
                                              controller: _lastNameCtrl,
                                              maxLength: 100,
                                              enabled: !_busy,
                                              onChanged: (_) => setState(() {}),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      _LabeledField(
                                        label: state.t('profile_phone'),
                                        hint: state.t('profile_phone_hint'),
                                        controller: _phoneCtrl,
                                        keyboardType: TextInputType.phone,
                                        maxLength: 50,
                                        enabled: !_busy,
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    const SizedBox(height: 12),
                                    // Profile photo upload (multipart/form-data)
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                state.t('profile_photo_label'),
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: c.ink,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              state.t('profile_photo_formats'),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.field,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: c.line),
                                          ),
                                          child: Row(
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed:
                                                    _busy ? null : _pickProfilePhoto,
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: c.ink,
                                                  side: BorderSide(color: c.line),
                                                  backgroundColor: c.surface,
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(8),
                                                  ),
                                                ),
                                                icon: const Icon(
                                                  Icons.upload_rounded,
                                                  size: 16,
                                                ),
                                                label: Text(
                                                  _selectedPhoto != null
                                                      ? state.t('profile_photo_change')
                                                      : state.t('profile_photo_upload'),
                                                  style: const TextStyle(fontSize: 12.5),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: _selectedPhoto != null
                                                    ? Text(
                                                        '${_selectedPhoto!.filename} (${formatPhotoFileSize(_selectedPhoto!.bytes.length)})',
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: c.ink,
                                                        ),
                                                      )
                                                    : Text(
                                                        state.t('profile_photo_formats'),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: c.muted,
                                                        ),
                                                      ),
                                              ),
                                              if (_selectedPhoto != null)
                                                IconButton(
                                                  onPressed:
                                                      _busy ? null : _clearSelectedPhoto,
                                                  tooltip: state.t('profile_photo_remove'),
                                                  icon: Icon(
                                                    Icons.delete_outline_rounded,
                                                    size: 18,
                                                    color: c.danger,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (_photoError != null) ...[
                                          const SizedBox(height: 5),
                                          Text(
                                            _photoError!,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: c.danger,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                      _LabeledField(
                                        label: state.t('profile_avatar_url'),
                                        hint: state.t('profile_avatar_hint'),
                                        controller: _avatarCtrl,
                                        keyboardType: TextInputType.url,
                                        maxLength: 500,
                                        enabled: !_busy,
                                        suffixIcon: _avatarCtrl.text.isNotEmpty
                                            ? IconButton(
                                                tooltip: state.t('close'),
                                                onPressed: _busy
                                                    ? null
                                                    : () {
                                                        _avatarCtrl.clear();
                                                        setState(() => _error = null);
                                                      },
                                                icon: Icon(
                                                  Icons.close_rounded,
                                                  size: 16,
                                                  color: c.muted,
                                                ),
                                              )
                                            : null,
                                        onChanged: (_) {
                                          if (_selectedPhoto != null) {
                                            _selectedPhoto = null;
                                            _photoError = null;
                                          }
                                          setState(() => _error = null);
                                        },
                                      ),
                                      const SizedBox(height: 12),
                                      _LabeledField(
                                        label: state.t('profile_bio'),
                                        trailingLabel: '${_bioCtrl.text.length}/1000',
                                        hint: state.t('profile_bio_hint'),
                                        controller: _bioCtrl,
                                        maxLines: 3,
                                        maxLength: 1000,
                                        enabled: !_busy,
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    const SizedBox(height: 16),

                                    // Display Ads Preference Toggle (PUT /ads/preference)
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: c.field,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: c.line),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  state.t(
                                                    'ads_preference_label',
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: c.ink,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  adsAdminDisabled
                                                      ? state.t(
                                                          'ads_disabled_by_admin',
                                                        )
                                                      : adsGlobalDisabled
                                                          ? state.t(
                                                              'ads_disabled_globally',
                                                            )
                                                          : state.t(
                                                              'ads_preference_desc',
                                                            ),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: c.muted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Switch.adaptive(
                                            value: adsUserEnabled,
                                            onChanged: (_busy ||
                                                    adsAdminDisabled ||
                                                    adsGlobalDisabled ||
                                                    _updatingAds)
                                                ? null
                                                : _toggleAds,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    // Delete account (DELETE /auth/account)
                                    if (!_confirmingDelete)
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: c.field.withAlpha(180),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: c.line),
                                        ),
                                        child: Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 10,
                                          runSpacing: 10,
                                          children: [
                                            ConstrainedBox(
                                              constraints:
                                                  const BoxConstraints(maxWidth: 280),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    state.t(
                                                      'profile_delete_account',
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w600,
                                                      color: c.danger,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    state.t(
                                                      'profile_delete_account_desc',
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: c.muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: _busy
                                                  ? null
                                                  : () {
                                                      setState(() {
                                                        _error = null;
                                                        _confirmingDelete = true;
                                                      });
                                                    },
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: c.danger,
                                                side: BorderSide(
                                                  color: c.danger.withAlpha(120),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 8,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 16,
                                              ),
                                              label: Text(
                                                state.t('profile_delete_account'),
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: c.danger.withAlpha(20),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: c.danger.withAlpha(95),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                  Icons.warning_amber_rounded,
                                                  size: 18,
                                                  color: c.danger,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        state.t(
                                                          'profile_delete_account_confirm_title',
                                                        ),
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: c.danger,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        state.t(
                                                          'profile_delete_account_confirm_desc',
                                                        ),
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          color: c.muted,
                                                          height: 1.4,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Wrap(
                                              alignment: WrapAlignment.end,
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                OutlinedButton(
                                                  onPressed: _deleting
                                                      ? null
                                                      : () => setState(
                                                            () =>
                                                                _confirmingDelete =
                                                                    false,
                                                          ),
                                                  style: OutlinedButton.styleFrom(
                                                    foregroundColor: c.ink,
                                                    side: BorderSide(
                                                      color: c.line,
                                                    ),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        20,
                                                      ),
                                                    ),
                                                  ),
                                                  child: Text(state.t('cancel')),
                                                ),
                                                FilledButton.icon(
                                                  onPressed: _deleting
                                                      ? null
                                                      : _deleteAccount,
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor: c.danger,
                                                    foregroundColor: Colors.white,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        20,
                                                      ),
                                                    ),
                                                  ),
                                                  icon: _deleting
                                                      ? const SizedBox(
                                                          width: 14,
                                                          height: 14,
                                                          child:
                                                              CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: Colors.white,
                                                          ),
                                                        )
                                                      : const Icon(
                                                          Icons
                                                              .delete_forever_rounded,
                                                          size: 16,
                                                        ),
                                                  label: Text(
                                                    _deleting
                                                        ? state.t(
                                                            'profile_deleting_account',
                                                          )
                                                        : state.t(
                                                            'profile_delete_account_confirm_btn',
                                                          ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _busy ? null : state.signOut,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.danger,
                              side: BorderSide(color: c.danger.withAlpha(110)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: SignOutIcon(size: 16, color: c.danger),
                            label: Text(state.t('sign_out')),
                          ),
                          if (_loadError != null)
                            FilledButton.icon(
                              onPressed: (_loading || _busy) ? null : _loadProfile,
                              style: FilledButton.styleFrom(
                                backgroundColor: c.accent,
                                foregroundColor: c.onAccent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(state.t('retry')),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                TextButton(
                                  onPressed:
                                      _busy ? null : state.closeProfileDialog,
                                  child: Text(state.t('cancel')),
                                ),
                                FilledButton(
                                  onPressed:
                                      (_busy || _loading || !dirty)
                                          ? null
                                          : _saveProfile,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: c.accent,
                                    foregroundColor: c.onAccent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    _saving
                                        ? state.t('profile_saving')
                                        : state.t('profile_save'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.hint,
    required this.controller,
    this.trailingLabel,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.suffixIcon,
    this.enabled = true,
    this.onChanged,
  });

  final String label;
  final String? trailingLabel;
  final String hint;
  final TextEditingController controller;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
            ),
            if (trailingLabel != null)
              Text(
                trailingLabel!,
                style: TextStyle(
                  fontSize: 11,
                  color: c.muted,
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          enabled: enabled,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.line),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _ProfileAvatarPreview extends StatelessWidget {
  const _ProfileAvatarPreview({
    required this.url,
    required this.name,
    this.previewBytes,
    this.onTap,
  });

  final String? url;
  final String name;
  final Uint8List? previewBytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'U';

    Widget avatar;
    if (previewBytes != null && previewBytes!.isNotEmpty) {
      avatar = ClipOval(
        child: Image.memory(
          previewBytes!,
          width: 54,
          height: 54,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _circle(initial, c.avatar),
        ),
      );
    } else if (url != null && url!.isNotEmpty) {
      avatar = ClipOval(
        child: CachedNetworkImage(
          imageUrl: url!,
          width: 54,
          height: 54,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _circle(initial, c.avatar),
        ),
      );
    } else {
      avatar = _circle(initial, c.avatar);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          if (onTap != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: c.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.surface, width: 2),
                ),
                child: Icon(
                  Icons.camera_alt_rounded,
                  size: 11,
                  color: c.surface,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _circle(String initial, Color bg) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
