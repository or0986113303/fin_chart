import 'package:fin_chart/util/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatVolume', () {
    test('small values keep up to two decimals', () {
      expect(formatVolume(0), '0');
      expect(formatVolume(12.346), '12.35');
      expect(formatVolume(0.5), '0.5');
      expect(formatVolume(999), '999');
    });

    test('uses K / M / B suffixes', () {
      expect(formatVolume(1500), '1.50K');
      expect(formatVolume(2345678), '2.35M');
      expect(formatVolume(7.2e9), '7.20B');
    });
  });

  group('formatSignedVolume', () {
    test('adds + to positive values only', () {
      expect(formatSignedVolume(1500), '+1.50K');
      expect(formatSignedVolume(0.5), '+0.5');
      expect(formatSignedVolume(-0.5), '-0.5');
      expect(formatSignedVolume(-2345678), '-2.35M');
      expect(formatSignedVolume(0), '0');
    });
  });
}
