import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  group('Fibonacci retracement', () {
    FibRetracement fib(ChartPoint first, ChartPoint second) =>
        FibRetracement(id: 'd3', first: first, second: second);

    /// The level prices of [f] by ratio.
    Map<double, double> pricesOf(FibRetracement f) => {
          for (final level in f.levels) level.ratio: level.price,
        };

    test('JSON keeps the points as set, under first and second', () {
      final f = fib(point(25, 52000), point(24, 50000));
      expect(f.toJson(), {
        'id': 'd3',
        'type': 'fib',
        'first': {'t': utc(25).millisecondsSinceEpoch, 'p': 52000.0},
        'second': {'t': utc(24).millisecondsSinceEpoch, 'p': 50000.0},
      });
      final read = Drawing.fromJson(f.toJson());
      expect(read, f);
      read as FibRetracement;
      expect(read.first, point(25, 52000));
      expect(read.second, point(24, 50000));
    });

    test('the points are never reordered by time', () {
      final f = fib(point(25, 52000), point(24, 50000));
      expect(f.first, point(25, 52000));
      expect(f.second, point(24, 50000));
      expect(f.start, utc(24));
      expect(f.end, utc(25));
    });

    test('has no alert; an alert member in its JSON is ignored', () {
      final f = fib(point(24, 50000), point(25, 52000));
      expect(f.alert, isNull);
      final json = {
        ...f.toJson(),
        'alert': {'repeat': 'once', 'state': 'waiting'},
      };
      final read = Drawing.fromJson(json);
      expect(read, f);
      expect(read!.alert, isNull);
    });

    test('unreadable entries are null', () {
      final good = fib(point(24, 50000), point(25, 52000)).toJson();
      expect(Drawing.fromJson({...good}..remove('first')), isNull);
      expect(Drawing.fromJson({...good, 'second': 'x'}), isNull);
      expect(
        Drawing.fromJson({
          ...good,
          'second': {'t': utc(24).millisecondsSinceEpoch, 'p': 51000.0},
        }),
        isNull,
        reason: 'equal moments',
      );
      expect(
        Drawing.fromJson({
          ...good,
          'first': {'t': utc(24).millisecondsSinceEpoch, 'p': -1.0},
        }),
        isNull,
      );
    });

    test('validity: different moments and valid prices; equal prices allowed',
        () {
      expect(fib(point(24, 50000), point(25, 52000)).isValid, isTrue);
      expect(fib(point(24, 50000), point(25, 50000)).isValid, isTrue);
      expect(fib(point(24, 50000), point(24, 52000)).isValid, isFalse);
      expect(fib(point(24, 0), point(25, 52000)).isValid, isFalse);
      expect(
        fib(point(24, 50000), point(25, double.nan)).isValid,
        isFalse,
      );
    });

    test('eleven ratios in order', () {
      expect(fibRatios, [
        0,
        0.236,
        0.382,
        0.5,
        0.618,
        0.786,
        1,
        1.618,
        2.618,
        3.618,
        4.618,
      ]);
    });

    test('levels of a rise from 50 000 to 52 000 (spec US1)', () {
      final levels = pricesOf(fib(point(24, 50000), point(25, 52000)));
      final expected = <double, double>{
        0.0: 52000.0,
        0.236: 51528.0,
        0.382: 51236.0,
        0.5: 51000.0,
        0.618: 50764.0,
        0.786: 50428.0,
        1.0: 50000.0,
        1.618: 48764.0,
        2.618: 46764.0,
        3.618: 44764.0,
        4.618: 42764.0,
      };
      expect(levels.keys, expected.keys);
      for (final entry in expected.entries) {
        expect(levels[entry.key], closeTo(entry.value, 1e-6),
            reason: 'ratio ${entry.key}');
      }
    });

    test('levels of a fall: retracements read upwards, extensions above', () {
      final levels = pricesOf(fib(point(24, 52000), point(25, 50000)));
      expect(levels[0], closeTo(50000, 1e-6));
      expect(levels[0.618], closeTo(51236, 1e-6));
      expect(levels[1], closeTo(52000, 1e-6));
      expect(levels[4.618], closeTo(59236, 1e-6));
    });

    test('a flat range puts every level on one price', () {
      final f = fib(point(24, 50000), point(25, 50000));
      expect(f.levels, hasLength(11));
      for (final level in f.levels) {
        expect(level.price, 50000);
      }
    });

    test('levels at zero or below are left out', () {
      // 20 000 -> 50 000: level r is 50 000 - r * 30 000, so 1.618 is still
      // at 1 460 and 2.618 and up are below zero.
      final levels = pricesOf(fib(point(24, 20000), point(25, 50000)));
      expect(levels.keys, [0, 0.236, 0.382, 0.5, 0.618, 0.786, 1, 1.618]);
      expect(levels[1.618], closeTo(1460, 1e-6));
      // A fall keeps all of them.
      expect(fib(point(24, 50000), point(25, 20000)).levels, hasLength(11));
    });

    test('moveBy moves both points; withEnd replaces one without reordering',
        () {
      final f = fib(point(24, 50000), point(25, 52000));
      expect(
        f.moveBy(const Duration(days: 1), 100),
        fib(point(25, 50100), point(26, 52100)),
      );
      expect(
        f.withEnd(0, point(26, 49000)),
        fib(point(26, 49000), point(25, 52000)),
      );
      expect(
        f.withEnd(1, point(23, 53000)),
        fib(point(24, 50000), point(23, 53000)),
      );
      expect(f.withId('d9').id, 'd9');
    });

    test('the stored form of lines is unchanged', () {
      const line = HorizontalLine(id: 'd1', price: 51000);
      expect(line.toJson().keys, ['id', 'type', 'price']);
      final trend = TrendLine(id: 'd2', a: point(24, 1), b: point(25, 2));
      expect(trend.toJson().keys, ['id', 'type', 'a', 'b']);
    });
  });

  group('text note', () {
    TextNote note(String text, [ChartPoint? at]) =>
        TextNote(id: 'd4', at: at ?? point(24, 51000), text: text);

    test('JSON under at and text', () {
      final n = note('breakout');
      expect(n.toJson(), {
        'id': 'd4',
        'type': 'text',
        'at': {'t': utc(24).millisecondsSinceEpoch, 'p': 51000.0},
        'text': 'breakout',
      });
      expect(Drawing.fromJson(n.toJson()), n);
    });

    test('line breaks are kept', () {
      final n = note('first line\nsecond line');
      final read = Drawing.fromJson(n.toJson())! as TextNote;
      expect(read.text, 'first line\nsecond line');
    });

    test('has no alert; an alert member in its JSON is ignored', () {
      final n = note('breakout');
      expect(n.alert, isNull);
      final read = Drawing.fromJson({
        ...n.toJson(),
        'alert': {'repeat': 'once', 'state': 'waiting'},
      });
      expect(read, n);
      expect(read!.alert, isNull);
    });

    test('unreadable entries are null', () {
      final good = note('breakout').toJson();
      expect(Drawing.fromJson({...good}..remove('at')), isNull);
      expect(Drawing.fromJson({...good}..remove('text')), isNull);
      expect(Drawing.fromJson({...good, 'text': 5}), isNull);
      expect(Drawing.fromJson({...good, 'text': '   '}), isNull);
      expect(Drawing.fromJson({...good, 'text': 'x' * 101}), isNull);
      expect(
        Drawing.fromJson({
          ...good,
          'at': {'t': utc(24).millisecondsSinceEpoch, 'p': 0.0},
        }),
        isNull,
      );
    });

    test('validity: trimmed text not empty, at most 100 characters', () {
      expect(TextNote.maxLength, 100);
      expect(note('breakout').isValid, isTrue);
      expect(note('').isValid, isFalse);
      expect(note('  \n ').isValid, isFalse);
      expect(note('x' * 100).isValid, isTrue);
      expect(note('x' * 101).isValid, isFalse);
      expect(note('ok', point(24, -1)).isValid, isFalse);
    });

    test('an emoji or a combined character counts once', () {
      const thumb = '\u{1F44D}';
      const accented = 'é';
      expect(note(thumb * 100).isValid, isTrue);
      expect(note(thumb * 101).isValid, isFalse);
      expect(note(accented * 100).isValid, isTrue);
      expect(note(accented * 101).isValid, isFalse);
    });

    test('moveBy moves the anchor; withText keeps id and anchor', () {
      final n = note('breakout');
      expect(
        n.moveBy(const Duration(days: 1), 100),
        note('breakout', point(25, 51100)),
      );
      final edited = n.withText('false breakout');
      expect(edited, note('false breakout'));
      expect(edited.id, 'd4');
      expect(edited.at, n.at);
      expect(n.withId('d9').id, 'd9');
      expect(note('a') == note('b'), isFalse);
    });
  });

  group('DrawingStyle', () {
    const blue = 0xFF42A5F5;

    test('the default of each kind is today\'s look', () {
      for (final kind in [DrawingKind.hline, DrawingKind.trend]) {
        expect(
          DrawingStyle.defaultFor(kind),
          const DrawingStyle(color: blue, size: 0),
        );
      }
      expect(
        DrawingStyle.defaultFor(DrawingKind.fib),
        const DrawingStyle(color: blue, size: 0),
      );
      expect(
        DrawingStyle.defaultFor(DrawingKind.text),
        const DrawingStyle(color: blue, size: 1),
      );
      expect(lineWidths[0], 1.2);
      expect(noteFontSizes[1], 12);
    });

    test('the offered values', () {
      expect(drawingColors, [blue, ...IndicatorConfig.palette]);
      expect(drawingColors, hasLength(9));
      expect(drawingColors.toSet(), hasLength(9), reason: 'distinct');
      expect(lineWidths, [1.2, 2, 3, 4]);
      expect(noteFontSizes, [10, 12, 14, 18]);
    });

    test('no offered colour equals the chart background', () {
      final background = ColorScheme.fromSeed(
        seedColor: const Color(0xFF2962FF),
        brightness: Brightness.dark,
      ).surface;
      for (final color in drawingColors) {
        expect(Color(color), isNot(background));
      }
    });

    test('JSON round trip', () {
      const style = DrawingStyle(color: 0xFFE91E63, size: 3);
      expect(style.toJson(), {'color': 0xFFE91E63, 'size': 3});
      for (final kind in DrawingKind.values) {
        expect(DrawingStyle.fromJson(style.toJson(), kind), style);
      }
    });

    test('an unreadable part takes the kind\'s default, the other is kept', () {
      const kind = DrawingKind.text;
      final fallback = DrawingStyle.defaultFor(kind);
      expect(
        DrawingStyle.fromJson({'color': 0xFF123456, 'size': 2}, kind),
        DrawingStyle(color: fallback.color, size: 2),
      );
      expect(
        DrawingStyle.fromJson({'color': 0xFFE91E63, 'size': 4}, kind),
        DrawingStyle(color: 0xFFE91E63, size: fallback.size),
      );
      expect(
        DrawingStyle.fromJson({'color': 0xFFE91E63, 'size': -1}, kind),
        DrawingStyle(color: 0xFFE91E63, size: fallback.size),
      );
      expect(
        DrawingStyle.fromJson({'color': '0xFFE91E63', 'size': 1.0}, kind),
        fallback,
      );
      expect(DrawingStyle.fromJson({'size': 2}, kind).size, 2);
      expect(DrawingStyle.fromJson({'color': 0xFFE91E63}, kind).size, 1);
      expect(DrawingStyle.fromJson(null, kind), fallback);
      expect(DrawingStyle.fromJson('red', kind), fallback);
      expect(
        DrawingStyle.fromJson(null, DrawingKind.trend),
        DrawingStyle.defaultFor(DrawingKind.trend),
      );
    });

    test('equality and copyWith', () {
      const a = DrawingStyle(color: 0xFFE91E63, size: 2);
      expect(a, const DrawingStyle(color: 0xFFE91E63, size: 2));
      expect(
          a.hashCode, const DrawingStyle(color: 0xFFE91E63, size: 2).hashCode);
      expect(a == const DrawingStyle(color: 0xFFE91E63, size: 1), isFalse);
      expect(a == const DrawingStyle(color: 0xFF4CAF50, size: 2), isFalse);
      expect(
          a.copyWith(size: 0), const DrawingStyle(color: 0xFFE91E63, size: 0));
      expect(a.copyWith(color: 0xFF4CAF50).size, 2);
    });
  });

  group('Drawing style', () {
    const red = DrawingStyle(color: 0xFFE91E63, size: 3);
    final drawings = <Drawing>[
      const HorizontalLine(id: 'd1', price: 51000, alert: waiting),
      TrendLine(id: 'd2', a: point(24, 50000), b: point(25, 52000)),
      FibRetracement(
          id: 'd3', first: point(20, 60000), second: point(22, 50000)),
      TextNote(id: 'd4', at: point(23, 55000), text: 'note'),
      VerticalLine(id: 'd5', time: utc(21, 6)),
    ];

    test('the kind matches the JSON type', () {
      expect([for (final d in drawings) d.kind], DrawingKind.values);
      for (final d in drawings) {
        expect(d.toJson()['type'], d.kind.name);
      }
    });

    test('a drawing starts with its kind\'s default style', () {
      for (final d in drawings) {
        expect(d.style, DrawingStyle.defaultFor(d.kind));
      }
    });

    test('the default style is not written; JSON of 012 is unchanged', () {
      for (final d in drawings) {
        expect(d.toJson().containsKey('style'), isFalse, reason: '$d');
      }
    });

    test('a style survives the JSON round trip of every kind', () {
      for (final d in drawings) {
        final styled = d.withStyle(red);
        expect(styled.toJson()['style'], {'color': 0xFFE91E63, 'size': 3});
        expect(Drawing.fromJson(styled.toJson()), styled);
      }
    });

    test('a drawing stored before 013 reads with the default style', () {
      final stored = {
        'id': 'd4',
        'type': 'text',
        'at': point(23, 55000).toJson(),
        'text': 'note',
      };
      expect(Drawing.fromJson(stored), drawings[3]);
    });

    test('an unreadable style keeps the drawing', () {
      for (final d in drawings) {
        final json = {...d.toJson(), 'style': 'bright'};
        expect(Drawing.fromJson(json), d);
      }
      final json = {
        ...drawings[1].toJson(),
        'style': {'color': 0xFF4CAF50, 'size': 9},
      };
      expect(
        Drawing.fromJson(json)!.style,
        const DrawingStyle(color: 0xFF4CAF50, size: 0),
      );
    });

    test('withStyle changes only the style', () {
      for (final d in drawings) {
        final styled = d.withStyle(red);
        expect(styled.style, red);
        expect(styled.id, d.id);
        expect(styled.alert, d.alert);
        expect(styled.withStyle(d.style), d, reason: 'nothing else changed');
        expect(styled == d, isFalse, reason: 'equality includes the style');
      }
      final note = drawings[3].withStyle(red) as TextNote;
      expect(note.text, 'note');
      expect(note.at, point(23, 55000));
    });

    test('moves, ends, text, alerts and ids keep the style', () {
      const dt = Duration(hours: 1);
      for (final d in drawings) {
        final styled = d.withStyle(red);
        expect(styled.moveBy(dt, 10).style, red);
        expect(styled.withId('d9').style, red);
      }
      final line = drawings[0].withStyle(red) as HorizontalLine;
      expect(line.withAlert(null).style, red);
      final trend = drawings[1].withStyle(red) as TrendLine;
      expect(trend.withEnd(1, point(26, 53000)).style, red);
      expect(trend.withAlert(waiting).style, red);
      final fib = drawings[2].withStyle(red) as FibRetracement;
      expect(fib.withEnd(0, point(19, 61000)).style, red);
      final note = drawings[3].withStyle(red) as TextNote;
      expect(note.withText('other').style, red);
    });
  });

  group('vertical line (026, V1-V3)', () {
    final at = DateTime.utc(2024, 11, 5, 13);
    final red = DrawingStyle(color: drawingColors[2], size: 3);

    test('JSON round trip without and with a style (V1)', () {
      final line = VerticalLine(id: 'd5', time: at);
      expect(line.toJson(), {
        'id': 'd5',
        'type': 'vline',
        't': at.millisecondsSinceEpoch,
      });
      expect(Drawing.fromJson(line.toJson()), line);

      final styled = line.withStyle(red);
      expect(styled.toJson()['style'], red.toJson());
      expect(Drawing.fromJson(styled.toJson()), styled);
    });

    test('the time is UTC to the millisecond, also from local time (V1)', () {
      final line = VerticalLine(id: 'd5', time: at.toLocal());
      expect(line.time.isUtc, isTrue);
      expect(line.time, at);
      expect(line, VerticalLine(id: 'd5', time: at));
      final ms = DateTime.utc(2024, 11, 5, 13, 0, 0, 123);
      expect(
        (Drawing.fromJson(VerticalLine(id: 'd5', time: ms).toJson())!
                as VerticalLine)
            .time,
        ms,
      );
    });

    test('an unreadable moment skips the entry (V2)', () {
      for (final Object? t in [null, '1730811600000', 1.5, true]) {
        expect(
          Drawing.fromJson({'id': 'd5', 'type': 'vline', 't': t}),
          isNull,
          reason: 't = $t',
        );
      }
    });

    test('an unreadable style takes the default; an alert is ignored (V2)', () {
      final json = {
        'id': 'd5',
        'type': 'vline',
        't': at.millisecondsSinceEpoch,
        'style': 'red',
        'alert': waiting.toJson(),
      };
      final line = Drawing.fromJson(json)!;
      expect(line, VerticalLine(id: 'd5', time: at));
      expect(line.style, DrawingStyle.lineDefault);
      expect(line.alert, isNull);
    });

    test('kind, alert, validity, moves and copies (V3)', () {
      final line = VerticalLine(id: 'd5', time: at);
      expect(line.kind, DrawingKind.vline);
      expect(line.alert, isNull);
      expect(line.isValid, isTrue);
      expect(line, isNot(isA<LineDrawing>()));
      expect(
        line.moveBy(const Duration(hours: 3), 250),
        VerticalLine(id: 'd5', time: at.add(const Duration(hours: 3))),
      );
      expect(line.withStyle(red), VerticalLine(id: 'd5', time: at, style: red));
      expect(line.withId('d9'), VerticalLine(id: 'd9', time: at));
      expect(
        DrawingStyle.defaultFor(DrawingKind.vline),
        DrawingStyle.lineDefault,
      );
      expect(line.style, DrawingStyle.lineDefault);
    });

    test('ids count vertical lines', () {
      expect(
        nextDrawingId([
          const HorizontalLine(id: 'd2', price: 1),
          VerticalLine(id: 'd7', time: at),
        ]),
        'd8',
      );
    });
  });
}
