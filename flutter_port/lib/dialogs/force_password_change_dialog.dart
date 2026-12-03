import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/auth_flow_utils.dart';

/// Non-dismissible forced password change gate (`403 PASSWORD_CHANGE_REQUIRED` /
/// `must_change_password: true`) matching React `ForcePasswordChangeDialog.tsx`.
class ForcePasswordChangeOverlay extends StatefulWidget {
  const ForcePasswordChangeOverlay({super.key});

  @override
  State<ForcePasswordChangeOverlay> createState() =>
      _ForcePasswordChangeOverlayState();
}

class _ForcePasswordChangeOverlayState
    extends State<ForcePasswordChangeOverlay> {
  late final TextEditingController _currentCtrl;
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _submitting = false;
  bool _prefilled = false;
  String? _serverError;
  SetNewPasswordValidationErrors _fieldErrors =
      const SetNewPasswordValidationErrors();

  @override
  void initState() {
    super.initState();
    final temp = context.appStateRead.pendingTempPassword;
    _prefilled = temp.isNotEmpty;
    _currentCtrl = TextEditingController(text: temp);
    _newCtrl.addListener(_onChanged);
    _currentCtrl.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _newCtrl.removeListener(_onChanged);
    _currentCtrl.removeListener(_onChanged);
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final state = context.appStateRead;
    final errors = validateSetNewPasswordForm(
      currentPassword: _currentCtrl.text,
      newPassword: _newCtrl.text,
      confirmPassword: _confirmCtrl.text,
    );
    if (errors.hasErrors) {
      setState(() {
        _fieldErrors = errors;
        _serverError = null;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _fieldErrors = const SetNewPasswordValidationErrors();
      _serverError = null;
    });

    try {
      final result = await AuthRepository.setNewPassword(
        SetNewPasswordPayload(
          currentPassword: _currentCtrl.text,
          newPassword: _newCtrl.text,
          confirmPassword: _confirmCtrl.text,
        ),
      );
      if (!mounted) return;
      state.handlePasswordChanged(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _serverError = e.message.isNotEmpty
            ? e.message
            : state.t('force_password_update_failed');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _serverError = state.t('force_password_update_failed'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Color _strengthColor(int score) {
    switch (score) {
      case 1:
        return Colors.redAccent;
      case 2:
        return Colors.orange;
      case 3:
        return Colors.blue;
      case 4:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _strengthLabel(AppState state, int score) {
    switch (score) {
      case 1:
        return state.t('password_strength_weak');
      case 2:
        return state.t('password_strength_fair');
      case 3:
        return state.t('password_strength_good');
      case 4:
        return state.t('password_strength_strong');
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final strength = getPasswordStrength(_newCtrl.text, _currentCtrl.text);

    return Positioned.fill(
      child: PopScope(
        canPop: false,
        child: Material(
          color: Colors.black.withAlpha(175),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.line),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(80),
                      blurRadius: 34,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.line),
                            ),
                            child: Icon(
                              Icons.lock_reset_rounded,
                              size: 22,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.t('force_password_title'),
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    color: c.ink,
                                  ),
                                ),
                                if (state.user?.email != null)
                                  Text(
                                    state.user!.email!,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: c.muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.t('force_password_desc'),
                        style: TextStyle(
                          fontSize: 13,
                          color: c.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (_serverError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: c.danger.withAlpha(24),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.danger.withAlpha(90)),
                          ),
                          child: Text(
                            _serverError!,
                            style: TextStyle(fontSize: 12.5, color: c.danger),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Current / temporary password
                      Text(
                        state.t('temp_password_label'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _currentCtrl,
                        obscureText: !_showCurrent,
                        decoration: InputDecoration(
                          hintText: state.t('temp_password_hint'),
                          errorText: _fieldErrors.currentPassword != null
                              ? state.t(_fieldErrors.currentPassword!)
                              : null,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _showCurrent = !_showCurrent),
                            icon: Icon(
                              _showCurrent
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 19,
                              color: c.muted,
                            ),
                          ),
                        ),
                      ),
                      if (_prefilled) ...[
                        const SizedBox(height: 4),
                        Text(
                          state.t('temp_password_prefilled_note'),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                      const SizedBox(height: 14),

                      // New password
                      Text(
                        state.t('new_password_label'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _newCtrl,
                        obscureText: !_showNew,
                        decoration: InputDecoration(
                          hintText: state.t('new_password_hint'),
                          errorText: _fieldErrors.newPassword != null
                              ? state.t(_fieldErrors.newPassword!)
                              : null,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _showNew = !_showNew),
                            icon: Icon(
                              _showNew
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 19,
                              color: c.muted,
                            ),
                          ),
                        ),
                      ),

                      // 4-bar strength meter + live checklist
                      if (_newCtrl.text.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            ...List.generate(4, (i) {
                              final filled = i < strength.score;
                              return Expanded(
                                child: Container(
                                  height: 4,
                                  margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                                  decoration: BoxDecoration(
                                    color: filled
                                        ? _strengthColor(strength.score)
                                        : c.line,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              );
                            }),
                            const SizedBox(width: 8),
                            Text(
                              _strengthLabel(state, strength.score),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _strengthColor(strength.score),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      _ChecklistRow(
                        met: strength.minLength,
                        label: state.t('password_rule_min_length'),
                      ),
                      const SizedBox(height: 4),
                      _ChecklistRow(
                        met: strength.differsFromCurrent,
                        label: state.t('password_rule_different'),
                      ),
                      const SizedBox(height: 4),
                      _ChecklistRow(
                        met: strength.hasMixedCase && strength.hasNumber,
                        label: state.t('password_rule_mix'),
                      ),
                      const SizedBox(height: 14),

                      // Confirm new password
                      Text(
                        state.t('confirm_new_password_label'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _confirmCtrl,
                        obscureText: !_showConfirm,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          hintText: state.t('hint_confirm_password'),
                          errorText: _fieldErrors.confirmPassword != null
                              ? state.t(_fieldErrors.confirmPassword!)
                              : null,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _showConfirm = !_showConfirm),
                            icon: Icon(
                              _showConfirm
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 19,
                              color: c.muted,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      SizedBox(
                        height: 44,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accent,
                            foregroundColor: c.onAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _submitting ? null : _submit,
                          child: _submitting
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: c.onAccent,
                                  ),
                                )
                              : Text(
                                  state.t('force_password_submit'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: _submitting ? null : state.signOut,
                        child: Text(
                          state.t('force_password_sign_out'),
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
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

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({required this.met, required this.label});

  final bool met;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 15,
          color: met ? Colors.green : c.muted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: met ? c.ink : c.muted,
            ),
          ),
        ),
      ],
    );
  }
}
