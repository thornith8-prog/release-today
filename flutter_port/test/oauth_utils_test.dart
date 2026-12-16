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

  group('buildOAuthLoginRedirectUri', () {
    test('always sets redirect=true along with redirect_uri and state', () {
      final uri = buildOAuthLoginRedirectUri(
        apiBase: 'https://www.releasetoday.online/api',
        path: '/auth/google/login',
        redirectUri: 'https://www.releasetoday.online/auth/callback',
        state: 'rt_google_123',
        prompt: 'select_account',
      );
      expect(uri.queryParameters['redirect'], 'true');
      expect(
        uri.queryParameters['redirect_uri'],
        'https://www.releasetoday.online/auth/callback',
      );
      expect(uri.queryParameters['state'], 'rt_google_123');
      expect(uri.queryParameters['prompt'], 'select_account');
    });
  });
}
