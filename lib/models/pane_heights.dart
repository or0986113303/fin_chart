import 'dart:math' as math;

import 'pane_order.dart';

/// The pane heights the user chose by dragging pane borders (028): one share
/// of the plot height per sub-pane kind that was resized, app-wide. A kind
/// without a share takes [defaultSubShare]; the price pane always takes the
/// rest, so it is never stored (research D1).
class PaneHeights {
  PaneHeights(Map<ChartPane, double> shares)
      : shares = Map.unmodifiable(shares);

  /// Nothing resized: every chart shows the layout from before 028.
  static final PaneHeights empty = PaneHeights(const {});

  /// Lowest share of the price pane (owner's answer, FR-002).
  static const double priceMin = 0.30;

  /// Highest share of the price pane.
  static const double priceMax = 0.90;

  /// Lowest share of one sub-pane.
  static const double subMin = 0.08;

  /// Highest share of one sub-pane.
  static const double subMax = 0.50;

  /// The share of each resized sub-pane kind; never [ChartPane.price].
  final Map<ChartPane, double> shares;

  /// Whether every share is a finite value within [subMin]..[subMax] and no
  /// share is given for the price pane.
  bool get isValid =>
      !shares.containsKey(ChartPane.price) &&
      shares.values.every((s) => s.isFinite && s >= subMin && s <= subMax);

  /// A copy with [kinds] set to [values] (same length, same order), the other
  /// kinds kept (research D5).
  PaneHeights withShown(List<ChartPane> kinds, List<double> values) =>
      PaneHeights({
        ...shares,
        for (var i = 0; i < kinds.length && i < values.length; i++)
          kinds[i]: values[i],
      });

  static const int _version = 1;

  Map<String, Object?> toJson() => {
        'v': _version,
        'shares': {for (final e in shares.entries) e.key.name: e.value},
      };

  /// Null when [json] is not a version 1 value with a `shares` map. Entries
  /// with an unknown kind, the price pane, a non-number or a share outside
  /// the sub-pane limits are left out; the others are kept (contract P3).
  static PaneHeights? fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['v'] != _version) {
      return null;
    }
    final raw = json['shares'];
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final kinds = ChartPane.values.asNameMap();
    final out = <ChartPane, double>{};
    for (final e in raw.entries) {
      final kind = kinds[e.key];
      final value = e.value;
      if (kind == null || kind == ChartPane.price || value is! num) {
        continue;
      }
      final share = value.toDouble();
      if (share.isFinite && share >= subMin && share <= subMax) {
        out[kind] = share;
      }
    }
    return PaneHeights(out);
  }

  @override
  bool operator ==(Object other) =>
      other is PaneHeights &&
      other.shares.length == shares.length &&
      shares.entries.every((e) => other.shares[e.key] == e.value);

  @override
  int get hashCode => Object.hashAllUnordered(
        shares.entries.map((e) => Object.hash(e.key, e.value)),
      );
}

/// Share of the plot height given to [count] sub-panes together before 028
/// and still for kinds never resized: 30 % for one, growing by 20 % per extra
/// pane, capped at 50 % so prices stay readable.
double subPaneShare(int count) =>
    count <= 0 ? 0 : math.min(0.5, 0.1 + 0.2 * count);

/// The share of one sub-pane that was never resized when [count] are shown:
/// an equal part of [subPaneShare] (research D2).
double defaultSubShare(int count) =>
    count <= 0 ? 0 : subPaneShare(count) / count;

/// The shares of the sub-panes [kinds], in that order, from [heights]
/// (research D3): each kind's stored share or [defaultSubShare], within the
/// sub-pane limits; when they leave the price pane under its lower limit,
/// the part of each above [PaneHeights.subMin] is scaled by the same factor;
/// one sub-pane under 10 % is raised so the price pane stays within its upper
/// limit. [heights] itself is never changed.
List<double> resolveSubShares(List<ChartPane> kinds, PaneHeights heights) {
  final n = kinds.length;
  if (n == 0) {
    return const [];
  }
  final fallback = defaultSubShare(n);
  final shares = [
    for (final kind in kinds)
      (kind == ChartPane.price ? null : heights.shares[kind] ?? fallback)
              ?.clamp(PaneHeights.subMin, PaneHeights.subMax)
              .toDouble() ??
          fallback,
  ];
  final sum = shares.fold(0.0, (a, b) => a + b);
  const most = 1 - PaneHeights.priceMin;
  const least = 1 - PaneHeights.priceMax;
  if (sum > most) {
    final floor = n * PaneHeights.subMin;
    final factor = (most - floor) / (sum - floor);
    return [
      for (final s in shares)
        PaneHeights.subMin + (s - PaneHeights.subMin) * factor,
    ];
  }
  if (sum < least) {
    return [for (final s in shares) s * least / sum];
  }
  return shares;
}

/// [shares] of every shown pane in display order (the price pane included,
/// marked by [isPrice]) with the border below pane [border] moved down by
/// [delta] (a share of the plot height; negative moves it up). Only panes
/// [border] and `border + 1` change, by the same amount in opposite
/// directions, and [delta] is clamped so both stay within their limits
/// (research D4). An unknown [border] or a non-finite [delta] changes
/// nothing.
List<double> resizeBorder(
  List<double> shares,
  List<bool> isPrice,
  int border,
  double delta,
) {
  final out = [...shares];
  if (border < 0 ||
      border + 1 >= shares.length ||
      border + 1 >= isPrice.length ||
      !delta.isFinite) {
    return out;
  }
  double lowest(int i) =>
      isPrice[i] ? PaneHeights.priceMin : PaneHeights.subMin;
  double highest(int i) =>
      isPrice[i] ? PaneHeights.priceMax : PaneHeights.subMax;
  final above = shares[border];
  final below = shares[border + 1];
  // The pane above grows by d, the pane below shrinks by d.
  final lo = math.max(lowest(border) - above, below - highest(border + 1));
  final hi = math.min(highest(border) - above, below - lowest(border + 1));
  if (lo > hi) {
    return out;
  }
  final d = delta.clamp(lo, hi).toDouble();
  out[border] = above + d;
  out[border + 1] = below - d;
  return out;
}
