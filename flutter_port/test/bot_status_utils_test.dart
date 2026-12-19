import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/utils/bot_status_utils.dart';

void main() {
  group('isBotServiceComingSoonStatus', () {
    test('returns true for HTTP 500 and 502', () {
      expect(isBotServiceComingSoonStatus(500), isTrue);
      expect(isBotServiceComingSoonStatus(502), isTrue);
    });

    test('returns false for other statuses and null', () {
      expect(isBotServiceComingSoonStatus(200), isFalse);
      expect(isBotServiceComingSoonStatus(401), isFalse);
      expect(isBotServiceComingSoonStatus(404), isFalse);
      expect(isBotServiceComingSoonStatus(503), isFalse);
      expect(isBotServiceComingSoonStatus(null), isFalse);
    });
  });
}
