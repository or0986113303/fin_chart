import 'alert.dart';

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

/// Something drawn on the price pane of one symbol (data-model.md
/// "Drawing"). Immutable; pure.
sealed class Drawing {
  const Drawing({required this.id, this.alert});

  /// `d<n>`, unique within the symbol; `''` before `AppState.addDrawing`
  /// assigns one.
  final String id;

  /// The line's alert, or null.
  final Alert? alert;

  /// Whether this drawing may be stored: valid prices and, for a trend line,
  /// two different moments.
  bool get isValid;

  /// This drawing with the id [id].
  Drawing withId(String id);

  /// This drawing with the alert [alert] (null removes it).
  Drawing withAlert(Alert? alert);

  /// Moved by [dt] in time (ignored by a horizontal line) and [dp] in price;
  /// the alert watches its side anew.
  Drawing moveBy(Duration dt, double dp);

  /// The stored form (data-model.md "Stored data").
  Map<String, Object?> toJson();

  /// The alert after a move: the side is decided again.
  Alert? get _movedAlert => alert?.copyWith(watching: () => null);

  /// The fields every type stores.
  Map<String, Object?> _baseJson(String type) => {'id': id, 'type': type};

  /// The drawing stored by [toJson], or null when [json] is unreadable. An
  /// unreadable alert is dropped and the line kept.
  static Drawing? fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      return null;
    }
    final id = json['id'];
    if (id is! String || !isDrawingId(id)) {
      return null;
    }
    final alert = Alert.fromJson(json['alert']);
    final Drawing? drawing = switch (json['type']) {
      'hline' => switch (json['price']) {
          final num price => HorizontalLine(
              id: id,
              price: price.toDouble(),
              alert: alert,
            ),
          _ => null,
        },
      'trend' => switch ((
          ChartPoint.fromJson(json['a']),
          ChartPoint.fromJson(json['b']),
        )) {
          (final a?, final b?) => TrendLine(id: id, a: a, b: b, alert: alert),
          _ => null,
        },
      _ => null,
    };
    return drawing != null && drawing.isValid ? drawing : null;
  }
}

/// A horizontal line at [price] (JSON type `hline`).
final class HorizontalLine extends Drawing {
  const HorizontalLine({super.id = '', required this.price, super.alert});

  final double price;

  @override
  bool get isValid => ChartPoint.isValidPrice(price);

  HorizontalLine copyWith({
    String? id,
    double? price,
    Alert? Function()? alert,
  }) =>
      HorizontalLine(
        id: id ?? this.id,
        price: price ?? this.price,
        alert: alert == null ? this.alert : alert(),
      );

  @override
  HorizontalLine withId(String id) => copyWith(id: id);

  @override
  HorizontalLine withAlert(Alert? alert) => copyWith(alert: () => alert);

  @override
  HorizontalLine moveBy(Duration dt, double dp) =>
      copyWith(price: price + dp, alert: () => _movedAlert);

  @override
  Map<String, Object?> toJson() => {
        ..._baseJson('hline'),
        'price': price,
        if (alert case final alert?) 'alert': alert.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is HorizontalLine &&
      other.id == id &&
      other.price == price &&
      other.alert == alert;

  @override
  int get hashCode => Object.hash(id, price, alert);

  @override
  String toString() => 'HorizontalLine($id, $price, $alert)';
}

/// A trend line from [a] to [b] (JSON type `trend`); the points are put in
/// time order, so `a.time` is never after `b.time`.
final class TrendLine extends Drawing {
  TrendLine({
    super.id = '',
    required ChartPoint a,
    required ChartPoint b,
    super.alert,
  })  : a = b.time.isBefore(a.time) ? b : a,
        b = b.time.isBefore(a.time) ? a : b;

  /// The earlier point.
  final ChartPoint a;

  /// The later point.
  final ChartPoint b;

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
  }) =>
      TrendLine(
        id: id ?? this.id,
        a: a ?? this.a,
        b: b ?? this.b,
        alert: alert == null ? this.alert : alert(),
      );

  @override
  TrendLine withId(String id) => copyWith(id: id);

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
        ..._baseJson('trend'),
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
      other.alert == alert;

  @override
  int get hashCode => Object.hash(id, a, b, alert);

  @override
  String toString() => 'TrendLine($id, $a, $b, $alert)';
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
