import 'package:characters/characters.dart';

import 'alert.dart';
import 'indicator_config.dart';

/// A moment and a price on a chart, independent of the interval.
final class ChartPoint {
  const ChartPoint(this.time, this.price);

  /// UTC; stored as milliseconds since the epoch.
  final DateTime time;
  final double price;

  /// Whether [price] can be drawn: finite and above zero.
  static bool isValidPrice(double price) => price.isFinite && price > 0;

  /// This point moved by [dt] and [dp].
  ChartPoint moveBy(Duration dt, double dp) =>
      ChartPoint(time.add(dt), price + dp);

  /// The stored form: `{"t": <ms>, "p": <price>}`.
  Map<String, Object?> toJson() => {
        't': time.millisecondsSinceEpoch,
        'p': price,
      };

  /// The point stored by [toJson], or null when [json] is unreadable or its
  /// price is not valid.
  static ChartPoint? fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      return null;
    }
    final t = json['t'];
    final p = json['p'];
    if (t is! int || p is! num || !isValidPrice(p.toDouble())) {
      return null;
    }
    return ChartPoint(
      DateTime.fromMillisecondsSinceEpoch(t, isUtc: true),
      p.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChartPoint && other.time == time && other.price == price;

  @override
  int get hashCode => Object.hash(time, price);

  @override
  String toString() => 'ChartPoint($time, $price)';
}

/// The kinds of drawings; [name] is the JSON type (013 data-model.md
/// "DrawingKind").
enum DrawingKind { hline, trend, fib, text, vline }

/// The colour every drawing had before 013; the first offered colour.
const int defaultDrawingColor = 0xFF42A5F5;

/// The colours a drawing can have (013 research D2): the drawing blue, then
/// the moving-average palette, all readable on the dark chart background.
const List<int> drawingColors = [
  defaultDrawingColor,
  ...IndicatorConfig.palette,
];

/// Line widths of horizontal lines, trend lines and Fibonacci retracements by
/// size step (013 research D2).
const List<double> lineWidths = [1.2, 2, 3, 4];

/// Text sizes of notes by size step (013 research D2).
const List<double> noteFontSizes = [10, 12, 14, 18];

/// The colour and size step of a drawing (013 data-model.md "DrawingStyle").
/// Immutable; pure.
final class DrawingStyle {
  const DrawingStyle({required this.color, required this.size});

  /// The default of horizontal lines, trend lines and Fibonacci retracements.
  static const DrawingStyle lineDefault =
      DrawingStyle(color: defaultDrawingColor, size: 0);

  /// The default of text notes.
  static const DrawingStyle noteDefault =
      DrawingStyle(color: defaultDrawingColor, size: 1);

  /// ARGB colour, one of [drawingColors].
  final int color;

  /// Step 0–3: an index into [lineWidths], or [noteFontSizes] for a note.
  final int size;

  /// The style a drawing of [kind] has unless restyled: today's look.
  static DrawingStyle defaultFor(DrawingKind kind) =>
      kind == DrawingKind.text ? noteDefault : lineDefault;

  /// Whether [color] is offered and [size] is a step.
  bool get isValid =>
      drawingColors.contains(color) && size >= 0 && size < lineWidths.length;

  DrawingStyle copyWith({int? color, int? size}) =>
      DrawingStyle(color: color ?? this.color, size: size ?? this.size);

  /// The stored form: `{"color": <ARGB>, "size": <step>}`.
  Map<String, Object?> toJson() => {'color': color, 'size': size};

