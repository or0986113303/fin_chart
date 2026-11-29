import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/alert_notifier.dart';
import '../data/market_hub.dart';
import '../data/market_repository.dart';
import '../l10n/app_strings.dart';
import '../models/alert.dart';
import '../models/drawing.dart';
import '../models/listing.dart';
import '../util/format.dart';
import 'app_state.dart';

/// The kind of line an alert belongs to.
enum AlertLineKind { hline, trend }

/// One firing of an alert, delivered once (contracts "AlertMonitor").
@immutable
class AlertFiring {
  const AlertFiring({
    required this.symbol,
    required this.drawingId,
    required this.kind,
    required this.level,
    required this.price,
    required this.time,
  });

  final String symbol;
  final String drawingId;
  final AlertLineKind kind;

  /// The line's level when it fired.
  final double level;

  /// The live price that reached it.
  final double price;
  final DateTime time;

  @override
  String toString() =>
      'AlertFiring($symbol $drawingId ${kind.name} $level at $price)';
}

/// Watches the live prices of every symbol with a waiting alert, app-wide
/// and also while the app is hidden (research.md D7), and delivers each
/// firing once: on [firings] in front, as a system notification in the
/// background, or queued until the app is in front again.
///
/// Uses no timers: every evaluation happens while a price event is handled.
class AlertMonitor extends ChangeNotifier {
  AlertMonitor({
    required this.state,
    required this.hub,
    required this.notifier,
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc()) {
    state.addListener(_follow);
    _follow();
    _refreshPermission().ignore();
  }

  final AppState state;

  /// The repositories of the offered markets (018).
  final MarketHub hub;

  /// The Binance spot repository: until the monitor works per market (018
  /// T044), only alerts of Binance spot keys are watched.
  MarketRepository get repository => hub.repositoryOf(Market.binanceSpot);
  final AlertNotifier notifier;
  final DateTime Function() _now;

  final StreamController<AlertFiring> _firings =
      StreamController<AlertFiring>.broadcast(sync: true);

  /// The symbols of the current subscription.
  Set<String> _watched = const {};
  StreamSubscription<LiveEvent<PriceUpdate>>? _subscription;

  bool _inFront = true;

  /// Firings that happened while hidden without notifications.
  final List<AlertFiring> _pending = [];

  NotificationPermission _permission = NotificationPermission.notAsked;
  bool _disposed = false;

  /// The symbols with a waiting alert.
  Set<String> get symbols => {
        for (final entry in state.alertDrawings)
          if (entry.drawing.alert?.state == AlertState.waiting) entry.symbol,
      };

  /// The last known notification permission.
  NotificationPermission get notificationPermission => _permission;

  /// Firings to show in the app.
  Stream<AlertFiring> get firings => _firings.stream;

  /// Whether the app is shown (from `AppLifecycleListener`); coming to the
  /// front delivers the queued firings.
  void setInFront(bool inFront) {
    _inFront = inFront;
    if (inFront) {
      final queued = List.of(_pending);
      _pending.clear();
      queued.forEach(_firings.add);
      _refreshPermission().ignore();
    }
  }

  /// Asks for notification permission when it was not asked yet; called when
  /// an alert is turned on.
  Future<NotificationPermission> ensurePermission() async {
    var p = await notifier.permission();
    if (p == NotificationPermission.notAsked) {
      p = await notifier.requestPermission();
    }
    _setPermission(p);
    return p;
  }

  /// Asks for notification permission again (the alert list's banner).
  Future<NotificationPermission> requestPermission() async {
    final p = await notifier.requestPermission();
    _setPermission(p);
    return p;
  }

  /// The current time, as used for levels and quiet periods.
  DateTime get now => _now();

  Future<void> _refreshPermission() async {
    _setPermission(await notifier.permission());
  }

  void _setPermission(NotificationPermission p) {
    if (_disposed || p == _permission) {
      return;
    }
    _permission = p;
    notifyListeners();
  }

  /// Keeps one subscription for [symbols], replaced when the set changes.
  void _follow() {
    final next = {
      for (final key in symbols)
        if (Listing.parse(key)?.market == Market.binanceSpot) key,
    };
    if (setEquals(next, _watched)) {
      return;
    }
    _subscription?.cancel().ignore();
    _subscription = null;
    _watched = next;
    if (next.isNotEmpty) {
      _subscription = repository.watchPrices(next).listen(_onEvent);
    }
  }

  void _onEvent(LiveEvent<PriceUpdate> event) {
    // A reconnect needs nothing: the stored sides catch a crossing missed
    // meanwhile with the next price (research.md D9).
    if (event is LiveUpdate<PriceUpdate>) {
      _onPrice(event.value);
    }
  }

  void _onPrice(PriceUpdate update) {
    final time = _now();
    for (final drawing in state.drawingsFor(update.symbol)) {
      // Only lines carry alerts (011 research D1).
      if (drawing is! LineDrawing) {
        continue;
      }
      final alert = drawing.alert;
      if (alert == null || alert.state != AlertState.waiting) {
        continue;
      }
      final level = alertLevel(drawing, time);
      if (level == null) {
        continue;
      }
      final result = evaluateAlert(alert, level, update.price, time);
      if (result.next != alert) {
        state.updateAlert(update.symbol, drawing.id, result.next).ignore();
      }
      if (result.fired) {
        _deliver(
          AlertFiring(
            symbol: update.symbol,
            drawingId: drawing.id,
            kind: switch (drawing) {
              HorizontalLine() => AlertLineKind.hline,
              TrendLine() => AlertLineKind.trend,
            },
            level: level,
            price: update.price,
            time: time,
          ),
        );
      }
    }
  }

  void _deliver(AlertFiring firing) {
    if (_inFront) {
      _firings.add(firing);
      return;
    }
    _deliverHidden(firing).ignore();
  }

  Future<void> _deliverHidden(AlertFiring firing) async {
    final p = await notifier.permission();
    _setPermission(p);
    if (_disposed) {
      return;
    }
    if (_inFront) {
      // Shown again meanwhile.
      _firings.add(firing);
      return;
    }
    if (p != NotificationPermission.granted) {
      _pending.add(firing);
      return;
    }
    final strings = AppStrings.forLanguage(state.language);
    await notifier.show(
      strings.alertTitle(firing.symbol),
      strings.alertBody(formatPrice(firing.level), formatPrice(firing.price)),
      strings.alertChannelName,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    state.removeListener(_follow);
    _subscription?.cancel().ignore();
    _subscription = null;
    _firings.close().ignore();
    super.dispose();
  }
}
