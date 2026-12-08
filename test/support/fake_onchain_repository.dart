import 'dart:async';

import 'package:fin_chart/data/onchain_repository.dart';
import 'package:fin_chart/models/mvrv_day.dart';
import 'package:fin_chart/models/stablecoin.dart';

/// On-chain source for tests: settable assets, days and stablecoin series,
/// errors, gates and a log of every request (never reaches the network).
class FakeOnChainRepository implements OnChainRepository {
  FakeOnChainRepository({
    Set<String>? assets,
    Map<String, List<MvrvDay>>? days,
    StablecoinSeries? stablecoinSeries,
  })  : assets = assets ?? {'btc', 'eth'},
        days = days ?? {},
        stablecoinSeries = stablecoinSeries ?? stablecoinFlows(const {});

  /// What [fetchMvrvAssets] returns.
  Set<String> assets;

  /// What [fetchMvrvDays] returns per asset (missing: an empty list).
  Map<String, List<MvrvDay>> days;

  /// What [fetchStablecoinDays] returns (default: every coin empty).
  StablecoinSeries stablecoinSeries;

  /// When set, [fetchMvrvAssets] throws it.
  Object? assetsError;

  /// When set, [fetchMvrvDays] throws it.
  Object? daysError;

  /// When set, [fetchStablecoinDays] throws it.
  Object? stablecoinError;

  /// When set, [fetchMvrvAssets] waits for it before answering.
  Completer<void>? assetsGate;

  /// When set, [fetchMvrvDays] waits for it before answering.
  Completer<void>? daysGate;

  /// When set, [fetchStablecoinDays] waits for it before answering.
  Completer<void>? stablecoinGate;

  /// Every request in order: `assets`, `days:<asset>` or `stablecoins`.
  final List<String> requests = [];

  /// The number of [fetchMvrvDays] requests for [asset].
  int dayRequests(String asset) =>
      requests.where((r) => r == 'days:$asset').length;

  /// The number of [fetchMvrvAssets] requests.
  int get assetRequests => requests.where((r) => r == 'assets').length;

  /// The number of [fetchStablecoinDays] requests.
  int get stablecoinRequests =>
      requests.where((r) => r == 'stablecoins').length;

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

  @override
  Future<StablecoinSeries> fetchStablecoinDays() async {
    requests.add('stablecoins');
    if (stablecoinGate case final gate?) {
      await gate.future;
    }
    if (stablecoinError case final error?) {
      throw error;
    }
    return stablecoinSeries;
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

/// A series with a flow on each of [count] days from [start] (UTC midnight)
/// for every coin, from [flowOf] (by coin and day index; default: USDT
/// issues 1 000 and redeems 200 a day, USDC issues 300 and redeems 500).
StablecoinSeries stablecoinSeriesOf(
  DateTime start,
  int count, {
  StablecoinFlow Function(Stablecoin coin, int i)? flowOf,
}) =>
    {
      for (final coin in Stablecoin.values)
        coin: {
          for (var i = 0; i < count; i++)
            start.add(Duration(days: i)): flowOf?.call(coin, i) ??
                switch (coin) {
                  Stablecoin.usdt =>
                    const StablecoinFlow(issued: 1000, redeemed: 200),
                  Stablecoin.usdc =>
                    const StablecoinFlow(issued: 300, redeemed: 500),
                },
        },
    };
