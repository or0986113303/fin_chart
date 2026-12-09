/// The panes of the chart screen that can be reordered: the price chart and
/// one entry per sub-chart (the delta histogram and CVD line share a pane).
/// Display names come from `AppStrings.paneName()`.
enum ChartPane {
  price,
  volume,
  delta,
  rsi,
  macd,

  /// The MVRV Z-Score (012); appended to older saved orders.
  mvrv,

  /// Stablecoin issuance and redemption (024); appended to older saved
  /// orders.
  stablecoins,

  /// Coins held by holder group, BTC and ETH (029); appended to older saved
  /// orders.
  holders;

  /// Top-to-bottom order used until the user changes it.
  static const List<ChartPane> defaultOrder = [
    price,
    volume,
    delta,
    rsi,
    macd,
    mvrv,
    stablecoins,
    holders,
  ];
}

/// Whether [order] lists every [ChartPane] exactly once.
bool isValidPaneOrder(List<ChartPane> order) =>
    order.length == ChartPane.values.length &&
    order.toSet().length == ChartPane.values.length;

/// Parses a saved order of pane names. Returns null when a name is unknown
/// or repeated. Panes missing from [names] (e.g. added in a newer version)
/// are appended in their default order.
List<ChartPane>? parsePaneOrder(List<String> names) {
  final out = <ChartPane>[];
  for (final name in names) {
    final pane = ChartPane.values.asNameMap()[name];
    if (pane == null || out.contains(pane)) {
      return null;
    }
    out.add(pane);
  }
  for (final pane in ChartPane.defaultOrder) {
    if (!out.contains(pane)) {
      out.add(pane);
    }
  }
  return out;
}

/// Returns a copy of [order] with [pane] moved by [step] positions
/// (negative = up), or null when that would leave the list.
List<ChartPane>? movePane(List<ChartPane> order, ChartPane pane, int step) {
  final from = order.indexOf(pane);
  final to = from + step;
  if (from < 0 || to < 0 || to >= order.length || step == 0) {
    return null;
  }
  return [...order]
    ..removeAt(from)
    ..insert(to, pane);
}
