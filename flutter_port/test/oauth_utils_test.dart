import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/utils/oauth_utils.dart';

void main() {
  group('Telegram widget payload helpers', () {
    test('normalizeTelegramWidgetPayload parses valid payload', () {
      final parsed = normalizeTelegramWidgetPayload({
        'id': 123456789,
        'first_name': 'Sokha',
        'last_name': 'Chan',
        'username': 'sokha',
        'photo_url': 'https://t.me/i/userpic/320/sokha.jpg',
        'auth_date': 1760000000,
        'hash': 'abc123def456',
      });

      expect(parsed, isNotNull);
      expect(parsed!.id, 123456789);
      expect(parsed.firstName, 'Sokha');
      expect(parsed.lastName, 'Chan');
      expect(parsed.username, 'sokha');
      expect(parsed.photoUrl, 'https://t.me/i/userpic/320/sokha.jpg');
      expect(parsed.authDate, 1760000000);
      expect(parsed.hash, 'abc123def456');
      expect(parsed.toJson(), {
        'id': 123456789,
        'first_name': 'Sokha',
        'last_name': 'Chan',
        'username': 'sokha',
        'photo_url': 'https://t.me/i/userpic/320/sokha.jpg',
        'auth_date': 1760000000,
        'hash': 'abc123def456',
      });
    });

    test('parseTelegramWidgetFromQueryParams parses callback URL query params', () {
      final parsed = parseTelegramWidgetFromQueryParams({
        'id': '987654',
        'first_name': 'Dara',
        'auth_date': '1760000100',
        'hash': 'deadbeef',
      });

      expect(parsed, isNotNull);
      expect(parsed!.id, 987654);
      expect(parsed.firstName, 'Dara');
      expect(parsed.lastName, isNull);
      expect(parsed.username, isNull);
      expect(parsed.authDate, 1760000100);
      expect(parsed.hash, 'deadbeef');
    });

    test('parseTelegramAuthResultFromUri parses #tgAuthResult fragment', () {
      final encoded = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'id': 777888,
            'first_name': 'Vanna',
            'username': 'vanna',
            'auth_date': 1760000300,
            'hash': 'feedface',
          }),
        ),
      );
      final uri = Uri.parse(
        'https://www.releasetoday.online/auth/telegram/callback#tgAuthResult=$encoded',
      );
      final parsed = parseTelegramAuthResultFromUri(uri);
      expect(parsed, isNotNull);
      expect(parsed!.id, 777888);
      expect(parsed.firstName, 'Vanna');
      expect(parsed.username, 'vanna');
      expect(parsed.hash, 'feedface');
    });

    test('normalizeTelegramWidgetPayload rejects missing required fields', () {
      expect(
        normalizeTelegramWidgetPayload({
          'id': 0,
          'auth_date': 1760000000,
          'hash': 'abc',
        }),
        isNull,
      );
      expect(
        normalizeTelegramWidgetPayload({
          'id': 42,
          'auth_date': 1760000000,
          'hash': '',
        }),
        isNull,
      );
    });
  });

  group('OAuth & Telegram widget URIs', () {
    test('buildTelegramWidgetAuthUri builds oauth.telegram.org URL', () {
      final uri = buildTelegramWidgetAuthUri(
        botId: '9114263737',
        origin: 'https://www.releasetoday.online',
        returnTo: 'https://www.releasetoday.online/auth/telegram/callback',
      );
      expect(uri.host, 'oauth.telegram.org');
      expect(uri.path, '/auth');
      expect(uri.queryParameters['bot_id'], '9114263737');
      expect(uri.queryParameters['origin'], 'https://www.releasetoday.online');
      expect(
        uri.queryParameters['return_to'],
        'https://www.releasetoday.online/auth/telegram/callback',
      );
    });

    test('createClientOAuthState & parseOAuthProviderFromState support Google, LinkedIn, and Telegram', () {
      final gState = createClientOAuthState(OAuthProvider.google);
      final lState = createClientOAuthState(OAuthProvider.linkedin);
      final tState = createClientOAuthState(OAuthProvider.telegram);

      expect(gState.startsWith('rt_google_'), isTrue);
      expect(lState.startsWith('rt_linkedin_'), isTrue);
      expect(tState.startsWith('rt_telegram_'), isTrue);
      expect(parseOAuthProviderFromState(gState), OAuthProvider.google);
      expect(parseOAuthProviderFromState(lState), OAuthProvider.linkedin);
      expect(parseOAuthProviderFromState(tState), OAuthProvider.telegram);
    });

    test('buildOAuthRedirectEndpointUri builds /auth/linkedin/login?redirect=true URI', () {
      final uri = buildOAuthRedirectEndpointUri(
        baseUrl: 'https://www.releasetoday.online/',
        path: '/auth/linkedin/login',
        redirectUri: 'https://www.releasetoday.online/auth/callback',
        state: 'rt_linkedin_1234',
      );
      expect(uri.host, 'www.releasetoday.online');
      expect(uri.path, '/auth/linkedin/login');
      expect(uri.queryParameters['redirect'], 'true');
      expect(
        uri.queryParameters['redirect_uri'],
        'https://www.releasetoday.online/auth/callback',
      );
      expect(uri.queryParameters['state'], 'rt_linkedin_1234');
    });

    test('validateOAuthCallbackInput allows Google and LinkedIn codes and rejects Telegram code flow', () {
      final now = 1760000000000;
      final googlePending = PendingOAuthRequest(
        provider: OAuthProvider.google,
        state: 'rt_google_abc',
        redirectUri: 'https://www.releasetoday.online/auth/callback',
        createdAtMs: now - 1000,
      );
      final ok = validateOAuthCallbackInput(
        code: 'uuid-1.uuid-2.uuid-3',
        state: 'rt_google_abc',
        pending: googlePending,
        nowMs: now,
      );
      expect(ok.ok, isTrue);
      expect(ok.provider, OAuthProvider.google);
      expect(ok.code, 'uuid-1.uuid-2.uuid-3');
      expect(ok.redirectUri, 'https://www.releasetoday.online/auth/callback');

      final linkedinPending = PendingOAuthRequest(
        provider: OAuthProvider.linkedin,
        state: 'rt_linkedin_def',
        redirectUri: 'https://www.releasetoday.online/auth/callback',
        createdAtMs: now - 1000,
      );
      final linkedinOk = validateOAuthCallbackInput(
        code: 'linkedin-code-456',
        state: 'rt_linkedin_def',
        pending: linkedinPending,
        nowMs: now,
      );
      expect(linkedinOk.ok, isTrue);
      expect(linkedinOk.provider, OAuthProvider.linkedin);
      expect(linkedinOk.code, 'linkedin-code-456');
      expect(
        linkedinOk.redirectUri,
        'https://www.releasetoday.online/auth/callback',
      );

      final telegramPending = PendingOAuthRequest(
        provider: OAuthProvider.telegram,
        state: 'rt_telegram_xyz',
        redirectUri: 'https://www.releasetoday.online/auth/callback',
        createdAtMs: now - 1000,
      );
      final rejected = validateOAuthCallbackInput(
        code: 'uuid-1.uuid-2.uuid-3',
        state: 'rt_telegram_xyz',
        pending: telegramPending,
        nowMs: now,
      );
      expect(rejected.ok, isFalse);
    });
  });
}
