import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/storage.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';
import '../utils/oauth_utils.dart';

class AuthCallbackScreen extends StatefulWidget {
  const AuthCallbackScreen({super.key, this.callbackUri});

  final Uri? callbackUri;

  @override
  State<AuthCallbackScreen> createState() => _AuthCallbackScreenState();
}

enum _CallbackStatus { processing, success, error }

class _AuthCallbackScreenState extends State<AuthCallbackScreen> {
  static final Set<String> _processedOAuthCodes = <String>{};

  _CallbackStatus _status = _CallbackStatus.processing;
  String _message = '';
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_processCallback());
    });
  }

  @override
  void didUpdateWidget(covariant AuthCallbackScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.callbackUri != widget.callbackUri &&
        widget.callbackUri != null) {
      _handled = false;
      setState(() {
        _status = _CallbackStatus.processing;
        _message = '';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_processCallback());
      });
    }
  }

  Future<void> _processCallback() async {
    if (_handled || !mounted) return;
    _handled = true;

    final state = context.appStateRead;
    final incomingUri = widget.callbackUri ?? Uri.base;
    final params = incomingUri.queryParameters;
    final telegramUser = parseTelegramAuthResultFromUri(incomingUri);
    if (telegramUser != null) {
      try {
        await state.loginWithTelegramWidget(telegramUser);
        if (!mounted) return;
        setState(() {
          _status = _CallbackStatus.success;
          _message = state.t('telegram_signed_in');
        });
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _status = _CallbackStatus.error;
          _message =
              e.message.isNotEmpty ? e.message : state.t('oauth_failed');
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _status = _CallbackStatus.error;
          _message = state.t('oauth_failed');
        });
      }
      return;
    }

    final isTelegramCallback =
        incomingUri.path.toLowerCase().contains('/telegram/callback') ||
        (incomingUri.scheme.toLowerCase() == kMobileAppAuthScheme &&
            incomingUri.host.toLowerCase() == 'auth' &&
            incomingUri.path.toLowerCase().startsWith('/telegram/callback'));
    if (isTelegramCallback) {
      if (!mounted) return;
      setState(() {
        _status = _CallbackStatus.error;
        _message = state.t('oauth_failed');
      });
      return;
    }

    final pending = AuthStorage.readPendingOAuth();
    await AuthStorage.clearPendingOAuth();

    final validation = validateOAuthCallbackInput(
      code: params['code'],
      state: params['state'],
      error: params['error'],
      errorDescription: params['error_description'],
      pending: pending,
    );

    if (!validation.ok) {
      if (!mounted) return;
      setState(() {
        _status = _CallbackStatus.error;
        _message = validation.error ?? state.t('oauth_failed');
      });
      return;
    }

    final provider = validation.provider!;
    final authCode = validation.code!;
    final dedupeKey = '${provider.key}::$authCode';
    if (_processedOAuthCodes.contains(dedupeKey)) {
      return;
    }
    if (_processedOAuthCodes.length >= 50) {
      _processedOAuthCodes.remove(_processedOAuthCodes.first);
    }
    _processedOAuthCodes.add(dedupeKey);

    try {
      await state.completeOAuthCodeLogin(
        provider,
        code: authCode,
        redirectUri: validation.redirectUri!,
      );
      if (!mounted) return;
      setState(() {
        _status = _CallbackStatus.success;
        _message = state.t('signed_in_successfully');
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = _CallbackStatus.error;
        _message = e.message.isNotEmpty ? e.message : state.t('oauth_failed');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = _CallbackStatus.error;
        _message = state.t('oauth_failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Scaffold(
      backgroundColor: c.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.line),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(24),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_status == _CallbackStatus.processing) ...[
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: c.accent,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.t('sign_in'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      state.t('oauth_connecting', {'provider': 'Release Today'}),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: c.muted),
                    ),
                  ] else if (_status == _CallbackStatus.success) ...[
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 38,
                      color: c.badge,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      state.t('signed_in_successfully'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: c.muted),
                    ),
                  ] else ...[
                    Icon(
                      Icons.error_outline_rounded,
                      size: 38,
                      color: c.danger,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      state.t('oauth_failed'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: c.muted),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: state.goHome,
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: c.line),
                            foregroundColor: c.ink,
                          ),
                          child: Text(state.t('back_to_home')),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: () {
                            state.goHome();
                            state.openAuthDialog(mode: AuthDialogMode.signIn);
                          },
                          style: FilledButton.styleFrom(
                            shape: const StadiumBorder(),
                            backgroundColor: c.ink,
                            foregroundColor: c.surface,
                          ),
                          child: Text(state.t('sign_in')),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
