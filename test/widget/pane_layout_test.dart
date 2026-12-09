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

  group('PaneLayout with shares (028)', () {
    test('price on top: unequal sub-panes', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 0,
        subShares: const [0.1, 0.3],
      );
      expect(layout.priceHeight, closeTo(240, 1e-9));
      expect(layout.subPaneHeight(0), closeTo(40, 1e-9));
      expect(layout.subPaneHeight(1), closeTo(120, 1e-9));
      expect(layout.subPaneTop(0), closeTo(240, 1e-9));
      expect(layout.subPaneTop(1), closeTo(280, 1e-9));
      expect(layout.separators, [closeTo(240, 1e-9), closeTo(280, 1e-9)]);
    });

    test('price in the middle', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 1,
        subShares: const [0.1, 0.3],
      );
      expect(layout.subPaneTop(0), 0);
      expect(layout.priceTop, closeTo(40, 1e-9));
      expect(layout.priceBottom, closeTo(280, 1e-9));
      expect(layout.subPaneTop(1), closeTo(280, 1e-9));
      expect(layout.separators, [closeTo(40, 1e-9), closeTo(280, 1e-9)]);
    });

    test('price at the bottom', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 2,
        subShares: const [0.1, 0.3],
      );
      expect(layout.subPaneTop(1), closeTo(40, 1e-9));
      expect(layout.priceTop, closeTo(160, 1e-9));
      expect(layout.priceBottom, closeTo(400, 1e-9));
    });

    test('the panes fill the plot (L2)', () {
      final layout = PaneLayout(
        plotHeight: 517,
        subPaneCount: 3,
        pricePaneIndex: 1,
        subShares: const [0.13, 0.21, 0.08],
      );
      final total = layout.priceHeight +
          layout.subPaneHeight(0) +
          layout.subPaneHeight(1) +
          layout.subPaneHeight(2);
      expect(total, closeTo(517, 1e-9));
      expect(
          layout.subPaneTop(2) + layout.subPaneHeight(2), closeTo(517, 1e-9));
    });

    test('without shares every sub-pane has the default height', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 0,
      );
      expect(layout.subPaneHeight(0), 100);
      expect(layout.subPaneHeight(1), 100);
    });

    test('shares of the wrong length are ignored', () {
      final layout = PaneLayout(
        plotHeight: 400,
        subPaneCount: 2,
        pricePaneIndex: 0,
        subShares: const [0.1],
      );
      expect(layout.priceHeight, 200);
      expect(layout.subPaneHeight(0), 100);
    });
  });

  group('borderAt (028, research D6, D12)', () {
    final layout = PaneLayout(
      plotHeight: 400,
      subPaneCount: 2,
      pricePaneIndex: 0,
    );

    test('12 px above and below each separator', () {
      expect(PaneLayout.borderZone, 12);
      expect(layout.borderAt(200), 0);
      expect(layout.borderAt(188), 0);
      expect(layout.borderAt(212), 0);
      expect(layout.borderAt(187), isNull);
      expect(layout.borderAt(213), isNull);
      expect(layout.borderAt(300), 1);
      expect(layout.borderAt(289), 1);
      expect(layout.borderAt(311), 1);
      expect(layout.borderAt(150), isNull);
    });

    test('the plot top and bottom are not borders', () {
      expect(layout.borderAt(0), isNull);
      expect(layout.borderAt(400), isNull);
    });

    test('no sub-pane, no border', () {
      final single = PaneLayout(
        plotHeight: 400,
        subPaneCount: 0,
        pricePaneIndex: 0,
      );
      expect(single.borderAt(200), isNull);
      expect(single.borderAt(0), isNull);
    });

    test('upperOnly keeps only the 12 px above', () {
      expect(layout.borderAt(194, upperOnly: {0}), 0);
      expect(layout.borderAt(200, upperOnly: {0}), 0);
      expect(layout.borderAt(206, upperOnly: {0}), isNull);
      // Another separator is not affected.
      expect(layout.borderAt(306, upperOnly: {0}), 1);
    });
  });
}
