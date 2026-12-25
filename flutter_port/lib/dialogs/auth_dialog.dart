import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/env.dart';
import '../core/storage.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/contact_utils.dart';
import '../utils/oauth_utils.dart';
import '../widgets/brand_logo.dart';
import '../widgets/editorial_icons.dart';
import '../widgets/pill_button.dart';

class AuthDialogOverlay extends StatefulWidget {
  const AuthDialogOverlay({super.key});

  @override
  State<AuthDialogOverlay> createState() => _AuthDialogOverlayState();
}

class _AuthDialogOverlayState extends State<AuthDialogOverlay> {
  late AuthDialogMode _mode;
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());
  final List<FocusNode> _otpKeyNodes = List.generate(6, (_) => FocusNode());

  bool _showPassword = false;
  bool _showConfirm = false;
  bool _submitting = false;
  String? _oauthLoading;
  bool _resending = false;
  String? _error;
  String? _infoMessage;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    final state = context.appStateRead;
    _mode = state.authDialogMode;
    if (state.authPrefillEmail != null && state.authPrefillEmail!.isNotEmpty) {
      _emailCtrl.text = state.authPrefillEmail!;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpNodes) {
      n.dispose();
    }
    for (final k in _otpKeyNodes) {
      k.dispose();
    }
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

  void _clearOtp() {
    for (final c in _otpCtrls) {
      c.clear();
    }
  }

  void _switchMode(AuthDialogMode next) {
    setState(() {
      _mode = next;
      _error = null;
      _infoMessage = null;
    });
  }

  bool get _useNativeWebAuthSession =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool _isUserCanceledAuth(PlatformException e) {
    final code = e.code.toUpperCase();
    final msg = (e.message ?? '').toLowerCase();
    return code == 'CANCELED' ||
        code == 'CANCELLED' ||
        code == 'USER_CANCELED' ||
        msg.contains('cancel');
  }

  Future<void> _completeMobileAuthUri(
    Uri resultUri,
    OAuthProvider oauthProvider,
  ) async {
    final state = context.appStateRead;
    if (kDebugMode) {
      debugPrint(
        '[OAuth] Completing ${oauthProvider.key} callback '
        '(scheme=${resultUri.scheme}, host=${resultUri.host}, path=${resultUri.path}, '
        'queryKeys=${resultUri.queryParameters.keys.toList()}, hasFragment=${resultUri.fragment.isNotEmpty}).',
      );
    }
    if (oauthProvider == OAuthProvider.telegram) {
      await AuthStorage.clearPendingOAuth();
      final telegramUser = parseTelegramAuthResultFromUri(resultUri);
      if (telegramUser == null) {
        if (kDebugMode) {
          debugPrint('[OAuth] Telegram payload could not be parsed from callback URI.');
        }
        if (!mounted) return;
        setState(() => _error = state.t('oauth_failed'));
        return;
      }
      if (kDebugMode) {
        debugPrint('[OAuth] Telegram user parsed (id=${telegramUser.id}); exchanging token...');
      }
      await state.loginWithTelegramWidget(telegramUser);
      if (kDebugMode) {
        debugPrint('[OAuth] Telegram sign-in succeeded.');
      }
      return;
    }

    final pending = AuthStorage.readPendingOAuth();
    await AuthStorage.clearPendingOAuth();
    final params = resultUri.queryParameters;
    final validation = validateOAuthCallbackInput(
      code: params['code'],
      state: params['state'],
      error: params['error'],
      errorDescription: params['error_description'],
      pending: pending,
    );
    if (!validation.ok) {
      if (kDebugMode) {
        debugPrint('[OAuth] Callback validation failed: ${validation.error}');
      }
      if (!mounted) return;
      setState(() => _error = validation.error ?? state.t('oauth_failed'));
      return;
    }
    await state.completeOAuthCodeLogin(
      validation.provider!,
      code: validation.code!,
      redirectUri: validation.redirectUri!,
    );
    if (kDebugMode) {
      debugPrint('[OAuth] ${validation.provider!.key} sign-in succeeded.');
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    if (_submitting || _oauthLoading != null) return;
    final state = context.appStateRead;
    final oauthProvider = OAuthProviderX.fromKey(provider) ?? OAuthProvider.google;
    setState(() {
      _oauthLoading = oauthProvider.key;
      _error = null;
      _infoMessage = null;
    });
    try {
      final redirectBase = kIsWeb && Uri.base.scheme.startsWith('http')
          ? Uri.base.origin
          : Env.shareBaseUrl;
      late final Uri loginUri;
      if (oauthProvider == OAuthProvider.telegram) {
        if (kIsWeb) {
          loginUri = buildTelegramWidgetAuthUri(
            botId: Env.telegramBotId,
            origin: redirectBase,
            returnTo: '$redirectBase${Env.telegramCallbackPath}',
          );
        } else {
          // On mobile browsers, opening oauth.telegram.org/auth directly without
          // window.opener can close the tab instead of redirecting to return_to.
          // Use our hosted Telegram Login Widget bridge with data-auth-url so
          // Telegram always redirects cleanly to /auth/telegram/callback?app=1.
          loginUri = Uri.parse('$redirectBase/auth/telegram/mobile').replace(
            queryParameters: {'bot': Env.telegramBotUsername},
          );
        }
      } else if (oauthProvider == OAuthProvider.linkedin) {
        final callbackUri = '$redirectBase/auth/callback';
        final clientState = createClientOAuthState(
          OAuthProvider.linkedin,
          mobileApp: !kIsWeb,
        );
        final session = await AuthRepository.getLinkedInAuthSession(
          redirectUri: callbackUri,
          state: clientState,
        );
        await AuthStorage.savePendingOAuth(
          PendingOAuthRequest(
            provider: OAuthProvider.linkedin,
            state: session.state,
            redirectUri: session.redirectUri,
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
        loginUri = Uri.parse(session.authUrl);
      } else {
        final callbackUri = '$redirectBase/auth/callback';
        final clientState = createClientOAuthState(
          OAuthProvider.google,
          mobileApp: !kIsWeb,
        );
        final session = await AuthRepository.getGoogleAuthSession(
          redirectUri: callbackUri,
          state: clientState,
          prompt: 'select_account',
        );
        await AuthStorage.savePendingOAuth(
          PendingOAuthRequest(
            provider: OAuthProvider.google,
            state: session.state,
            redirectUri: session.redirectUri,
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
        loginUri = Uri.parse(session.authUrl);
      }

      // Telegram login can switch to the external Telegram app or trigger an
      // early resume event before the browser redirects back, which causes
      // flutter_web_auth_2's resume observer to cancel with CANCELED and drop
      // the callback. Use externalApplication + app_links for Telegram instead.
      if (_useNativeWebAuthSession && oauthProvider != OAuthProvider.telegram) {
        try {
          if (kDebugMode) {
            debugPrint('[OAuth] Launching native session for ${oauthProvider.key}...');
          }
          final resultUrl = await FlutterWebAuth2.authenticate(
            url: loginUri.toString(),
            callbackUrlScheme: kMobileAppAuthScheme,
            options: const FlutterWebAuth2Options(
              useWebview: false,
              preferEphemeral: false,
            ),
          );
          final resultUri = Uri.tryParse(resultUrl);
          if (resultUri == null) {
            await AuthStorage.clearPendingOAuth();
            if (!mounted) return;
            setState(() => _error = state.t('oauth_failed'));
            return;
          }
          await _completeMobileAuthUri(resultUri, oauthProvider);
          return;
        } on MissingPluginException {
          if (kDebugMode) {
            debugPrint('[OAuth] flutter_web_auth_2 plugin missing; falling back to launchUrl.');
          }
          // Plugin not compiled in current runner; fall back to external browser + app_links.
        } on UnsupportedError {
          // Platform does not support native web auth session; fall back below.
        } on PlatformException catch (e) {
          await AuthStorage.clearPendingOAuth();
          if (kDebugMode) {
            debugPrint('[OAuth] PlatformException code=${e.code} message=${e.message}');
          }
          if (!mounted) return;
          if (_isUserCanceledAuth(e)) {
            return;
          }
          setState(() {
            _error = (e.message != null && e.message!.isNotEmpty)
                ? e.message!
                : state.t('oauth_failed');
          });
          return;
        }
      }

      final launched = await launchUrl(
        loginUri,
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_self' : null,
      );
      if (!mounted) return;
      if (!launched) {
        await AuthStorage.clearPendingOAuth();
        setState(() => _error = state.t('oauth_failed'));
      } else if (!kIsWeb) {
        setState(() => _infoMessage = state.t('oauth_browser_opened'));
      }
    } on ApiException catch (e) {
      await AuthStorage.clearPendingOAuth();
      if (kDebugMode) {
        debugPrint('[OAuth] ApiException status=${e.statusCode} message=${e.message}');
      }
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty ? e.message : state.t('oauth_failed');
      });
    } catch (e) {
      await AuthStorage.clearPendingOAuth();
      if (kDebugMode) {
        debugPrint('[OAuth] Unexpected error: $e');
      }
      if (!mounted) return;
      setState(() => _error = state.t('oauth_failed'));
    } finally {
      if (mounted) setState(() => _oauthLoading = null);
    }
  }

  Future<void> _handleSignIn() async {
    final state = context.appStateRead;
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (email.isEmpty) {
      setState(() => _error = state.t('please_enter_email'));
      return;
    }
    if (!isValidContactEmail(email)) {
      setState(() => _error = state.t('please_enter_valid_email'));
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = state.t('please_enter_password'));
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await AuthRepository.login(
        email: email,
        password: password,
      );
      if (!mounted) return;
      state.handleAuthSuccess(result, usedPassword: password);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : state.t('error_unable_sign_in');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = state.t('error_unable_sign_in'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleSignUp() async {
    final state = context.appStateRead;
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();

    if (email.isEmpty) {
      setState(() => _error = state.t('please_enter_email'));
      return;
    }
    if (!isValidContactEmail(email)) {
      setState(() => _error = state.t('please_enter_valid_email'));
      return;
    }
    if (password.length < 8) {
      setState(() => _error = state.t('password_min_length'));
      return;
    }
    if (password.length > 128) {
      setState(() => _error = state.t('password_max_length'));
      return;
    }
    if (confirm != password) {
      setState(() => _error = state.t('passwords_do_not_match'));
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await AuthRepository.register(
        email: email,
        password: password,
      );
      if (!mounted) return;
      _clearOtp();
      _startCooldown(60);
      setState(() {
        _mode = AuthDialogMode.verifyEmail;
        _infoMessage = res.message;
      });
      Future.microtask(() {
        if (mounted) _otpNodes.first.requestFocus();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : state.t('error_something_went_wrong_signup');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = state.t('error_something_went_wrong_signup'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleVerifyOtp() async {
    final state = context.appStateRead;
    final email = _emailCtrl.text.trim();
    final otp = _otpCode;

    if (!isValidContactEmail(email)) {
      setState(() => _error = state.t('error_provide_valid_email'));
      return;
    }
    if (otp.length != 6) {
      setState(() => _error = state.t('error_full_otp'));
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final tokenResult = await AuthRepository.verifyEmail(
        email: email,
        otp: otp,
      );
      if (!mounted) return;
      if (tokenResult != null) {
        state.handleAuthSuccess(
          tokenResult,
          toastMessage: state.t('email_verified'),
        );
      } else {
        state.showToast(
          state.t('email_verified_please_sign_in'),
          type: ToastType.success,
        );
        _switchMode(AuthDialogMode.signIn);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : state.t('error_failed_verify');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = state.t('error_failed_verify'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleResendOtp() async {
    final state = context.appStateRead;
    final email = _emailCtrl.text.trim();
    if (!isValidContactEmail(email)) {
      setState(() => _error = state.t('error_provide_valid_email'));
      return;
    }
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      final res = await AuthRepository.resendOtp(email: email);
      if (!mounted) return;
      _startCooldown(60);
      setState(() => _infoMessage = res.message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message.isNotEmpty
            ? e.message
            : state.t('error_could_not_resend');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = state.t('error_could_not_resend'));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _onOtpDigitChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      // Paste support
      for (var i = 0; i < 6; i++) {
        _otpCtrls[i].text = i < digits.length ? digits[i] : '';
      }
      final nextFocus = digits.length.clamp(0, 5);
      _otpNodes[nextFocus].requestFocus();
      if (digits.length >= 6) {
        _handleVerifyOtp();
      }
      return;
    }
    if (digits.isNotEmpty) {
      _otpCtrls[index].text = digits[0];
      _otpCtrls[index].selection =
          const TextSelection.collapsed(offset: 1);
      if (index < 5) {
        _otpNodes[index + 1].requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    String title;
    String subtitle;
    switch (_mode) {
      case AuthDialogMode.signIn:
        title = state.t('sign_in_title');
        subtitle = state.t('welcome_back');
        break;
      case AuthDialogMode.signUp:
        title = state.t('create_an_account');
        subtitle = state.t('sign_up_desc');
        break;
      case AuthDialogMode.verifyEmail:
        title = state.t('verify_email');
        subtitle = _emailCtrl.text.trim().isNotEmpty
            ? state.t('enter_otp', {'email': _emailCtrl.text.trim()})
            : state.t('verify_email_no_email');
        break;
    }

    return Positioned.fill(
      child: Material(
        color: Colors.black.withAlpha(135),
        child: GestureDetector(
          onTap: state.closeAuthDialog,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.line),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(65),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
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
                            const BrandLogo(size: 28),
                            const Spacer(),
                            IconButton(
                              onPressed: state.closeAuthDialog,
                              icon: Icon(Icons.close_rounded, color: c.muted),
                              tooltip: state.t('close'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: c.muted,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (state.authSessionExpiredHint &&
                            _mode == AuthDialogMode.signIn) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.amber.withAlpha(28),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.amber.withAlpha(110),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 18,
                                  color: Colors.amber.shade700,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    state.t('session_expired_temp_hint'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: c.ink,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (_infoMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: c.field,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.line),
                            ),
                            child: Text(
                              _infoMessage!,
                              style: TextStyle(fontSize: 12.5, color: c.ink),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: c.danger.withAlpha(24),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.danger.withAlpha(90)),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(fontSize: 12.5, color: c.danger),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (_mode != AuthDialogMode.verifyEmail) ...[
                          OutlinedButton(
                            onPressed: (_submitting || _oauthLoading != null)
                                ? null
                                : () => _handleSocialLogin('google'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: BorderSide(color: c.line),
                              backgroundColor: c.surface,
                              foregroundColor: c.ink,
                            ),
                            child: _oauthLoading == 'google'
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.ink,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const _GoogleBadge(),
                                      const SizedBox(width: 10),
                                      Text(
                                        state.t('continue_with_google'),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: (_submitting || _oauthLoading != null)
                                ? null
                                : () => _handleSocialLogin('linkedin'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: BorderSide(color: c.line),
                              backgroundColor: c.surface,
                              foregroundColor: c.ink,
                            ),
                            child: _oauthLoading == 'linkedin'
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.ink,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const LinkedInBadgeIcon(size: 20),
                                      const SizedBox(width: 10),
                                      Text(
                                        state.t('continue_with_linkedin'),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: (_submitting || _oauthLoading != null)
                                ? null
                                : () => _handleSocialLogin('telegram'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: BorderSide(color: c.line),
                              backgroundColor: c.surface,
                              foregroundColor: c.ink,
                            ),
                            child: _oauthLoading == 'telegram'
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.ink,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const TelegramBadgeIcon(size: 20),
                                      const SizedBox(width: 10),
                                      Text(
                                        state.t('continue_with_telegram'),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(child: Divider(color: c.line)),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  state.t('or_continue_with_email').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.muted,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: c.line)),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Email field (always shown)
                        Text(
                          state.t('email_address'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textCapitalization: TextCapitalization.none,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.email],
                          decoration: InputDecoration(
                            hintText: state.t('hint_email'),
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (_mode != AuthDialogMode.verifyEmail) ...[
                          Text(
                            state.t('password'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _passwordCtrl,
                            obscureText: !_showPassword,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofillHints: _mode == AuthDialogMode.signUp
                                ? const [AutofillHints.newPassword]
                                : const [AutofillHints.password],
                            onSubmitted: (_) {
                              if (_mode == AuthDialogMode.signIn) {
                                _handleSignIn();
                              }
                            },
                            decoration: InputDecoration(
                              hintText: _mode == AuthDialogMode.signUp
                                  ? state.t('hint_password_signup')
                                  : state.t('hint_password_signin'),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                    () => _showPassword = !_showPassword),
                                icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 19,
                                  color: c.muted,
                                ),
                              ),
                            ),
                          ),
                          if (_mode == AuthDialogMode.signUp) ...[
                            const SizedBox(height: 14),
                            Text(
                              state.t('hint_confirm_password'),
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
                              onSubmitted: (_) => _handleSignUp(),
                              decoration: InputDecoration(
                                hintText: state.t('hint_confirm_password'),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                      () => _showConfirm = !_showConfirm),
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
                          ],
                          const SizedBox(height: 18),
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
                              onPressed: _submitting
                                  ? null
                                  : (_mode == AuthDialogMode.signIn
                                      ? _handleSignIn
                                      : _handleSignUp),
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
                                      _mode == AuthDialogMode.signIn
                                          ? state.t('sign_in')
                                          : state.t('sign_up'),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              Text(
                                _mode == AuthDialogMode.signIn
                                    ? state.t('dont_have_account')
                                    : state.t('already_have_account'),
                                style: TextStyle(fontSize: 13, color: c.muted),
                              ),
                              TextButton(
                                onPressed: () => _switchMode(
                                  _mode == AuthDialogMode.signIn
                                      ? AuthDialogMode.signUp
                                      : AuthDialogMode.signIn,
                                ),
                                child: Text(
                                  _mode == AuthDialogMode.signIn
                                      ? state.t('sign_up')
                                      : state.t('sign_in'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Center(
                            child: TextButton(
                              onPressed: () =>
                                  _switchMode(AuthDialogMode.verifyEmail),
                              child: Text(
                                state.t('have_verification_code'),
                                style: TextStyle(fontSize: 12.5, color: c.muted),
                              ),
                            ),
                          ),
                        ] else ...[
                          // 6-digit OTP boxes (responsive across narrow phones)
                          Row(
                            children: List.generate(6, (i) {
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(right: i < 5 ? 6 : 0),
                                  child: KeyboardListener(
                                    focusNode: _otpKeyNodes[i],
                                    onKeyEvent: (event) {
                                      if (event is KeyDownEvent &&
                                          event.logicalKey ==
                                              LogicalKeyboardKey.backspace &&
                                          _otpCtrls[i].text.isEmpty &&
                                          i > 0) {
                                        _otpNodes[i - 1].requestFocus();
                                      }
                                    },
                                    child: TextField(
                                      controller: _otpCtrls[i],
                                      focusNode: _otpNodes[i],
                                      textAlign: TextAlign.center,
                                      keyboardType: TextInputType.number,
                                      maxLength: 6,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: c.ink,
                                      ),
                                      decoration: const InputDecoration(
                                        counterText: '',
                                        contentPadding: EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                      ),
                                      onChanged: (v) => _onOtpDigitChanged(i, v),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 18),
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
                              onPressed: _submitting ? null : _handleVerifyOtp,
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
                                      state.t('verify_code'),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                state.t('didnt_receive_code'),
                                style: TextStyle(fontSize: 12.5, color: c.muted),
                              ),
                              TextButton(
                                onPressed: (_resendCooldown > 0 || _resending)
                                    ? null
                                    : _handleResendOtp,
                                child: Text(
                                  _resendCooldown > 0
                                      ? state.t('resend_in', {
                                          'seconds': _resendCooldown,
                                        })
                                      : state.t('resend_code'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _resendCooldown > 0
                                        ? c.muted
                                        : c.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Center(
                            child: PillButton(
                              label: state.t('back'),
                              variant: PillButtonVariant.subtle,
                              compact: true,
                              onPressed: () => _switchMode(AuthDialogMode.signIn),
                            ),
                          ),
                        ],
                      ],
                    ),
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

class _GoogleBadge extends StatelessWidget {
  const _GoogleBadge();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CustomPaint(painter: _GoogleBadgePainter()),
    );
  }
}

class _GoogleBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.5, 1.85, false, paint);
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.45, false, paint);
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.65, false, paint);
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.85, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.52, size.height * 0.5),
      Offset(size.width * 0.92, size.height * 0.5),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
