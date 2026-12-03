import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/translations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/profile_utils.dart';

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
  bool _loading = true;
  bool _saving = false;
  bool _updatingAds = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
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

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        ProfileRepository.get(),
        AdsRepository.getPreference()
            .then<UserAdPreference?>((v) => v)
            .catchError((_) => null),
      ]);
      if (!mounted) return;
      final profile = results[0] as UserProfile;
      final adPref = results[1] as UserAdPreference?;
      final form = formFromProfile(profile);
      _firstNameCtrl.text = form.firstName;
      _lastNameCtrl.text = form.lastName;
      _phoneCtrl.text = form.phoneNumber;
      _avatarCtrl.text = form.avatarUrl;
      _bioCtrl.text = form.bio;
      setState(() {
        _profile = profile;
        _adPref = adPref;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : context.appStateRead.t('profile_load_failed');
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = context.appStateRead.t('profile_load_failed');
        _loading = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    final state = context.appStateRead;
    final avatarRaw = _avatarCtrl.text.trim();
    if (avatarRaw.isNotEmpty && toSafeHttpUrl(avatarRaw) == null) {
      setState(() => _error = state.t('profile_invalid_avatar_url'));
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final payload = buildProfileUpdatePayload(_currentForm);
      final updated = await ProfileRepository.update(payload);
      if (!mounted) return;
      await state.syncUserFromProfile(updated);
      setState(() {
        _profile = updated;
      });
      state.showToast(state.t('profile_updated'), type: ToastType.success);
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
    if (_updatingAds) return;
    setState(() => _updatingAds = true);
    final updated = await context.appStateRead.updateAdPreference(nextValue);
    if (!mounted) return;
    setState(() {
      if (updated != null) _adPref = updated;
      _updatingAds = false;
    });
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
    final dirty = !_loading && isProfileFormDirty(_currentForm, _profile);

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
          onTap: state.closeProfileDialog,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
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
                                Text(
                                  state.t('profile_subtitle'),
                                  style: TextStyle(fontSize: 12.5, color: c.muted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: state.closeProfileDialog,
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
                                            name: displayName,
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
                                      onChanged: (_) => setState(() {}),
                                    ),
                                    const SizedBox(height: 12),
                                    _LabeledField(
                                      label: state.t('profile_avatar_url'),
                                      hint: state.t('profile_avatar_hint'),
                                      controller: _avatarCtrl,
                                      keyboardType: TextInputType.url,
                                      onChanged: (_) => setState(() {}),
                                    ),
                                    const SizedBox(height: 12),
                                    _LabeledField(
                                      label: state.t('profile_bio'),
                                      hint: state.t('profile_bio_hint'),
                                      controller: _bioCtrl,
                                      maxLines: 3,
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
                                            onChanged: (adsAdminDisabled ||
                                                    adsGlobalDisabled ||
                                                    _updatingAds)
                                                ? null
                                                : _toggleAds,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _saving ? null : state.signOut,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.danger,
                              side: BorderSide(color: c.danger.withAlpha(110)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 16),
                            label: Text(state.t('sign_out')),
                          ),
                          const Spacer(),
                          FilledButton(
                            onPressed:
                                (_saving || _loading || !dirty)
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
    this.maxLines = 1,
    this.keyboardType,
    this.onChanged,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: c.ink,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          onChanged: onChanged,
          decoration: InputDecoration(hintText: hint),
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
  const _ProfileAvatarPreview({required this.url, required this.name});

  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'U';
    if (url != null && url!.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: url!,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _circle(initial, c.avatar),
        ),
      );
    }
    return _circle(initial, c.avatar);
  }

  Widget _circle(String initial, Color bg) {
    return Container(
      width: 52,
      height: 52,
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
