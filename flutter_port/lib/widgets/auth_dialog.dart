import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/theme.dart';

enum AuthDialogMode { signIn, signUp, verifyCode }

/// Responsive Sign In / Sign Up / 6-box OTP dialog matching React `AuthDialog`:
/// - Monochrome obsidian CTA & inputs
/// - Responsive 6-column OTP grid (`Expanded` cells so it never overflows on 320px screens)
/// - Honest OTP verification: switches to Sign In with info banner when `signedIn == false`
class AuthDialog extends StatefulWidget {
  const AuthDialog({
    super.key,
    this.initialMode = AuthDialogMode.signIn,
  });

  final AuthDialogMode initialMode;

  static Future<void> show(
    BuildContext context, {
    AuthDialogMode mode = AuthDialogMode.signIn,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AuthDialog(initialMode: mode),
    );
  }

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final AppController _app = Get.find<AppController>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());

  late AuthDialogMode _mode;
  AuthDialogMode _previousMode = AuthDialogMode.signUp;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  bool _resending = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpNodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _otpCtrls.map((c) => c.text).join();

  void _startCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  void _switchMode(AuthDialogMode next, {String? info}) {
    if (next == AuthDialogMode.verifyCode && _mode != AuthDialogMode.verifyCode) {
      _previousMode = _mode;
    }
    setState(() {
      _mode = next;
      _error = null;
      _info = info;
      if (next == AuthDialogMode.verifyCode) {
        for (final c in _otpCtrls) {
          c.clear();
        }
      }
    });
  }

  Future<void> _submitAuth() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty) {
      setState(() => _error = 'please_enter_email'.tr);
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'please_enter_password'.tr);
      return;
    }
    if (_mode == AuthDialogMode.signUp) {
      if (password.length < 8) {
        setState(() => _error = 'password_min_length'.tr);
        return;
      }
      if (_confirmCtrl.text != password) {
        setState(() => _error = 'passwords_do_not_match'.tr);
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
      _info = null;
    });

    try {
      if (_mode == AuthDialogMode.signUp) {
        final res = await _app.registerWithEmail(email, password);
        _startCooldown();
        _switchMode(AuthDialogMode.verifyCode, info: res.message);
      } else {
        await _app.loginWithEmail(email, password);
        if (mounted) Navigator.of(context).pop();
        Get.showSnackbar(
          GetSnackBar(
            message: 'signed_in_successfully'.tr,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (err) {
      setState(
        () => _error = err.toString().replaceFirst('Exception: ', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _verifyOtp() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'error_provide_valid_email'.tr);
      return;
    }
    if (_otpCode.length < 6) {
      setState(() => _error = 'error_full_otp'.tr);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
      _info = null;
    });

    try {
      final outcome = await _app.verifyEmailOtp(
        email,
        _otpCode,
        password: _passwordCtrl.text.isNotEmpty ? _passwordCtrl.text : null,
      );
      if (outcome.signedIn) {
        if (mounted) Navigator.of(context).pop();
        Get.showSnackbar(
          GetSnackBar(
            message: outcome.message.isNotEmpty
                ? outcome.message
                : 'email_verified'.tr,
            duration: const Duration(seconds: 3),
          ),
        );
      } else {
        _switchMode(
          AuthDialogMode.signIn,
          info: outcome.message.isNotEmpty
              ? outcome.message
              : 'email_verified_please_sign_in'.tr,
        );
      }
    } catch (err) {
      setState(
        () => _error = err.toString().replaceFirst('Exception: ', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _resendOtp() async {
    if (_resendSeconds > 0 || _resending) return;
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'error_provide_valid_email'.tr);
      return;
    }
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      final msg = await _app.resendVerificationOtp(email);
      for (final c in _otpCtrls) {
        c.clear();
      }
      _startCooldown();
      setState(() => _info = msg);
    } catch (err) {
      setState(
        () => _error = err.toString().replaceFirst('Exception: ', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isSignUp = _mode == AuthDialogMode.signUp;
    final isVerify = _mode == AuthDialogMode.verifyCode;

    return Dialog(
      backgroundColor: p.surface,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (isVerify)
                    IconButton(
                      onPressed: _submitting
                          ? null
                          : () => _switchMode(_previousMode),
                      icon: Icon(Icons.arrow_back_rounded, color: p.muted),
                    ),
                  Expanded(
                    child: Text(
                      isVerify
                          ? 'verify_email'.tr
                          : isSignUp
                              ? 'create_an_account'.tr
                              : 'sign_in_title'.tr,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: p.muted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isVerify
                    ? 'verify_email_no_email'.tr
                    : isSignUp
                        ? 'sign_up_desc'.tr
                        : 'welcome_back'.tr,
                style: TextStyle(fontSize: 13.5, color: p.muted),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _banner(_error!, isError: true, p: p),
              ],
              if (_info != null) ...[
                const SizedBox(height: 12),
                _banner(_info!, isError: false, p: p),
              ],
              const SizedBox(height: 16),

              if (isVerify) ...[
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'email_address'.tr,
                    hintText: 'hint_email'.tr,
                    prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: List.generate(6, (idx) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: idx == 0 ? 0 : 6),
                        child: TextField(
                          controller: _otpCtrls[idx],
                          focusNode: _otpNodes[idx],
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(1),
                          ],
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                          onChanged: (val) {
                            if (val.isNotEmpty && idx < 5) {
                              _otpNodes[idx + 1].requestFocus();
                            } else if (val.isEmpty && idx > 0) {
                              _otpNodes[idx - 1].requestFocus();
                            }
                            setState(() {});
                          },
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed:
                      (_submitting || _otpCode.length < 6) ? null : _verifyOtp,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.surface,
                    minimumSize: const Size.fromHeight(46),
                    shape: const StadiumBorder(),
                  ),
                  child: _submitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.surface,
                          ),
                        )
                      : Text('verify_code'.tr),
                ),
                const SizedBox(height: 12),
                Center(
                  child: _resendSeconds > 0
                      ? Text(
                          'resend_in'.trParams({'seconds': '$_resendSeconds'}),
                          style: TextStyle(fontSize: 13, color: p.muted),
                        )
                      : TextButton(
                          onPressed: _resending ? null : _resendOtp,
                          child: Text(
                            'resend_code'.tr,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: p.badge,
                            ),
                          ),
                        ),
                ),
              ] else ...[
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'email_address'.tr,
                    hintText: 'hint_email'.tr,
                    prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'password'.tr,
                    hintText: isSignUp
                        ? 'hint_password_signup'.tr
                        : 'hint_password_signin'.tr,
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                if (isSignUp) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'hint_confirm_password'.tr,
                      prefixIcon: const Icon(Icons.lock_reset_rounded, size: 18),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _submitting ? null : _submitAuth,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.surface,
                    minimumSize: const Size.fromHeight(46),
                    shape: const StadiumBorder(),
                  ),
                  child: _submitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.surface,
                          ),
                        )
                      : Text(isSignUp ? 'sign_up'.tr : 'sign_in'.tr),
                ),
                if (isSignUp)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _switchMode(AuthDialogMode.verifyCode),
                      child: Text(
                        'have_verification_code'.tr,
                        style: TextStyle(fontSize: 13, color: p.badge),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isSignUp
                          ? 'already_have_account'.tr
                          : 'dont_have_account'.tr,
                      style: TextStyle(fontSize: 13.5, color: p.ink),
                    ),
                    TextButton(
                      onPressed: () => _switchMode(
                        isSignUp
                            ? AuthDialogMode.signIn
                            : AuthDialogMode.signUp,
                      ),
                      child: Text(
                        isSignUp ? 'sign_in'.tr : 'sign_up'.tr,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: p.badge,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _banner(String msg, {required bool isError, required AppPalette p}) {
    final fg = isError ? p.danger : p.badge;
    final bg = isError ? p.danger.withValues(alpha: 0.08) : p.accentSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              msg,
              style: TextStyle(fontSize: 13, height: 1.35, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
