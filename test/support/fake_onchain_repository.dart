import 'dart:async';

import 'package:fin_chart/data/onchain_repository.dart';
import 'package:fin_chart/models/mvrv_day.dart';

/// On-chain source for tests: settable assets and days, errors, gates and a
/// log of every request (never reaches the network).
class FakeOnChainRepository implements OnChainRepository {
  FakeOnChainRepository({
    Set<String>? assets,
    Map<String, List<MvrvDay>>? days,
  })  : assets = assets ?? {'btc', 'eth'},
        days = days ?? {};

  /// What [fetchMvrvAssets] returns.
  Set<String> assets;

  /// What [fetchMvrvDays] returns per asset (missing: an empty list).
  Map<String, List<MvrvDay>> days;

  /// When set, [fetchMvrvAssets] throws it.
  Object? assetsError;

  /// When set, [fetchMvrvDays] throws it.
  Object? daysError;

  /// When set, [fetchMvrvAssets] waits for it before answering.
  Completer<void>? assetsGate;

  /// When set, [fetchMvrvDays] waits for it before answering.
  Completer<void>? daysGate;

  /// Every request in order: `assets`, or `days:<asset>`.
  final List<String> requests = [];

  /// The number of [fetchMvrvDays] requests for [asset].
  int dayRequests(String asset) =>
      requests.where((r) => r == 'days:$asset').length;

  /// The number of [fetchMvrvAssets] requests.
  int get assetRequests => requests.where((r) => r == 'assets').length;

  @override
  Future<Set<String>> fetchMvrvAssets() async {
    requests.add('assets');
    if (assetsGate case final gate?) {
      await gate.future;
    }
    if (assetsError case final error?) {
      throw error;
    }
    return {...assets};
  }

  @override
  Future<List<MvrvDay>> fetchMvrvDays(String asset) async {
    requests.add('days:$asset');
    if (daysGate case final gate?) {
      await gate.future;
    }
    if (daysError case final error?) {
      throw error;
    }
    return [...?days[asset]];
  }
}

/// [count] days from [start] (UTC midnight) with market values from
/// [marketValue] and MVRV ratios from [mvrv] (by day index).
List<MvrvDay> mvrvDays(
  DateTime start,
  int count, {
  double Function(int i)? marketValue,
  double Function(int i)? mvrv,
}) =>
    [
      for (var i = 0; i < count; i++)
        MvrvDay(
          day: start.add(Duration(days: i)),
          marketValue: marketValue?.call(i) ?? 100.0 + i,
          mvrv: mvrv?.call(i) ?? 1.5,
        ),
    ];
