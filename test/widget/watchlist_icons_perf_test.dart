import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/coin_icon_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_coin_icon_repository.dart';
import '../support/fake_repository.dart';

/// 200 symbols with 200 different coins, each with its own icon.
final List<String> symbols = [
  for (var i = 0; i < 200; i++) 'C${i}USDT',
];

String colorOf(int i) =>
    '#${(0x102030 + i * 0x010203).toRadixString(16).padLeft(6, '0')}';

FakeCoinIconRepository allIcons() => FakeCoinIconRepository(
      icons: {for (var i = 0; i < 200; i++) 'C$i': testSvg(colorOf(i))},
    );

/// The most a row may cost for drawing its coin icon instead of the badge,
/// in microseconds, when the list is built and when it is scrolled (SC-001,
/// SC-002; an absolute budget per row chosen by the owner on 2026-11-29, as
/// 013 budgets paint time per drawing).
const int rowBudgetMicros = 1000;

/// The most live price updates may slow down with icons (SC-001).
const double liveRatio = 1.10;

/// The times of one round of a mode, in microseconds, and the rows the
/// built list shows.
typedef Round = ({int build, int builtRows, int scroll, int live});

/// Every row avatar in the tree.
final Finder _avatars = find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith('avatar-');
});

void main() {
  late FakeRepository market;

  setUp(() {
    SharedPreferences.setMockInitialValues({'watchlist': symbols});
    market = FakeRepository()
      ..prices = {for (var i = 0; i < 200; i++) symbols[i]: 100.0 + i}
      ..enableLive();
  });

  /// Builds the watchlist, scrolls through all 200 rows (collecting the rows
  /// that showed an avatar) and delivers five rounds of 200 live prices.
  Future<Round> round(
    WidgetTester tester, {
    CoinIconRepository? icons,
    Set<String>? withAvatar,
  }) async {
    // A tall view (800 × 2400 logical px) builds about 30 rows at once, so the
    // per-row build cost is not one frame's timer noise spread over the 7
    // rows of the default view (018 legacy-design Decision Log).
    tester.view
      ..physicalSize = const Size(2400, 7200)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = AppState(SettingsStore());
    await state.load();
    final list = find.byType(ReorderableListView);
    final watch = Stopwatch()..start();
    await tester.pumpWidget(
      FinChartApp(state: state, repository: market, coinIcons: icons),
    );
    await tester.pumpAndSettle();
    final build = watch.elapsedMicroseconds;
    final builtRows = _avatars.evaluate().length;
    expect(builtRows, greaterThanOrEqualTo(25), reason: 'the tall view');

    watch.reset();
    for (var step = 0; step < 40; step++) {
      if (withAvatar != null) {
        for (final symbol in symbols) {
          if (find.byKey(ValueKey('row-$symbol')).evaluate().isNotEmpty &&
              find.byKey(ValueKey('avatar-$symbol')).evaluate().isNotEmpty) {
            withAvatar.add(symbol);
          }
        }
      }
      await tester.drag(list, const Offset(0, -400));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final scroll = watch.elapsedMicroseconds;

    // Five rounds of 200 live prices, so the measured time is well above the
    // timer noise of one frame.
    watch.reset();
    for (var r = 0; r < 5; r++) {
      for (var i = 0; i < symbols.length; i++) {
        market.pushPrice(symbols[i], 200.0 + r + i);
      }
      await tester.pumpAndSettle();
    }
    final live = watch.elapsedMicroseconds;

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    return (build: build, builtRows: builtRows, scroll: scroll, live: live);
  }

  int median(List<int> values) => (values.toList()..sort())[values.length ~/ 2];

  /// Compares [mode] with the list without a feed (badges only), alternating
  /// the two over [rounds] rounds after one warm-up each: building and
  /// scrolling may cost at most [rowBudgetMicros] more per row shown, live
  /// updates at most [liveRatio] times as long.
  Future<void> compare(
    WidgetTester tester,
    String name,
    Future<Round> Function() mode, {
    int rounds = 9,
  }) async {
    await round(tester);
    await mode();
    final base = <Round>[];
    final with_ = <Round>[];
    for (var r = 0; r < rounds; r++) {
      base.add(await round(tester));
      with_.add(await mode());
    }
    final builtRows = with_.first.builtRows;
    expect(builtRows, greaterThan(0));
    expect([for (final x in with_) x.builtRows], everyElement(builtRows));

    final bBuild = median([for (final x in base) x.build]);
    final wBuild = median([for (final x in with_) x.build]);
    final bScroll = median([for (final x in base) x.scroll]);
    final wScroll = median([for (final x in with_) x.scroll]);
    final bLive = median([for (final x in base) x.live]);
    final wLive = median([for (final x in with_) x.live]);
    final buildPerRow = (wBuild - bBuild) / builtRows;
    final scrollPerRow = (wScroll - bScroll) / symbols.length;
    debugPrint('$name build: $bBuild -> $wBuild us, '
        '${buildPerRow.toStringAsFixed(0)} us per row of $builtRows');
    debugPrint('$name scroll: $bScroll -> $wScroll us, '
        '${scrollPerRow.toStringAsFixed(0)} us per row of ${symbols.length}');
    debugPrint('$name live: $bLive -> $wLive us, '
        'ratio ${(wLive / bLive).toStringAsFixed(3)}');

    expect(buildPerRow, lessThanOrEqualTo(rowBudgetMicros),
        reason: '$name build');
    expect(scrollPerRow, lessThanOrEqualTo(rowBudgetMicros),
        reason: '$name scroll');
    expect(wLive, lessThanOrEqualTo(bLive * liveRatio), reason: '$name live');
  }

  testWidgets('SC-001 / SC-003: ready icons, every row has an avatar',
      (tester) async {
    final icons = allIcons();
    final withAvatar = <String>{};
    // The first round downloads and stores every icon, and proves that the
    // scroll passes every one of the 200 rows.
    await round(tester, icons: icons, withAvatar: withAvatar);
    expect(withAvatar, symbols.toSet());
    expect(icons.requests.toSet(), {for (var i = 0; i < 200; i++) 'C$i'});
    expect(icons.requests, hasLength(200));

    await compare(tester, 'ready', () => round(tester, icons: icons));
    expect(icons.requests, hasLength(200), reason: 'stored icons are reused');
  });

  testWidgets('SC-002: stored icons and a service that fails every request',
      (tester) async {
    final icons = allIcons();
    await round(tester, icons: icons);
    icons
      ..allError = const MarketDataException.network('offline')
      ..requests.clear();
    await compare(tester, 'offline', () => round(tester, icons: icons));
    expect(icons.requests, isEmpty);
  });
}
