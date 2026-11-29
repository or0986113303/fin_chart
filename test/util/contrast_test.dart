import 'dart:ui' show Color;

import 'package:fin_chart/models/indicator_config.dart';
import 'package:fin_chart/util/contrast.dart';
import 'package:flutter_test/flutter_test.dart';

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);

void main() {
  group('textColorOn', () {
    test('black on light fills, white on dark fills', () {
      expect(textColorOn(_white), _black);
      expect(textColorOn(const Color(0xFFFFEB3B)), _black);
      expect(textColorOn(const Color(0xFF2962FF)), _white);
      expect(textColorOn(const Color(0xFF9C27B0)), _white);
      expect(textColorOn(_black), _white);
    });

    test('every badge colour of the palette gets a defined text colour', () {
      for (final argb in IndicatorConfig.palette) {
        expect(textColorOn(Color(argb)), anyOf(_black, _white));
      }
    });
  });
}
