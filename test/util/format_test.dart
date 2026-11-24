import 'package:fin_chart/util/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatPercent', () {
    test('two decimals with the sign', () {
      expect(formatPercent(2.346), '+2.35%');
      expect(formatPercent(-1.2), '-1.20%');
      expect(formatPercent(1250), '+1250.00%');
    });

    test('zero and values that round to zero are 0.00%', () {
      expect(formatPercent(0), '0.00%');
      expect(formatPercent(-0.004), '0.00%');
      expect(formatPercent(0.004), '0.00%');
    });
  });

  group('percentSign', () {
    test('sign of the rounded value', () {
      expect(percentSign(2.346), 1);
      expect(percentSign(-1.2), -1);
      expect(percentSign(0), 0);
      expect(percentSign(-0.004), 0);
      expect(percentSign(0.005), 1);
      expect(percentSign(1250), 1);
    });
  });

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
