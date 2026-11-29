import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/coin_icon_repository.dart';
import '../data/settings_store.dart';

/// The icon of one coin as the feed has it (017 data model).
sealed class CoinIconState {
  const CoinIconState();
}

/// Not asked for yet, or being looked up or downloaded.
final class CoinIconLoading extends CoinIconState {
  const CoinIconLoading();
}

/// The SVG text of the coin's icon; final for the run.
final class CoinIconReady extends CoinIconState {
  const CoinIconReady(this.svg);

  final String svg;
}

/// The coin has no icon: unknown to the service, or the last download failed.
final class CoinIconMissing extends CoinIconState {
  const CoinIconMissing();
}

/// Coin icons for the whole app (research D4): each coin is looked up in the
/// store, otherwise downloaded once, at most [maxParallel] at a time; a coin
/// without an icon is asked for again only [retryAfter] after its last miss.
/// Widgets call [ensure] and never wait: they show the badge until the state
/// is [CoinIconReady].
class CoinIconFeed extends ChangeNotifier {
  CoinIconFeed({
    CoinIconRepository? repository,
    SettingsStore? store,
    DateTime Function()? now,
    Future<bool> Function(String svg)? canRender,
  })  : _repository = repository,
        _store = store ?? SettingsStore(),
        _now = now ?? DateTime.now,
        _canRender = canRender ?? renders {
    // The compiled icons of a 200-symbol list stay cached for the run, so
    // scrolling back never compiles an SVG again (SC-001; on the web the
    // compile runs on the UI thread). Each entry is about 1 KB.
    if (svg.cache.maximumSize < compiledCacheSize) {
      svg.cache.maximumSize = compiledCacheSize;
    }
  }

  /// The least number of compiled SVGs `flutter_svg` keeps.
  static const int compiledCacheSize = 256;

  final CoinIconRepository? _repository;
  final SettingsStore _store;
  final DateTime Function() _now;
  final Future<bool> Function(String svg) _canRender;

  /// The most downloads at once.
  static const int maxParallel = 4;

  /// The least time between two downloads of a coin without an icon.
  static const Duration retryAfter = Duration(hours: 24);

  /// The largest accepted icon, in UTF-8 bytes.
  static const int maxBytes = 32 * 1024;

  final Map<String, CoinIconState> _states = {};

  /// Coins looked up or downloaded right now.
  final Set<String> _pending = {};

  /// The last miss per coin, from the store and this run.
  Map<String, DateTime>? _misses;
  Future<Map<String, DateTime>>? _missesLoad;

  int _running = 0;
  final Queue<Completer<void>> _waiting = Queue();
  bool _disposed = false;

  /// The state of [coin] (upper-case ticker); [CoinIconLoading] before the
  /// first [ensure].
  CoinIconState stateOf(String coin) =>
      _states[coin] ?? const CoinIconLoading();

  /// Makes [coin]'s icon available: from memory, the store or a download.
  /// Returns at once; listeners hear of every change of state.
  void ensure(String coin) {
    if (_repository == null || _disposed || _pending.contains(coin)) {
      return;
    }
    final state = _states[coin];
    if (state is CoinIconReady) {
      return;
    }
    if (state is CoinIconMissing && !_dueAgain(_misses?[coin])) {
      return;
    }
    _pending.add(coin);
    unawaited(_resolve(coin, firstLook: state == null));
  }

  /// Whether a coin last missed at [missedAt] may be asked for again.
  bool _dueAgain(DateTime? missedAt) =>
      missedAt == null || _now().difference(missedAt) >= retryAfter;

  Future<void> _resolve(String coin, {required bool firstLook}) async {
    try {
      if (firstLook) {
        final stored = await _store.loadCoinIcon(coin);
        if (_disposed) {
          return;
        }
        if (stored != null) {
          _set(coin, CoinIconReady(stored));
          return;
        }
        final misses = await _loadMisses();
        if (_disposed) {
          return;
        }
        if (!_dueAgain(misses[coin])) {
          _set(coin, const CoinIconMissing());
          return;
        }
      } else {
        _set(coin, const CoinIconLoading());
      }
      final svg = await _download(coin);
      if (_disposed) {
        return;
      }
      final misses = await _loadMisses();
      if (_disposed) {
        return;
      }
      if (svg != null) {
        _set(coin, CoinIconReady(svg));
        // A write that fails (full web storage) keeps the icon for this run
        // only (research D12).
        await _store.saveCoinIcon(coin, svg);
        if (misses.remove(coin) != null) {
          await _store.saveCoinIconMisses(misses);
        }
      } else {
        misses[coin] = _now().toUtc();
        _set(coin, const CoinIconMissing());
        await _store.saveCoinIconMisses(misses);
      }
    } finally {
      _pending.remove(coin);
    }
  }

  /// A valid icon for [coin], or null for every kind of miss.
  Future<String?> _download(String coin) async {
    final repository = _repository;
    if (repository == null) {
      return null;
    }
    await _acquire();
    try {
      if (_disposed) {
        return null;
      }
      final String? svg;
      try {
        svg = await repository.fetchIcon(coin);
      } on Object {
        return null;
      }
      if (svg == null ||
          utf8.encode(svg).length > maxBytes ||
          !isSvg(svg) ||
          _disposed ||
          !await _canRender(svg)) {
        return null;
      }
      return svg;
    } finally {
      _release();
    }
  }

  Future<Map<String, DateTime>> _loadMisses() async {
    if (_misses case final misses?) {
      return misses;
    }
    final loaded = await (_missesLoad ??= _store.loadCoinIconMisses());
    return _misses ??= {...loaded};
  }

  Future<void> _acquire() {
    if (_running < maxParallel) {
      _running++;
      return Future.value();
    }
    final turn = Completer<void>();
    _waiting.add(turn);
    return turn.future;
  }

  /// Hands the slot to the next waiting download, or frees it.
  void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeFirst().complete();
    } else {
      _running--;
    }
  }

  void _set(String coin, CoinIconState state) {
    final before = stateOf(coin);
    _states[coin] = state;
    if (before.runtimeType != state.runtimeType && !_disposed) {
      notifyListeners();
    }
  }

  /// Whether [svg] compiles with the renderer (research D11): an SVG using
  /// features `flutter_svg` does not support must not be stored.
  static Future<bool> renders(String svg) async {
    try {
      final info = await vg.loadPicture(SvgStringLoader(svg), null);
      info.picture.dispose();
      return true;
    } on Object {
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
