import 'package:fin_chart/models/pane_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parsePaneOrder', () {
    test('round-trips enum names', () {
      const order = [
        ChartPane.rsi,
        ChartPane.price,
        ChartPane.macd,
        ChartPane.volume,
        ChartPane.delta,
        ChartPane.mvrv,
        ChartPane.stablecoins,
        ChartPane.holders,
      ];
      expect(parsePaneOrder([for (final p in order) p.name]), order);
    });

    test('appends panes missing from the saved list', () {
      expect(parsePaneOrder(['macd', 'price']), [
        ChartPane.macd,
        ChartPane.price,
        ChartPane.volume,
        ChartPane.delta,
        ChartPane.rsi,
        ChartPane.mvrv,
        ChartPane.stablecoins,
        ChartPane.holders,
      ]);
    });

    test('unknown or repeated names give null', () {
      expect(parsePaneOrder(['price', 'kdj']), isNull);
      expect(parsePaneOrder(['price', 'price']), isNull);
    });
  });

  group('movePane', () {
    test('moves up and down by one position', () {
      const order = ChartPane.defaultOrder;
      expect(movePane(order, ChartPane.rsi, -1), [
        ChartPane.price,
        ChartPane.volume,
        ChartPane.rsi,
        ChartPane.delta,
        ChartPane.macd,
        ChartPane.mvrv,
        ChartPane.stablecoins,
        ChartPane.holders,
      ]);
      expect(movePane(order, ChartPane.price, 1), [
        ChartPane.volume,
        ChartPane.price,
        ChartPane.delta,
        ChartPane.rsi,
        ChartPane.macd,
        ChartPane.mvrv,
        ChartPane.stablecoins,
        ChartPane.holders,
      ]);
      // The input is not modified.
      expect(order, ChartPane.defaultOrder);
    });

    test('moving past either end gives null', () {
      const order = ChartPane.defaultOrder;
      expect(movePane(order, order.first, -1), isNull);
      expect(movePane(order, order.last, 1), isNull);
      expect(movePane(order, ChartPane.rsi, 0), isNull);
    });
  });

  test('isValidPaneOrder requires every pane exactly once', () {
    expect(isValidPaneOrder(ChartPane.defaultOrder), isTrue);
    expect(isValidPaneOrder(const [ChartPane.price]), isFalse);
    expect(
      isValidPaneOrder(const [
        ChartPane.price,
        ChartPane.price,
        ChartPane.delta,
        ChartPane.rsi,
        ChartPane.macd,
      ]),
      isFalse,
    );
  });

  test(
      'MVRV Z, the stablecoin pane (024), then the holder pane (029) come '
      'last by default', () {
    final order = ChartPane.defaultOrder;
    expect(order[order.length - 3], ChartPane.mvrv);
    expect(order[order.length - 2], ChartPane.stablecoins);
    expect(order.last, ChartPane.holders);
    expect(ChartPane.defaultOrder, hasLength(ChartPane.values.length));
  });
}
