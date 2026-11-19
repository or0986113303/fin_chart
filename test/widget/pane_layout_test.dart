import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PaneLayout', () {
    test('price on top: sub-panes stack below it', () {
      // Two sub-panes take 50% of 400 -> 100 each, price 200.
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 0,
      );
      expect(layout.priceTop, 0);
      expect(layout.priceHeight, 200);
      expect(layout.subPaneTop(0), 200);
      expect(layout.subPaneTop(1), 300);
      expect(layout.separators, [200, 300]);
    });

    test('price in the middle', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 1,
      );
      expect(layout.subPaneTop(0), 0);
      expect(layout.priceTop, 100);
      expect(layout.priceBottom, 300);
      expect(layout.subPaneTop(1), 300);
      expect(layout.separators, [100, 300]);
    });

    test('price at the bottom; out-of-range index is clamped', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 5,
      );
      expect(layout.pricePaneIndex, 2);
      expect(layout.subPaneTop(0), 0);
      expect(layout.subPaneTop(1), 100);
      expect(layout.priceTop, 200);
      expect(layout.separators, [100, 200]);
    });

    test('no sub-panes: price fills the plot', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 0,
        pricePaneIndex: 3,
      );
      expect(layout.priceTop, 0);
      expect(layout.priceHeight, 400);
      expect(layout.separators, isEmpty);
    });
  });
}
