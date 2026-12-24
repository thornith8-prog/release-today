import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/models/models.dart';
import 'package:release_today/utils/reading_utils.dart';

void main() {
  group('reading_utils', () {
    test('ReaderFontSize maps keys and body sizes cleanly', () {
      expect(ReaderFontSizeX.fromKey('sm'), ReaderFontSize.sm);
      expect(ReaderFontSizeX.fromKey('md'), ReaderFontSize.md);
      expect(ReaderFontSizeX.fromKey('lg'), ReaderFontSize.lg);
      expect(ReaderFontSizeX.fromKey('unknown'), ReaderFontSize.md);
      expect(ReaderFontSize.sm.bodyFontSize, lessThan(ReaderFontSize.md.bodyFontSize));
      expect(ReaderFontSize.lg.bodyFontSize, greaterThan(ReaderFontSize.md.bodyFontSize));
    });

    test('estimateReadingMinutes supports short, long English, and Khmer text', () {
      expect(estimateReadingMinutes(const ArticleData(title: 'Short')), 1);

      final longEnglish = List<String>.filled(620, 'word').join(' ');
      expect(
        estimateReadingMinutes(ArticleData(title: 'Long', summary: longEnglish)),
        3,
      );

      final khmerText = List<String>.filled(120, 'ព័ត៌មានកម្ពុជាប្រចាំថ្ងៃ').join();
      expect(
        estimateReadingMinutes(ArticleData(title: 'ព័ត៌មាន', summary: khmerText)),
        greaterThanOrEqualTo(3),
      );
    });
  });
}
