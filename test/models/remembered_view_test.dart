import 'package:fin_chart/models/remembered_view.dart';
import 'package:fin_chart/widgets/chart_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChartKey', () {
    test('storageKey is view.<symbol>.<interval>', () {
      expect(const ChartKey('BTCUSDT', '4h').storageKey, 'view.BTCUSDT.4h');
    });

    test('parseStorageKey reads back a storage key', () {
      expect(
        ChartKey.parseStorageKey('view.BTCUSDT.4h'),
        const ChartKey('BTCUSDT', '4h'),
      );
    });

    test('parseStorageKey splits on the last dot', () {
      expect(
        ChartKey.parseStorageKey('view.A.B.1d'),
        const ChartKey('A.B', '1d'),
      );
    });

    test('parseStorageKey rejects keys without both parts', () {
      for (final key in [
        'view.',
        'view.BTCUSDT',
        'view.BTCUSDT.',
        'view..4h',
        'setup.BTCUSDT',
        'BTCUSDT.4h',
        '',
      ]) {
        expect(ChartKey.parseStorageKey(key), isNull, reason: key);
      }
    });

    test('equality compares symbol and interval', () {
      expect(const ChartKey('A', '1h'), const ChartKey('A', '1h'));
      expect(
        const ChartKey('A', '1h').hashCode,
        const ChartKey('A', '1h').hashCode,
      );
      expect(const ChartKey('A', '1h'), isNot(const ChartKey('A', '4h')));
      expect(const ChartKey('A', '1h'), isNot(const ChartKey('B', '1h')));
    });
  });

  group('RememberedView', () {
    final time = DateTime.utc(2024, 3, 1, 8);

    test('minVisible equals ChartViewport.minVisible', () {
      expect(RememberedView.minVisible, ChartViewport.minVisible);
    });

    test('atNewest is 120 candles at the newest candle', () {
      expect(RememberedView.atNewest.visible, 120);
      expect(RememberedView.atNewest.lastTime, isNull);
      expect(RememberedView.atNewest.rightGap, 0);
    });

    test('a view at the newest candle survives a JSON round trip', () {
      const view = RememberedView(visible: 40.5, rightGap: 3.25);
      expect(view.toJson(), {'v': 1, 'visible': 40.5, 'rightGap': 3.25});
      expect(RememberedView.fromJson(view.toJson()), view);
    });

    test('a scrolled-back view survives a JSON round trip', () {
      final view = RememberedView(visible: 40, lastTime: time);
      expect(view.toJson(), {
        'v': 1,
        'visible': 40.0,
        'rightGap': 0.0,
        'lastTime': time.millisecondsSinceEpoch,
      });
      final read = RememberedView.fromJson(view.toJson());
      expect(read, view);
      expect(read!.lastTime!.isUtc, isTrue);
    });

    test('integer numbers are accepted', () {
      expect(
        RememberedView.fromJson({'v': 1, 'visible': 40, 'rightGap': 2}),
        const RememberedView(visible: 40, rightGap: 2),
      );
    });

    test('a rightGap next to a lastTime is read as 0', () {
      expect(
        RememberedView.fromJson({
          'v': 1,
          'visible': 40,
          'rightGap': 5,
          'lastTime': time.millisecondsSinceEpoch,
        }),
        RememberedView(visible: 40, lastTime: time),
      );
    });

    test('unreadable values give null', () {
      final ms = time.millisecondsSinceEpoch;
      final cases = <Object?>[
        null,
        'text',
        [1, 2],
        {'visible': 40},
        {'v': 2, 'visible': 40},
        {'v': '1', 'visible': 40},
        {'v': 1},
        {'v': 1, 'visible': 'many'},
        {'v': 1, 'visible': 9.9},
        {'v': 1, 'visible': double.nan},
        {'v': 1, 'visible': double.infinity},
        {'v': 1, 'visible': 40, 'rightGap': -1},
        {'v': 1, 'visible': 40, 'rightGap': double.nan},
        {'v': 1, 'visible': 40, 'rightGap': 'none'},
        {'v': 1, 'visible': 40, 'lastTime': '2024-03-01'},
        {'v': 1, 'visible': 40, 'lastTime': ms + 0.5},
      ];
      for (final json in cases) {
        expect(RememberedView.fromJson(json), isNull, reason: '$json');
      }
    });

    test('equality compares every field', () {
      final a = RememberedView(visible: 40, lastTime: time);
      expect(a, RememberedView(visible: 40, lastTime: time));
      expect(a.hashCode, RememberedView(visible: 40, lastTime: time).hashCode);
      expect(a, isNot(RememberedView(visible: 41, lastTime: time)));
      expect(a, isNot(const RememberedView(visible: 40)));
      expect(
        const RememberedView(visible: 40, rightGap: 1),
        isNot(const RememberedView(visible: 40)),
      );
    });
  });
}
