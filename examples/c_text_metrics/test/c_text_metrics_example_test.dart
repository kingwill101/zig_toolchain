import 'package:c_text_metrics_example/c_text_metrics_example.dart';
import 'package:test/test.dart';

void main() {
  test('scanText reports aggregate metrics from package-owned C code', () {
    final result = scanText(
      'alpha_beta gamma-42\nthird line 99',
      options: const TextScanOptions(
        treatUnderscoreAsWord: true,
        treatHyphenAsWord: true,
      ),
    );

    expect(result.byteLength, equals(33));
    expect(result.lineCount, equals(2));
    expect(result.wordCount, equals(5));
    expect(result.whitespaceCount, equals(4));
    expect(result.digitCount, equals(4));
    expect(result.longestLineBytes, equals(19));
    expect(result.firstNonAsciiOffset, equals(-1));
    expect(result.lineEnding, equals(TextLineEnding.lf));
    expect(result.asciiOnly, isTrue);
    expect(result.endsWithNewline, isFalse);
    expect(result.hasTrailingWhitespace, isFalse);
  });

  test('scanText detects the first non-ASCII byte offset', () {
    final result = scanText('snowman ☃');

    expect(result.asciiOnly, isFalse);
    expect(result.firstNonAsciiOffset, equals(8));
    expect(result.wordCount, equals(1));
  });

  test('findSubstring supports case-sensitive and case-insensitive search', () {
    const text = 'alpha_beta gamma-42\nthird line 99';

    expect(findSubstring(text, 'gamma'), equals(11));
    expect(findSubstring(text, 'GAMMA'), equals(-1));
    expect(findSubstring(text, 'GAMMA', caseSensitive: false), equals(11));
  });
}