  /// The style stored by [toJson]; each unreadable part takes the default of
  /// [kind]. Never null.
  static DrawingStyle fromJson(Object? json, DrawingKind kind) {
    final fallback = defaultFor(kind);
    if (json is! Map<String, Object?>) {
      return fallback;
    }
    final color = json['color'];
    final size = json['size'];
    return DrawingStyle(
      color: color is int && drawingColors.contains(color)
          ? color
          : fallback.color,
      size: size is int && size >= 0 && size < lineWidths.length
          ? size
          : fallback.size,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DrawingStyle && other.color == color && other.size == size;

  @override
  int get hashCode => Object.hash(color, size);

  @override
  String toString() => 'DrawingStyle(0x${color.toRadixString(16)}, $size)';
}

/// Something drawn on the price pane of one symbol (data-model.md
/// "Drawing"). Immutable; pure.
sealed class Drawing {
  const Drawing({required this.id});

  /// `d<n>`, unique within the symbol; `''` before `AppState.addDrawing`
  /// assigns one.
  final String id;

  /// The drawing's alert, or null; only a [LineDrawing] can have one
  /// (011 research D1).
  Alert? get alert;

  /// The kind of this drawing; its name is the JSON type.
  DrawingKind get kind;

  /// The colour and size step (013).
  DrawingStyle get style;

  /// Whether this drawing may be stored: valid prices and, for a trend line,
  /// two different moments.
  bool get isValid;

  /// This drawing with the id [id].
  Drawing withId(String id);

  /// This drawing with the style [style]; nothing else changes (013 FR-009).
  Drawing withStyle(DrawingStyle style);

  /// Moved by [dt] in time (ignored by a horizontal line) and [dp] in price;
  /// an alert watches its side anew.
  Drawing moveBy(Duration dt, double dp);

  /// The stored form (data-model.md "Stored data").
  Map<String, Object?> toJson();

  /// The fields every type stores; the style only when it is not the
  /// default (013 research D5).
  Map<String, Object?> _baseJson() => {
        'id': id,
        'type': kind.name,
        if (style != DrawingStyle.defaultFor(kind)) 'style': style.toJson(),
      };

  /// The drawing stored by [toJson], or null when [json] is unreadable. An
  /// unreadable alert is dropped and the line kept; an unreadable style takes
  /// the default.
  static Drawing? fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      return null;
    }
    final id = json['id'];
    if (id is! String || !isDrawingId(id)) {
      return null;
    }
    final alert = Alert.fromJson(json['alert']);
    DrawingStyle style(DrawingKind kind) =>
        DrawingStyle.fromJson(json['style'], kind);
    final Drawing? drawing = switch (json['type']) {
      'hline' => switch (json['price']) {
          final num price => HorizontalLine(
              id: id,
              price: price.toDouble(),
              alert: alert,
              style: style(DrawingKind.hline),
            ),
          _ => null,
        },
      'trend' => switch ((
          ChartPoint.fromJson(json['a']),
          ChartPoint.fromJson(json['b']),
        )) {
          (final a?, final b?) => TrendLine(
              id: id,
              a: a,
              b: b,
              alert: alert,
              style: style(DrawingKind.trend),
            ),
          _ => null,
        },
      // No alert: an alert member is ignored.
      'fib' => switch ((
          ChartPoint.fromJson(json['first']),
          ChartPoint.fromJson(json['second']),
        )) {
          (final first?, final second?) => FibRetracement(
              id: id,
              first: first,
              second: second,
              style: style(DrawingKind.fib),
            ),
          _ => null,
        },
      // No alert: an alert member is ignored.
      'text' => switch ((ChartPoint.fromJson(json['at']), json['text'])) {
          (final at?, final String text) => TextNote(
              id: id,
              at: at,
              text: text,
              style: style(DrawingKind.text),
            ),
          _ => null,
        },
      // No alert: an alert member is ignored (026 research D1).
      'vline' => switch (json['t']) {
          final int t => VerticalLine(
              id: id,
              time: DateTime.fromMillisecondsSinceEpoch(t, isUtc: true),
              style: style(DrawingKind.vline),
            ),
          _ => null,
        },
      _ => null,
    };
    return drawing != null && drawing.isValid ? drawing : null;
  }
}

/// A drawing that can carry a price alert: a horizontal line or a trend line
/// (011 research D1).
sealed class LineDrawing extends Drawing {
  const LineDrawing({required super.id, this.alert});

  /// The line's alert, or null.
  @override
  final Alert? alert;

  /// This line with the alert [alert] (null removes it).
  LineDrawing withAlert(Alert? alert);

  @override
  LineDrawing withStyle(DrawingStyle style);

  @override
  LineDrawing moveBy(Duration dt, double dp);

  /// The alert after a move: the side is decided again.
  Alert? get _movedAlert => alert?.copyWith(watching: () => null);
}

/// A horizontal line at [price] (JSON type `hline`).
final class HorizontalLine extends LineDrawing {
  const HorizontalLine({
    super.id = '',
    required this.price,
    super.alert,
    this.style = DrawingStyle.lineDefault,
  });

  final double price;

  @override
  final DrawingStyle style;

  @override
  DrawingKind get kind => DrawingKind.hline;

  @override
  bool get isValid => ChartPoint.isValidPrice(price);

  HorizontalLine copyWith({
    String? id,
    double? price,
    Alert? Function()? alert,
    DrawingStyle? style,
  }) =>
      HorizontalLine(
        id: id ?? this.id,
        price: price ?? this.price,
        alert: alert == null ? this.alert : alert(),
        style: style ?? this.style,
      );

  @override
  HorizontalLine withId(String id) => copyWith(id: id);

  @override
  HorizontalLine withStyle(DrawingStyle style) => copyWith(style: style);

  @override
  HorizontalLine withAlert(Alert? alert) => copyWith(alert: () => alert);

  @override
  HorizontalLine moveBy(Duration dt, double dp) =>
      copyWith(price: price + dp, alert: () => _movedAlert);

