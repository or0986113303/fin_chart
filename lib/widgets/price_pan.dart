import 'dart:math' as math;
import 'dart:ui';

/// The lowest and highest price shown by the price pane (022 data-model.md).
/// Pure; compared by value so the painter repaints only when it changes.
class PriceRange {
  const PriceRange(this.lo, this.hi);

  /// The price at the bottom of the price pane.
  final double lo;

  /// The price at the top of the price pane; above [lo].
  final double hi;

  double get height => hi - lo;

  @override
  bool operator ==(Object other) =>
      other is PriceRange && other.lo == lo && other.hi == hi;

  @override
  int get hashCode => Object.hash(lo, hi);

  @override
  String toString() => 'PriceRange($lo, $hi)';
}

/// [base] moved by a vertical pointer distance [dy] in a pane [paneHeight]
/// high: a positive [dy] (pointer moved down) shows higher prices. The
/// height never changes (L1); the lowest price stays within
/// `[min(0, base.lo), max(base.lo, 10 * maxHigh)]` (L2, L3), clamped on the
/// result so moving back from a limit moves at once (L4). A pane without
/// height or a non-finite input returns [base].
PriceRange movePriceRange(
  PriceRange base,
  double dy,
  double paneHeight,
  double maxHigh,
) {
  if (!(paneHeight > 0) ||
      !dy.isFinite ||
      !paneHeight.isFinite ||
      !maxHigh.isFinite ||
      !base.lo.isFinite ||
      !base.hi.isFinite) {
    return base;
  }
  final height = base.height;
  final shift = dy * height / paneHeight;
  final lowest = math.min(0.0, base.lo);
  final highest = math.max(base.lo, 10 * maxHigh);
  final lo = (base.lo + shift).clamp(lowest, highest).toDouble();
  return PriceRange(lo, lo + height);
}

/// The vertical part of one drag on the price pane (022 research D3): it
/// activates once the pointer is more than [threshold] away vertically from
/// where it went down, then moves the range shown at activation by the whole
/// vertical distance from [down].
class PricePan {
  PricePan(this.down);

  /// Logical pixels the pointer must move vertically before prices move.
  static const double threshold = 10;

  /// Where the pointer went down.
  final Offset down;

  /// The range shown when the drag activated; null until then.
  PriceRange? base;

  /// A second pointer joined: no vertical move for the rest of the drag.
  bool cancelled = false;

  /// The moved range for the pointer at [focal], or null while not active or
  /// cancelled. [shown] is read only at activation.
  PriceRange? update(
    Offset focal,
    PriceRange shown,
    double paneHeight,
    double maxHigh,
  ) {
    if (cancelled) {
      return null;
    }
    final dy = focal.dy - down.dy;
    var from = base;
    if (from == null) {
      if (dy.abs() <= threshold) {
        return null;
      }
      from = base = shown;
    }
    return movePriceRange(from, dy, paneHeight, maxHigh);
  }

  /// Ends the vertical part of this drag for good (contract G6).
  void cancel() => cancelled = true;
}
