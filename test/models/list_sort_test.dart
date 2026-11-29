import 'package:fin_chart/models/list_sort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ListSort', () {
    test('every value has its storage form and parses back', () {
      final forms = [for (final sort in ListSort.values) sort.storageForm];
      expect(forms, [
        'manual',
        'name-asc',
        'name-desc',
        'price-asc',
        'price-desc',
        'change-asc',
        'change-desc',
      ]);
      for (final sort in ListSort.values) {
        expect(ListSort.parse(sort.storageForm), sort);
      }
    });

    test('unknown text parses to null', () {
      for (final text in ['', 'Manual', 'name', 'name-up', 'volume-asc']) {
        expect(ListSort.parse(text), isNull, reason: text);
      }
    });

    test('the direction is ignored for the manual order', () {
      expect(const ListSort(null, descending: true), ListSort.manual);
      expect(
        const ListSort(null, descending: true).hashCode,
        ListSort.manual.hashCode,
      );
      expect(
        const ListSort(SortKey.name),
        isNot(const ListSort(SortKey.name, descending: true)),
      );
    });
  });

  group('sortSymbols', () {
    const manual = ['ETHUSDT', 'btcusdt', 'SOLUSDT', 'ADAUSDT'];
    const prices = {
      'ETHUSDT': 3000.0,
      'btcusdt': 50000.0,
      'SOLUSDT': 150.0,
      'ADAUSDT': 0.5,
    };
    const changes = {
      'ETHUSDT': 1.0,
      'btcusdt': 3.0,
      'SOLUSDT': -1.0,
      'ADAUSDT': 0.0,
    };

    List<String> sorted(
      ListSort sort, {
      List<String> list = manual,
      Map<String, double> prices = prices,
      Map<String, double> changes = changes,
    }) =>
        sortSymbols(list, sort, prices, changes);

    test('the manual order returns the input unchanged', () {
      expect(sorted(ListSort.manual), manual);
    });

    test('listing keys sort by the shown symbol, not the key (018)', () {
      expect(
        sorted(
          const ListSort(SortKey.name),
          list: [
            'bybit-spot:KASUSDT',
            'ETHUSDT',
            'coinbase-spot:BTC-USD',
            'hyperliquid-perpetual:kPEPE',
          ],
        ),
        [
          'coinbase-spot:BTC-USD',
          'ETHUSDT',
          'bybit-spot:KASUSDT',
          'hyperliquid-perpetual:kPEPE',
        ],
      );
    });

    test('names are compared ignoring case', () {
      expect(sorted(const ListSort(SortKey.name)), [
        'ADAUSDT',
        'btcusdt',
        'ETHUSDT',
        'SOLUSDT',
      ]);
      expect(sorted(const ListSort(SortKey.name, descending: true)), [
        'SOLUSDT',
        'ETHUSDT',
        'btcusdt',
        'ADAUSDT',
      ]);
    });

    test('by price in both directions', () {
      expect(sorted(const ListSort(SortKey.price)), [
        'ADAUSDT',
        'SOLUSDT',
        'ETHUSDT',
        'btcusdt',
      ]);
      expect(sorted(const ListSort(SortKey.price, descending: true)), [
        'btcusdt',
        'ETHUSDT',
        'SOLUSDT',
        'ADAUSDT',
      ]);
    });

    test('by change in both directions', () {
      expect(sorted(const ListSort(SortKey.change)), [
        'SOLUSDT',
        'ADAUSDT',
        'ETHUSDT',
        'btcusdt',
      ]);
      expect(sorted(const ListSort(SortKey.change, descending: true)), [
        'btcusdt',
        'ETHUSDT',
        'ADAUSDT',
        'SOLUSDT',
      ]);
    });

    test('ties keep the manual order in both directions', () {
      const same = {'ETHUSDT': 1.0, 'btcusdt': 1.0, 'SOLUSDT': 1.0};
      const list = ['ETHUSDT', 'btcusdt', 'SOLUSDT'];
      for (final descending in [false, true]) {
        final sort = ListSort(SortKey.change, descending: descending);
        expect(sorted(sort, list: list, changes: same), list);
      }
    });

    test('symbols without a value come last, in manual order', () {
      const partial = {'SOLUSDT': 2.0, 'ADAUSDT': 1.0};
      expect(sorted(const ListSort(SortKey.change), changes: partial), [
        'ADAUSDT',
        'SOLUSDT',
        'ETHUSDT',
        'btcusdt',
      ]);
      expect(
        sorted(
          const ListSort(SortKey.change, descending: true),
          changes: partial,
        ),
        ['SOLUSDT', 'ADAUSDT', 'ETHUSDT', 'btcusdt'],
      );
      expect(
        sorted(
          const ListSort(SortKey.price, descending: true),
          prices: const {'ADAUSDT': 1.0},
        ),
        ['ADAUSDT', 'ETHUSDT', 'btcusdt', 'SOLUSDT'],
      );
    });

    test('the input list is not changed', () {
      final list = List.of(manual);
      sortSymbols(list, const ListSort(SortKey.name), prices, changes);
      expect(list, manual);
    });

    test('SC-004: sorting 200 symbols by change takes under 100 ms', () {
      final list = [for (var i = 0; i < 200; i++) 'S${i}USDT'];
      final values = {
        for (var i = 0; i < 200; i++) list[i]: ((i * 37) % 200) - 100.0,
      };
      final watch = Stopwatch()..start();
      final result = sortSymbols(
        list,
        const ListSort(SortKey.change, descending: true),
        const {},
        values,
      );
      watch.stop();
      expect(result, hasLength(200));
      expect(values[result.first], 99.0);
      expect(watch.elapsedMilliseconds, lessThan(100));
    });
  });
}