  @override
  Map<String, Object?> toJson() => {
        ..._baseJson(),
        'price': price,
        if (alert case final alert?) 'alert': alert.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is HorizontalLine &&
      other.id == id &&
      other.price == price &&
      other.alert == alert &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, price, alert, style);

  @override
  String toString() => 'HorizontalLine($id, $price, $alert, $style)';
}

/// A trend line from [a] to [b] (JSON type `trend`); the points are put in
/// time order, so `a.time` is never after `b.time`.
final class TrendLine extends LineDrawing {
  TrendLine({
    super.id = '',
    required ChartPoint a,
    required ChartPoint b,
    super.alert,
    this.style = DrawingStyle.lineDefault,
  })  : a = b.time.isBefore(a.time) ? b : a,
        b = b.time.isBefore(a.time) ? a : b;

  /// The earlier point.
  final ChartPoint a;

  /// The later point.
  final ChartPoint b;

  @override
  final DrawingStyle style;

  @override
  DrawingKind get kind => DrawingKind.trend;

  @override
  bool get isValid =>
      ChartPoint.isValidPrice(a.price) &&
      ChartPoint.isValidPrice(b.price) &&
      a.time != b.time;

  TrendLine copyWith({
    String? id,
    ChartPoint? a,
    ChartPoint? b,
    Alert? Function()? alert,
    DrawingStyle? style,
  }) =>
      TrendLine(
        id: id ?? this.id,
        a: a ?? this.a,
        b: b ?? this.b,
        alert: alert == null ? this.alert : alert(),
        style: style ?? this.style,
      );

  @override
  TrendLine withId(String id) => copyWith(id: id);

  @override
  TrendLine withStyle(DrawingStyle style) => copyWith(style: style);

  @override
  TrendLine withAlert(Alert? alert) => copyWith(alert: () => alert);

  @override
  TrendLine moveBy(Duration dt, double dp) => copyWith(
        a: a.moveBy(dt, dp),
        b: b.moveBy(dt, dp),
        alert: () => _movedAlert,
      );

  /// With end [end] (0 = [a], 1 = [b]) moved to [p]; the points are put in
  /// time order again and the alert watches its side anew.
  TrendLine withEnd(int end, ChartPoint p) => end == 0
      ? copyWith(a: p, alert: () => _movedAlert)
      : copyWith(b: p, alert: () => _movedAlert);

  @override
  Map<String, Object?> toJson() => {
        ..._baseJson(),
        'a': a.toJson(),
        'b': b.toJson(),
        if (alert case final alert?) 'alert': alert.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is TrendLine &&
      other.id == id &&
      other.a == a &&
      other.b == b &&
      other.alert == alert &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, a, b, alert, style);

  @override
  String toString() => 'TrendLine($id, $a, $b, $alert, $style)';
}

/// The ratios of a Fibonacci retracement's levels: seven retracement and four
/// extension ratios (spec FR-003).
const List<double> fibRatios = [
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
];

/// A Fibonacci retracement from [first] to [second] (JSON type `fib`): level
/// 1 at [first], level 0 at [second]. The points keep the order in which they
/// were set (011 research D2); it never has an alert.
final class FibRetracement extends Drawing {
  const FibRetracement({
    super.id = '',
    required this.first,
    required this.second,
    this.style = DrawingStyle.lineDefault,
  });

  /// The point set first: level 1.
  final ChartPoint first;

  /// The point set second: level 0.
  final ChartPoint second;

  @override
  final DrawingStyle style;

  @override
  DrawingKind get kind => DrawingKind.fib;

  @override
  Alert? get alert => null;

  /// The earlier of the two moments: where the levels start.
  DateTime get start =>
      second.time.isBefore(first.time) ? second.time : first.time;

  /// The later of the two moments: where the levels end.
  DateTime get end =>
      second.time.isBefore(first.time) ? first.time : second.time;

  @override
  bool get isValid =>
      ChartPoint.isValidPrice(first.price) &&
      ChartPoint.isValidPrice(second.price) &&
      first.time != second.time;

  /// The level of each of [fibRatios] in order, at
  /// `second + ratio × (first − second)`; levels at zero or below are left
  /// out.
  List<({double ratio, double price})> get levels => [
        for (final ratio in fibRatios)
          if (second.price + ratio * (first.price - second.price)
              case final price when ChartPoint.isValidPrice(price))
            (ratio: ratio, price: price),
      ];

  FibRetracement copyWith({
    String? id,
    ChartPoint? first,
    ChartPoint? second,
    DrawingStyle? style,
  }) =>
      FibRetracement(
        id: id ?? this.id,
        first: first ?? this.first,
        second: second ?? this.second,
        style: style ?? this.style,
      );

  @override
  FibRetracement withId(String id) => copyWith(id: id);

  @override
  FibRetracement withStyle(DrawingStyle style) => copyWith(style: style);

