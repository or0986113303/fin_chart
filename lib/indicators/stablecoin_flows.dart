import 'dart:math' as math;

import '../models/candle.dart';
import '../models/stablecoin.dart';
import '../models/stablecoin_config.dart';

/// The stablecoin flows of each candle, per coin (024 research D5): the flow
/// of the candle's UTC day for an [interval] of one day or less; for longer
/// intervals the sum of the published days in `[start, start + interval)`.
/// Null where no day is published. Each list is as long as [candles]. Pure.
Map<Stablecoin, List<StablecoinFlow?>> stablecoinForCandles(
  List<Candle> candles,
  Duration interval,
  StablecoinSeries series,
) {
  final days = interval > const Duration(days: 1) ? interval.inDays : 1;
  return {
    for (final coin in Stablecoin.values)
      coin: [
        for (final c in candles) _sumOf(series[coin], _utcDay(c.time), days),
      ],
  };
}

/// The sum of the flows of [count] days from [start], or null when none of
/// them is published.
StablecoinFlow? _sumOf(
  Map<DateTime, StablecoinFlow>? flows,
  DateTime start,
  int count,
) {
  if (flows == null) {
    return null;
  }
  StablecoinFlow? sum;
  for (var d = 0; d < count; d++) {
    final flow = flows[start.add(Duration(days: d))];
    if (flow != null) {
      sum = sum == null ? flow : sum + flow;
    }
  }
  return sum;
}

/// The latest day on which every coin has a flow, and those flows.
typedef StablecoinLatest = ({
  DateTime day,
  Map<Stablecoin, StablecoinFlow> flows
});

/// The latest day published for every coin (024 contract A3), so the legend
/// shows amounts of one day; null when there is none. Pure.
StablecoinLatest? stablecoinLatest(StablecoinSeries series) {
  final first = series[Stablecoin.values.first];
  if (first == null) {
    return null;
  }
  final days = first.keys.toList()..sort((a, b) => b.compareTo(a));
  for (final day in days) {
    final flows = <Stablecoin, StablecoinFlow>{};
    for (final coin in Stablecoin.values) {
      final flow = series[coin]?[day];
      if (flow == null) {
        break;
      }
      flows[coin] = flow;
    }
    if (flows.length == Stablecoin.values.length) {
      return (day: day, flows: flows);
    }
  }
  return null;
}

/// One stacked bar segment of a candle: [coin]'s part from [from] to [to].
typedef StablecoinBar = ({Stablecoin coin, double from, double to});

/// The stacked segments of candle [index] (024 research D7), coins in their
/// declaration order. Issued / redeemed form: issuance stacked up from zero,
/// redemption stacked down; net form: positive nets up, negative nets down.
/// Segments of zero height are left out. Pure.
List<StablecoinBar> stablecoinBars(
  Map<Stablecoin, List<StablecoinFlow?>> values,
  StablecoinForm form,
  int index,
) {
  final bars = <StablecoinBar>[];
  var up = 0.0;
  var down = 0.0;
  void add(Stablecoin coin, double amount) {
    if (amount > 0) {
      bars.add((coin: coin, from: up, to: up + amount));
      up += amount;
    } else if (amount < 0) {
      bars.add((coin: coin, from: down, to: down + amount));
      down += amount;
    }
  }

  final flows = [
    for (final coin in Stablecoin.values) (coin, _at(values[coin], index)),
  ];
  switch (form) {
    case StablecoinForm.issuedRedeemed:
      for (final (coin, flow) in flows) {
        if (flow != null) {
          add(coin, flow.issued);
        }
      }
      for (final (coin, flow) in flows) {
        if (flow != null) {
          add(coin, -flow.redeemed);
        }
      }
    case StablecoinForm.net:
      for (final (coin, flow) in flows) {
        if (flow != null) {
          add(coin, flow.net);
        }
      }
  }
  return bars;
}

StablecoinFlow? _at(List<StablecoinFlow?>? list, int index) =>
    list != null && index >= 0 && index < list.length ? list[index] : null;

/// Fraction of the value range added above and below, as in the other
/// sub-panes.
const double stablecoinRangePad = 0.08;

/// The vertical range of the stablecoin sub-pane over candles [first] to
/// [last], as (lo, hi): the stacked extremes and 0, with
/// [stablecoinRangePad] padding; `(-1, 1)` without any amount. Pure.
(double, double) stablecoinAxisRange(
  Map<Stablecoin, List<StablecoinFlow?>> values,
  StablecoinForm form,
  int first,
  int last,
) {
  // The stacked top of a candle is the sum of its positive amounts and the
  // stacked bottom the sum of its negative ones (as stablecoinBars() stacks
  // them), summed here without building the segments: this runs on every
  // paint, for every visible candle.
  final lists = [for (final coin in Stablecoin.values) values[coin]];
  var lo = 0.0;
  var hi = 0.0;
  for (var i = first; i <= last; i++) {
    var up = 0.0;
    var down = 0.0;
    for (final list in lists) {
      final flow = _at(list, i);
      if (flow == null) {
        continue;
      }
      switch (form) {
        case StablecoinForm.issuedRedeemed:
          up += flow.issued;
          down -= flow.redeemed;
        case StablecoinForm.net:
          final net = flow.net;
          if (net > 0) {
            up += net;
          } else {
            down += net;
          }
      }
    }
    hi = math.max(hi, up);
    lo = math.min(lo, down);
  }
  if (hi - lo <= 0) {
    return (-1, 1);
  }
  final pad = (hi - lo) * stablecoinRangePad;
  return (lo - pad, hi + pad);
}

/// UTC midnight of the day [time] falls on.
DateTime _utcDay(DateTime time) {
  final t = time.toUtc();
  return DateTime.utc(t.year, t.month, t.day);
}
