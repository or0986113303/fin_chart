import 'dart:async';

import 'package:fin_chart/data/coin_icon_repository.dart';

/// A small valid SVG for tests: a filled circle in [color].
String testSvg([String color = '#F7931A']) =>
    '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
    'viewBox="0 0 24 24"><circle cx="12" cy="12" r="12" fill="$color"/></svg>';

/// Coin icon source for tests: settable icons and errors per coin, gates to
/// hold downloads, and a log of every request (never reaches the network).
class FakeCoinIconRepository implements CoinIconRepository {
  FakeCoinIconRepository({Map<String, String>? icons}) : icons = icons ?? {};

  /// What [fetchIcon] returns per coin; a coin missing here answers null
  /// (the service has no icon).
  Map<String, String> icons;

  /// Errors thrown per coin, before [icons] is looked at.
  final Map<String, Object> errors = {};

  /// When set, every request throws it (an unreachable service).
  Object? allError;

  /// Gates per coin: a request for the coin waits for its gate.
  final Map<String, Completer<void>> gates = {};

  /// When set, every request waits for it.
  Completer<void>? gate;

  /// Every requested coin in order.
  final List<String> requests = [];

  /// The number of requests running now, and the most at once so far.
  int running = 0;
  int maxRunning = 0;

  /// The number of requests for [coin].
  int requestsFor(String coin) => requests.where((c) => c == coin).length;

  @override
  Future<String?> fetchIcon(String coin) async {
    requests.add(coin);
    running++;
    if (running > maxRunning) {
      maxRunning = running;
    }
    try {
      if (gate case final g?) {
        await g.future;
      }
      if (gates[coin] case final g?) {
        await g.future;
      }
      if (allError case final error?) {
        throw error;
      }
      if (errors[coin] case final error?) {
        throw error;
      }
      return icons[coin];
    } finally {
      running--;
    }
  }
}