  @override
  FibRetracement moveBy(Duration dt, double dp) => copyWith(
        first: first.moveBy(dt, dp),
        second: second.moveBy(dt, dp),
      );

  /// With end [end] (0 = [first], 1 = [second]) at [p]; the order of the
  /// points never changes.
  FibRetracement withEnd(int end, ChartPoint p) =>
      end == 0 ? copyWith(first: p) : copyWith(second: p);

  @override
  Map<String, Object?> toJson() => {
        ..._baseJson(),
        'first': first.toJson(),
        'second': second.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is FibRetracement &&
      other.id == id &&
      other.first == first &&
      other.second == second &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, first, second, style);

  @override
  String toString() => 'FibRetracement($id, $first, $second, $style)';
}

/// A text note anchored at [at] (JSON type `text`); it never has an alert.
final class TextNote extends Drawing {
  const TextNote({
    super.id = '',
    required this.at,
    required this.text,
    this.style = DrawingStyle.noteDefault,
  });

  /// The most user-perceived characters a note may hold, counted as the text
  /// field counts them (011 research D7).
  static const int maxLength = 100;

  /// The anchor: the moment and price the note belongs to.
  final ChartPoint at;

  /// The text as stored (trimmed by the note dialog); line breaks are kept.
  final String text;

  @override
  final DrawingStyle style;

  @override
  DrawingKind get kind => DrawingKind.text;

  @override
  Alert? get alert => null;

  @override
  bool get isValid =>
      ChartPoint.isValidPrice(at.price) &&
      text.trim().isNotEmpty &&
      text.characters.length <= maxLength;

  TextNote copyWith({
    String? id,
    ChartPoint? at,
    String? text,
    DrawingStyle? style,
  }) =>
      TextNote(
        id: id ?? this.id,
        at: at ?? this.at,
        text: text ?? this.text,
        style: style ?? this.style,
      );

  @override
  TextNote withId(String id) => copyWith(id: id);

  @override
  TextNote withStyle(DrawingStyle style) => copyWith(style: style);

  @override
  TextNote moveBy(Duration dt, double dp) => copyWith(at: at.moveBy(dt, dp));

  /// The same note (id, anchor and style) with the text [text].
  TextNote withText(String text) => copyWith(text: text);

  @override
  Map<String, Object?> toJson() => {
        ..._baseJson(),
        'at': at.toJson(),
        'text': text,
      };

  @override
  bool operator ==(Object other) =>
      other is TextNote &&
      other.id == id &&
      other.at == at &&
      other.text == text &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, at, text, style);

  @override
  String toString() => 'TextNote($id, $at, $text, $style)';
}

/// A vertical line at one moment, drawn through every pane (026): no price,
/// never an alert (026 research D1).
final class VerticalLine extends Drawing {
  VerticalLine({
    super.id = '',
    required DateTime time,
    this.style = DrawingStyle.lineDefault,
  }) : time = time.toUtc();

  /// The marked moment, UTC.
  final DateTime time;

  @override
  final DrawingStyle style;

  @override
  DrawingKind get kind => DrawingKind.vline;

  @override
  Alert? get alert => null;

  /// Every moment is a valid place for a line.
  @override
  bool get isValid => true;

  VerticalLine copyWith({String? id, DateTime? time, DrawingStyle? style}) =>
      VerticalLine(
        id: id ?? this.id,
        time: time ?? this.time,
        style: style ?? this.style,
      );

  @override
  VerticalLine withId(String id) => copyWith(id: id);

  @override
  VerticalLine withStyle(DrawingStyle style) => copyWith(style: style);

  /// Moved by [dt] in time; a line has no price, so [dp] is ignored.
  @override
  VerticalLine moveBy(Duration dt, double dp) => copyWith(time: time.add(dt));

  @override
  Map<String, Object?> toJson() => {
        ..._baseJson(),
        't': time.millisecondsSinceEpoch,
      };

  @override
  bool operator ==(Object other) =>
      other is VerticalLine &&
      other.id == id &&
      other.time == time &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, time, style);

  @override
  String toString() => 'VerticalLine($id, ${time.toIso8601String()}, $style)';
}

final RegExp _drawingId = RegExp(r'^d[1-9][0-9]*$');

/// Whether [id] has the stored form `d<n>` (n ≥ 1, no leading zero).
bool isDrawingId(String id) => _drawingId.hasMatch(id);

/// The id for a new drawing next to [drawings]: one above the highest `d<n>`,
/// `d1` for none; gaps are not reused.
String nextDrawingId(Iterable<Drawing> drawings) {
  var highest = 0;
  for (final drawing in drawings) {
    if (isDrawingId(drawing.id)) {
      final n = int.parse(drawing.id.substring(1));
      if (n > highest) {
        highest = n;
      }
    }
  }
  return 'd${highest + 1}';
}
