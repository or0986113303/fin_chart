import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime utc(int day, [int hour = 0]) => DateTime.utc(2024, 11, day, hour);

ChartPoint point(int day, double price, [int hour = 0]) =>
    ChartPoint(utc(day, hour), price);

void main() {
  const waiting = Alert(
    repeat: AlertRepeat.once,
    watching: AlertSide.rising,
  );

  group('JSON', () {
    test('a horizontal line without an alert', () {
      const line = HorizontalLine(id: 'd1', price: 51000);
      expect(line.toJson(), {'id': 'd1', 'type': 'hline', 'price': 51000.0});
      expect(Drawing.fromJson(line.toJson()), line);
    });

    test('a horizontal line with an alert', () {
      const line = HorizontalLine(id: 'd1', price: 51000, alert: waiting);
      expect(line.toJson()['alert'], {
        'repeat': 'once',
        'state': 'waiting',
        'watching': 'rising',
        'lastFired': null,
      });
      expect(Drawing.fromJson(line.toJson()), line);
    });

    test('a trend line without and with an alert', () {
      final line = TrendLine(
        id: 'd2',
        a: point(24, 50000),
        b: point(25, 52000),
      );
      expect(line.toJson(), {
        'id': 'd2',
        'type': 'trend',
        'a': {'t': utc(24).millisecondsSinceEpoch, 'p': 50000.0},
        'b': {'t': utc(25).millisecondsSinceEpoch, 'p': 52000.0},
      });
      expect(Drawing.fromJson(line.toJson()), line);
      final fired = line.withAlert(
        Alert(
          repeat: AlertRepeat.everyTime,
          watching: AlertSide.falling,
          lastFired: utc(25, 3),
        ),
      );
      expect(Drawing.fromJson(fired.toJson()), fired);
    });

    test('times are read back as UTC', () {
      final line = TrendLine(id: 'd1', a: point(1, 1), b: point(2, 2));
      final read = Drawing.fromJson(line.toJson())! as TrendLine;
      expect(read.a.time.isUtc, isTrue);
    });

    test('unreadable entries give null', () {
      for (final json in <Object?>[
        null,
        'd1',
        <String, Object?>{},
        {'id': 'd1', 'type': 'circle', 'price': 1},
        {'id': 'd1', 'type': 'hline'},
        {'id': 'd1', 'type': 'hline', 'price': 'x'},
        {'id': 'd1', 'type': 'hline', 'price': 0},
        {'id': 'd1', 'type': 'hline', 'price': -5},
        {'id': 'x1', 'type': 'hline', 'price': 1},
        {'id': 'd0', 'type': 'hline', 'price': 1},
        {'type': 'hline', 'price': 1},
        {
          'id': 'd1',
          'type': 'trend',
          'a': {'t': 1, 'p': 1},
        },
        {
          'id': 'd1',
          'type': 'trend',
          'a': {'t': 1, 'p': 1},
          'b': {'t': 'x', 'p': 1},
        },
        {
          'id': 'd1',
          'type': 'trend',
          'a': {'t': 1, 'p': 1},
          'b': {'t': 1, 'p': 2},
        },
      ]) {
        expect(Drawing.fromJson(json), isNull, reason: '$json');
      }
    });

    test('an unreadable alert is dropped and the line kept', () {
      for (final alert in <Object?>[
        'once',
        <String, Object?>{},
        {'repeat': 'sometimes', 'state': 'waiting'},
        {'repeat': 'once', 'state': 'sleeping'},
        {'repeat': 'once', 'state': 'waiting', 'watching': 'up'},
        {'repeat': 'once', 'state': 'waiting', 'lastFired': 'x'},
      ]) {
        final read = Drawing.fromJson({
          'id': 'd3',
          'type': 'hline',
          'price': 10,
          'alert': alert,
        });
        expect(read, const HorizontalLine(id: 'd3', price: 10),
            reason: '$alert');
      }
    });

    test('every alert state round trips', () {
      for (final repeat in AlertRepeat.values) {
        for (final state in AlertState.values) {
          for (final side in [null, ...AlertSide.values]) {
            final alert = Alert(
              repeat: repeat,
              state: state,
              watching: side,
              lastFired: side == null ? null : utc(3, 4),
            );
            expect(Alert.fromJson(alert.toJson()), alert);
          }
        }
      }
    });
  });

  group('validity', () {
    test('prices must be finite and above zero', () {
      expect(ChartPoint.isValidPrice(1e-8), isTrue);
      for (final price in [0.0, -1.0, double.nan, double.infinity]) {
        expect(ChartPoint.isValidPrice(price), isFalse, reason: '$price');
        expect(HorizontalLine(price: price).isValid, isFalse);
        expect(
          TrendLine(a: point(1, 1), b: ChartPoint(utc(2), price)).isValid,
          isFalse,
        );
      }
      expect(const HorizontalLine(price: 3).isValid, isTrue);
    });

    test('trend line points are put in time order', () {
      final line = TrendLine(a: point(5, 10), b: point(2, 20));
      expect(line.a, point(2, 20));
      expect(line.b, point(5, 10));
      expect(line.isValid, isTrue);
    });

    test('a trend line with equal times is not valid', () {
      expect(TrendLine(a: point(2, 10), b: point(2, 20)).isValid, isFalse);
    });
  });

  group('ids', () {
    test('isDrawingId accepts d<n> only', () {
      for (final id in ['d1', 'd9', 'd10', 'd12345']) {
        expect(isDrawingId(id), isTrue, reason: id);
      }
      for (final id in ['', 'd', 'd0', 'd01', 'D1', 'g1', 'd-1', 'd1a']) {
        expect(isDrawingId(id), isFalse, reason: id);
      }
    });

    test('nextDrawingId is d1 for none, one above the highest', () {
      expect(nextDrawingId(const []), 'd1');
      expect(
        nextDrawingId(const [
          HorizontalLine(id: 'd1', price: 1),
          HorizontalLine(id: 'd7', price: 1),
          HorizontalLine(id: 'd3', price: 1),
        ]),
        'd8',
      );
    });

    test('gaps are not reused', () {
      expect(
        nextDrawingId(const [HorizontalLine(id: 'd4', price: 1)]),
        'd5',
      );
    });
  });

  group('moving', () {
    test('a horizontal line moves in price only', () {
      const line = HorizontalLine(id: 'd1', price: 100);
      expect(
        line.moveBy(const Duration(hours: 3), 5),
        const HorizontalLine(id: 'd1', price: 105),
      );
    });

    test('a trend line moves both points by the same time and price', () {
      final line = TrendLine(id: 'd2', a: point(1, 10), b: point(2, 20));
      expect(
        line.moveBy(const Duration(hours: 6), -2),
        TrendLine(id: 'd2', a: point(1, 8, 6), b: point(2, 18, 6)),
      );
    });

    test('withEnd moves one end and keeps the time order', () {
      final line = TrendLine(id: 'd2', a: point(2, 10), b: point(4, 20));
      expect(
        line.withEnd(1, point(5, 30)),
        TrendLine(id: 'd2', a: point(2, 10), b: point(5, 30)),
      );
      expect(
        line.withEnd(0, point(3, 15)),
        TrendLine(id: 'd2', a: point(3, 15), b: point(4, 20)),
      );
      final crossed = line.withEnd(0, point(6, 5));
      expect(crossed.a, point(4, 20));
      expect(crossed.b, point(6, 5));
    });

    test('a move makes the alert watch its side anew', () {
      const alert = Alert(
        repeat: AlertRepeat.once,
        state: AlertState.triggered,
        watching: AlertSide.falling,
      );
      const line = HorizontalLine(id: 'd1', price: 100, alert: alert);
      final moved = line.moveBy(Duration.zero, 1);
      expect(moved.alert!.watching, isNull);
      expect(moved.alert!.state, AlertState.triggered);
      final trend = TrendLine(
        id: 'd2',
        a: point(1, 10),
        b: point(2, 20),
        alert: alert,
      );
      expect(trend.moveBy(Duration.zero, 1).alert!.watching, isNull);
      expect(trend.withEnd(1, point(3, 30)).alert!.watching, isNull);
    });
  });
}
