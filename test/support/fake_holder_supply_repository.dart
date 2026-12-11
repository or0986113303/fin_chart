import 'dart:async';

import 'package:fin_chart/data/holder_supply_repository.dart';
import 'package:fin_chart/models/holder_supply.dart';

/// Holder source for tests (029): settable days per coin and form, errors,
/// gates and a log of every request (never reaches the network).
class FakeHolderSupplyRepository implements HolderSupplyRepository {
  FakeHolderSupplyRepository({
    Map<(HolderCoin, HolderForm), List<HolderDay>>? days,
  }) : days = days ?? {};

  /// What [fetchDays] returns per coin and form (missing: an empty list),
  /// filtered to `from` onwards.
  Map<(HolderCoin, HolderForm), List<HolderDay>> days;

  /// When set for a coin and form, [fetchDays] throws it.
  final Map<(HolderCoin, HolderForm), Object> errors = {};

  /// When set for a coin and form, [fetchDays] waits for it.
  final Map<(HolderCoin, HolderForm), Completer<void>> gates = {};

  /// Every request in order.
  final List<({HolderCoin coin, HolderForm form, DateTime? from})> requests =
      [];

  /// The number of requests for [coin] and [form].
  int requestsOf(HolderCoin coin, HolderForm form) =>
      requests.where((r) => r.coin == coin && r.form == form).length;

  /// What [requestCount] reports per coin and form (missing: 1), so tests
  /// of the budget can give the source's real counts.
  final Map<(HolderCoin, HolderForm), int> costs = {};

  @override
  int requestCount(HolderCoin coin, HolderForm form) =>
      costs[(coin, form)] ?? 1;

  /// [count] days ending at [last], values derived from the day so every
  /// day differs: group k holds `1e6 * (k + 1) + day of year`.
  static List<HolderDay> daysOf(
    HolderForm form,
    DateTime last, {
    int count = 400,
  }) =>
      [
        for (var i = count - 1; i >= 0; i--)
          () {
            final day = DateTime.utc(last.year, last.month, last.day - i);
            final dayOfYear =
                day.difference(DateTime.utc(day.year)).inDays.toDouble();
            return HolderDay(day, [
              for (var k = 0; k < form.groups.length; k++)
                1e6 * (k + 1) + dayOfYear,
            ]);
          }(),
      ];

  @override
  Future<List<HolderDay>> fetchDays(
    HolderCoin coin,
    HolderForm form, {
    DateTime? from,
  }) async {
    requests.add((coin: coin, form: form, from: from));
    final gate = gates[(coin, form)];
    if (gate != null) {
      await gate.future;
    }
    final error = errors[(coin, form)];
    if (error != null) {
      throw error;
    }
    return [
      for (final d in days[(coin, form)] ?? const <HolderDay>[])
        if (from == null || !d.day.isBefore(from)) d,
    ];
  }
}
