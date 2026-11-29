import 'dart:async';

import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/market_source.dart';
import 'package:fin_chart/state/coin_icon_feed.dart';
import 'package:fin_chart/util/contrast.dart';
import 'package:fin_chart/widgets/coin_avatar.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_coin_icon_repository.dart';

const _avatarKey = Key('avatar');

void main() {
  late FakeCoinIconRepository repo;
  late CoinIconFeed feed;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = FakeCoinIconRepository(icons: {'BTC': testSvg()});
    feed = CoinIconFeed(
      repository: repo,
      store: SettingsStore(),
      canRender: (_) async => true,
    );
  });

  tearDown(() => feed.dispose());

  Future<void> pumpAvatar(
    WidgetTester tester,
    String symbol, {
    CoinIconFeed? withFeed,
    bool noFeed = false,
    double size = 40,
  }) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CoinAvatar(
                key: _avatarKey,
                symbol: symbol,
                size: size,
                feed: noFeed ? null : (withFeed ?? feed),
              ),
            ),
          ),
        ),
      );

  Finder badge() => find.byKey(const Key('coin-badge'));
  Finder icon() => find.byKey(const Key('coin-icon'));

  testWidgets('the badge while loading, then the icon at the same size',
      (tester) async {
    repo.gate = Completer<void>();
    await pumpAvatar(tester, 'BTCUSDT');
    expect(badge(), findsOneWidget);
    expect(icon(), findsNothing);
    expect(tester.getSize(find.byKey(_avatarKey)), const Size(40, 40));

    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(icon(), findsOneWidget);
    expect(badge(), findsNothing);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(tester.getSize(find.byKey(_avatarKey)), const Size(40, 40));
    expect(repo.requests, ['BTC']);
  });

  testWidgets('a missing icon shows the badge letters in the badge colour',
      (tester) async {
    await pumpAvatar(tester, 'KASUSDT');
    await tester.pumpAndSettle();
    expect(feed.stateOf('KAS'), isA<CoinIconMissing>());
    expect(badge(), findsOneWidget);
    final text = tester.widget<Text>(
      find.descendant(of: badge(), matching: find.byType(Text)),
    );
    expect(text.data, badgeLetters('KASUSDT'));
    final fill = Color(badgeColor('KAS'));
    expect(text.style?.color, textColorOn(fill));
    final box = tester.widget<DecoratedBox>(badge());
    expect(
      box.decoration,
      isA<BoxDecoration>()
          .having((d) => d.color, 'color', fill)
          .having((d) => d.shape, 'shape', BoxShape.circle),
    );
    expect(tester.getSize(find.byKey(_avatarKey)), const Size(40, 40));
  });

  testWidgets('a symbol without a coin shows its letters and asks nothing',
      (tester) async {
    await pumpAvatar(tester, 'abcdef', size: 32);
    await tester.pumpAndSettle();
    expect(find.text('ABC'), findsOneWidget);
    expect(repo.requests, isEmpty);
    expect(tester.getSize(find.byKey(_avatarKey)), const Size(32, 32));
  });

  testWidgets('without a feed the badge shows', (tester) async {
    await pumpAvatar(tester, 'BTCUSDT', noFeed: true);
    await tester.pumpAndSettle();
    expect(badge(), findsOneWidget);
    expect(repo.requests, isEmpty);
  });

  testWidgets('a new symbol asks for its coin', (tester) async {
    repo.icons['ETH'] = testSvg('#627EEA');
    await pumpAvatar(tester, 'BTCUSDT');
    await tester.pumpAndSettle();
    await pumpAvatar(tester, 'ETHUSDT');
    await tester.pumpAndSettle();
    expect(repo.requests, ['BTC', 'ETH']);
    expect(icon(), findsOneWidget);
  });

  testWidgets('an icon that fails to draw falls back to the badge',
      (tester) async {
    repo.icons['BTC'] = '<svg><path d="M0 0"/>';
    await pumpAvatar(tester, 'BTCUSDT');
    await tester.pumpAndSettle();
    expect(feed.stateOf('BTC'), isA<CoinIconReady>());
    expect(badge(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('neither the letters nor the picture are read (research D13)',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpAvatar(tester, 'KASUSDT');
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('KAS'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('KAS')), findsNothing);
    await pumpAvatar(tester, 'BTCUSDT');
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('BTC')), findsNothing);
    semantics.dispose();
  });
}
