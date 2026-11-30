import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/screens/symbol_search_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repository.dart';

/// SC-004 (018): a watchlist mixed over all six markets against one of
/// Binance entries only, in the budget form of 017: building and scrolling
/// may cost at most [rowBudgetMicros] more per row, live price updates at
/// most [liveRatio] times as long. Both lists show letter badges, so only
/// the cost of several markets is measured.

/// The most a mixed row may cost more than a Binance row, in microseconds,
/// when the list is built and when it is scrolled (the 017 budget).
const int rowBudgetMicros = 1000;

/// The most live price updates of the mixed list may slow down.
const double liveRatio = 1.10;

/// One frame at 60 Hz, in microseconds: the budget of one search keystroke.
const int frameBudgetMicros = 16667;

const int rows = 200;

/// The source symbol of the [i]th listing on [market].
String sourceSymbol(Market market, int i) => switch (market) {
      Market.binanceSpot ||
      Market.bybitSpot ||
      Market.bybitPerpetual =>
        'C${i}USDT',
      Market.hyperliquidPerpetual => 'C$i',
      Market.hyperliquidSpot => 'C$i/USDC',
      Market.coinbaseSpot => 'C$i-USD',
    };

/// 200 listings spread over the six markets in turn.
final List<Listing> mixed = [
  for (var i = 0; i < rows; i++)
    Listing.of(
      Market.values[i % Market.values.length],
      sourceSymbol(Market.values[i % Market.values.length], i),
    )!,
];

/// 200 Binance spot listings.
final List<Listing> binanceOnly = [
  for (var i = 0; i < rows; i++)
    Listing.of(Market.binanceSpot, sourceSymbol(Market.binanceSpot, i))!,
];

typedef Round = ({int build, int builtRows, int scroll, int live});

final Finder _avatars = find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith('avatar-');
});

void main() {
  late Map<Market, FakeRepository> fakes;

  setUp(() {
    fakes = {
      for (final market in Market.values)
        market: FakeRepository()
          ..prices = {
            for (final l in [...mixed, ...binanceOnly])
              if (l.market == market) l.symbol: 100.0 + l.symbol.length,
          }
          ..enableLive(),
    };
  });

  /// Builds the watchlist of [listings], scrolls through all its rows
  /// (collecting the rows that showed an avatar into [shown]) and delivers
  /// five rounds of a live price for every row.
  Future<Round> round(
    WidgetTester tester,
    List<Listing> listings, {
    Set<String>? shown,
  }) async {
    // A tall view (800 × 2400 logical px) builds about 30 rows at once, so the
    // per-row build cost is not one frame's timer noise spread over the 7
    // rows of the default view (legacy-design Decision Log).
    tester.view
      ..physicalSize = const Size(2400, 7200)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'watchlist': [for (final l in listings) l.key],
    });
    final state = AppState(SettingsStore());
    await state.load();
    final list = find.byType(ReorderableListView);
    final watch = Stopwatch()..start();
    await tester.pumpWidget(FinChartApp(
      state: state,
      repository: fakes[Market.binanceSpot]!,
      markets: {
        for (final e in fakes.entries)
          if (e.key != Market.binanceSpot) e.key: e.value,
      },
    ));
    await tester.pumpAndSettle();
    final build = watch.elapsedMicroseconds;
    final builtRows = _avatars.evaluate().length;
    expect(builtRows, greaterThanOrEqualTo(25), reason: 'the tall view');

    watch.reset();
    for (var step = 0; step < 40; step++) {
      if (shown != null) {
        for (final l in listings) {
          if (find.byKey(ValueKey('avatar-${l.key}')).evaluate().isNotEmpty) {
            shown.add(l.key);
          }
        }
      }
      await tester.drag(list, const Offset(0, -400));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final scroll = watch.elapsedMicroseconds;

    watch.reset();
    for (var r = 0; r < 5; r++) {
      for (var i = 0; i < listings.length; i++) {
        final l = listings[i];
        fakes[l.market]!.pushPrice(l.symbol, 200.0 + r + i);
      }
      await tester.pumpAndSettle();
    }
    final live = watch.elapsedMicroseconds;

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    return (build: build, builtRows: builtRows, scroll: scroll, live: live);
  }

  int median(List<int> values) => (values.toList()..sort())[values.length ~/ 2];

  testWidgets(
      'SC-004: a watchlist mixed over six markets is as smooth as a Binance '
      'one', (tester) async {
    // The first round proves that the scroll passes every row and that each
    // market got its own stream of source symbols.
    final shown = <String>{};
    await round(tester, mixed, shown: shown);
    expect(shown, {for (final l in mixed) l.key});
    for (final market in Market.values) {
      expect(fakes[market]!.priceWatchArgs.first, {
        for (final l in mixed)
          if (l.market == market) l.symbol,
      });
    }

    await round(tester, binanceOnly);
    final base = <Round>[];
    final withMixed = <Round>[];
    for (var r = 0; r < 9; r++) {
      base.add(await round(tester, binanceOnly));
      withMixed.add(await round(tester, mixed));
    }
    final builtRows = withMixed.first.builtRows;
    expect(builtRows, greaterThan(0));

    final bBuild = median([for (final x in base) x.build]);
    final mBuild = median([for (final x in withMixed) x.build]);
    final bScroll = median([for (final x in base) x.scroll]);
    final mScroll = median([for (final x in withMixed) x.scroll]);
    final bLive = median([for (final x in base) x.live]);
    final mLive = median([for (final x in withMixed) x.live]);
    final buildPerRow = (mBuild - bBuild) / builtRows;
    final scrollPerRow = (mScroll - bScroll) / rows;
    debugPrint('mixed build: $bBuild -> $mBuild us, '
        '${buildPerRow.toStringAsFixed(0)} us per row of $builtRows');
    debugPrint('mixed scroll: $bScroll -> $mScroll us, '
        '${scrollPerRow.toStringAsFixed(0)} us per row of $rows');
    debugPrint('mixed live: $bLive -> $mLive us, '
        'ratio ${(mLive / bLive).toStringAsFixed(3)}');

    expect(buildPerRow, lessThanOrEqualTo(rowBudgetMicros), reason: 'build');
    expect(scrollPerRow, lessThanOrEqualTo(rowBudgetMicros), reason: 'scroll');
    expect(mLive, lessThanOrEqualTo(bLive * liveRatio), reason: 'live');
  });

  test('SC-004: the search filters 6 000 symbols per keystroke within a frame',
      () {
    final catalogs = {
      for (final market in Market.values)
        market: [for (var i = 0; i < 1000; i++) sourceSymbol(market, i)],
    };
    expect(catalogs.values.expand((c) => c), hasLength(6000));
    const keystrokes = ['c', 'c1', 'c12', 'c123', 'c12', 'c1', 'c', ''];
    // Warm up, then the median of nine runs per keystroke.
    for (final q in keystrokes) {
      searchListings(catalogs, q);
    }
    for (final q in keystrokes) {
      final times = <int>[];
      late List<Listing> results;
      for (var r = 0; r < 9; r++) {
        final watch = Stopwatch()..start();
        results = searchListings(catalogs, q);
        times.add(watch.elapsedMicroseconds);
      }
      final time = median(times);
      debugPrint('search "$q": $time us, ${results.length} results');
      expect(results.length, lessThanOrEqualTo(100), reason: q);
      expect(time, lessThanOrEqualTo(frameBudgetMicros), reason: q);
    }
    expect(searchListings(catalogs, 'c123'), hasLength(6));
  });
}
