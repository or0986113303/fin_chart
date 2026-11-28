import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ChartPoint point(int day, double price) =>
    ChartPoint(DateTime.utc(2024, 11, day), price);

void main() {
  const blue = Color(0xFF42A5F5);
  const line = HorizontalLine(id: 'd1', price: 51000);
  final trend = TrendLine(id: 'd2', a: point(24, 50000), b: point(25, 52000));
  final fib = FibRetracement(
    id: 'd3',
    first: point(20, 60000),
    second: point(22, 50000),
  );
  final note = TextNote(id: 'd4', at: point(23, 55000), text: 'A note');
  final lines = <Drawing>[line, trend, fib];

  group('strokeOf', () {
    test('the default style is today\'s look (SC-003)', () {
      for (final d in lines) {
        final plain = CandleChartPainter.strokeOf(d, false);
        expect(plain.color, blue);
        expect(plain.width, 1.2);
        expect(plain.dashed, isFalse);
        expect(CandleChartPainter.strokeOf(d, true).width, 2);
      }
      expect(CandleChartPainter.strokeOf(note, false).color, blue);
      expect(CandleChartPainter.strokeOf(note, false).width, 1);
      expect(CandleChartPainter.strokeOf(note, true).width, 2);
    });

    test('a style gives its colour and width, thicker when selected', () {
      for (final d in lines) {
        for (var size = 0; size < lineWidths.length; size++) {
          final style =
              DrawingStyle(color: drawingColors[size + 1], size: size);
          final styled = d.withStyle(style);
          final plain = CandleChartPainter.strokeOf(styled, false);
          final selected = CandleChartPainter.strokeOf(styled, true);
          expect(plain.color, Color(drawingColors[size + 1]));
          expect(plain.width, lineWidths[size]);
          expect(selected.width, closeTo(lineWidths[size] + 0.8, 1e-9));
          expect(selected.width, greaterThan(plain.width));
        }
      }
    });

    test('a note\'s border stays 1 / 2 at every text size', () {
      for (var size = 0; size < noteFontSizes.length; size++) {
        final styled =
            note.withStyle(DrawingStyle(color: drawingColors[4], size: size));
        expect(CandleChartPainter.strokeOf(styled, false).width, 1);
        expect(CandleChartPainter.strokeOf(styled, true).width, 2);
        expect(
          CandleChartPainter.strokeOf(styled, false).color,
          Color(drawingColors[4]),
        );
      }
    });

    test('the Fibonacci joining line is 1 at the default', () {
      expect(CandleChartPainter.fibJoiningWidth(fib), 1);
      expect(
        CandleChartPainter.fibJoiningWidth(
          fib.withStyle(const DrawingStyle(color: 0xFF42A5F5, size: 3)),
        ),
        closeTo(4 / 1.2, 1e-9),
      );
    });

    test('an alert only dashes lines', () {
      const waiting = Alert(repeat: AlertRepeat.once);
      expect(
        CandleChartPainter.strokeOf(line.withAlert(waiting), false).dashed,
        isTrue,
      );
      expect(CandleChartPainter.strokeOf(fib, false).dashed, isFalse);
      expect(CandleChartPainter.strokeOf(note, false).dashed, isFalse);
    });
  });

  group('alerts on coloured lines (US3)', () {
    const waiting = Alert(repeat: AlertRepeat.once);
    final triggered = waiting.copyWith(state: AlertState.triggered);
    final off = waiting.copyWith(state: AlertState.off);

    test('a waiting alert dashes a line in its own colour (scenario 1)', () {
      for (final base in <LineDrawing>[line, trend]) {
        for (final color in drawingColors) {
          final styled =
              base.withStyle(DrawingStyle(color: color, size: 1)).withAlert(
                    waiting,
                  );
          for (final selected in [false, true]) {
            final stroke = CandleChartPainter.strokeOf(styled, selected);
            expect(stroke.color, Color(color), reason: '$base $color');
            expect(stroke.dashed, isTrue, reason: '$base $color');
          }
        }
      }
    });

    test('triggered, off or no alert: its own colour, solid (scenario 2)', () {
      for (final base in <LineDrawing>[line, trend]) {
        for (final color in drawingColors) {
          final styled = base.withStyle(DrawingStyle(color: color, size: 2));
          for (final alert in [triggered, off, null]) {
            final stroke =
                CandleChartPainter.strokeOf(styled.withAlert(alert), false);
            expect(stroke.color, Color(color), reason: '$base $alert');
            expect(stroke.dashed, isFalse, reason: '$base $alert');
          }
        }
      }
    });

    test('Fibonacci retracements and notes are never dashed', () {
      for (final color in drawingColors) {
        final style = DrawingStyle(color: color, size: 0);
        for (final d in <Drawing>[
          fib.withStyle(style),
          note.withStyle(style)
        ]) {
          final stroke = CandleChartPainter.strokeOf(d, true);
          expect(stroke.dashed, isFalse);
          expect(stroke.color, Color(color));
        }
      }
    });
  });

  group('labelTextOn', () {
    test('white on the default blue, black on white and yellow', () {
      expect(CandleChartPainter.labelTextOn(blue), const Color(0xFFFFFFFF));
      expect(
        CandleChartPainter.labelTextOn(const Color(0xFFFFFFFF)),
        const Color(0xFF000000),
      );
      expect(
        CandleChartPainter.labelTextOn(const Color(0xFFFFEB3B)),
        const Color(0xFF000000),
      );
      expect(
        CandleChartPainter.labelTextOn(const Color(0xFF9C27B0)),
        const Color(0xFFFFFFFF),
      );
    });
  });

  group('noteBoxSize', () {
    test('the box grows with each text size (FR-005)', () {
      Size sizeAt(int step) => CandleChartPainter.noteBoxSize(
            note.withStyle(DrawingStyle(color: drawingColors[0], size: step)),
          );
      for (var step = 1; step < noteFontSizes.length; step++) {
        expect(sizeAt(step).height, greaterThan(sizeAt(step - 1).height));
        expect(sizeAt(step).width, greaterThan(sizeAt(step - 1).width));
      }
      expect(CandleChartPainter.noteBoxSize(note), sizeAt(1));
    });
  });
}
