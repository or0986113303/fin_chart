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
    bool showSource = false,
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
                showSource: showSource,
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

  group('the source overlay (017 US3)', () {
    Finder ring() => find.byKey(const Key('coin-source'));
    Finder sourceIcon() => find.byKey(const Key('coin-source-icon'));

    testWidgets('40 % of the avatar, at its bottom-right, inside its box',
        (tester) async {
      await pumpAvatar(tester, 'BTCUSDT', showSource: true);
      await tester.pumpAndSettle();
      final avatar = find.byKey(_avatarKey);
      expect(tester.getSize(avatar), const Size(40, 40));
      final icon = tester.getSize(sourceIcon());
      expect(icon.width, moreOrLessEquals(16));
      expect(icon.height, moreOrLessEquals(16));
      final ringSize = tester.getSize(ring());
      expect(ringSize.width, moreOrLessEquals(40 * 0.48));
      expect(ringSize.height, moreOrLessEquals(40 * 0.48));
      expect(
        tester.getBottomRight(ring()),
        offsetMoreOrLessEquals(tester.getBottomRight(avatar)),
      );
      expect(
        tester.getRect(ring()).center,
        offsetMoreOrLessEquals(tester.getRect(sourceIcon()).center),
      );
    });

    testWidgets('the ring is in the scaffold background colour',
        (tester) async {
      await pumpAvatar(tester, 'BTCUSDT', showSource: true);
      await tester.pumpAndSettle();
      final background =
          Theme.of(tester.element(ring())).scaffoldBackgroundColor;
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: ring(), matching: find.byType(DecoratedBox)).first,
      );
      expect(
        box.decoration,
        isA<BoxDecoration>()
            .having((d) => d.color, 'color', background)
            .having((d) => d.shape, 'shape', BoxShape.circle),
      );
    });

    testWidgets('the badge carries the overlay too, at the same place',
        (tester) async {
      await pumpAvatar(tester, 'KASUSDT', showSource: true);
      await tester.pumpAndSettle();
      expect(badge(), findsOneWidget);
      expect(sourceIcon(), findsOneWidget);
      expect(tester.getBottomRight(ring()),
          tester.getBottomRight(find.byKey(_avatarKey)));
    });

    testWidgets('only the source name is read', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAvatar(tester, 'KASUSDT', showSource: true);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Binance'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('KAS')), findsNothing);
      semantics.dispose();
    });

    testWidgets('no overlay unless asked', (tester) async {
      await pumpAvatar(tester, 'BTCUSDT');
      await tester.pumpAndSettle();
      expect(ring(), findsNothing);
      expect(sourceIcon(), findsNothing);
    });
  });

  // 018: the symbol is a listing key of any market.
  group('listing keys of other markets', () {
    testWidgets('the coin of the listing and the source of its market',
        (tester) async {
      final semantics = tester.ensureSemantics();
      for (final (key, coin, source) in [
        ('bybit-spot:KASUSDT', 'KAS', 'Bybit'),
        ('bybit-perpetual:BTCUSDT', 'BTC', 'Bybit'),
        ('hyperliquid-perpetual:kPEPE', 'KPEPE', 'Hyperliquid'),
        ('hyperliquid-spot:HYPE/USDC', 'HYPE', 'Hyperliquid'),
        ('coinbase-spot:ETH-USD', 'ETH', 'Coinbase'),
      ]) {
        repo.requests.clear();
        await pumpAvatar(tester, key, showSource: true);
        await tester.pumpAndSettle();
        expect(repo.requests, [coin], reason: key);
        expect(find.bySemanticsLabel(source), findsOneWidget, reason: key);
        await tester.pumpWidget(const SizedBox());
      }
      semantics.dispose();
    });

    testWidgets('a known coin shows its icon on every market', (tester) async {
      await pumpAvatar(tester, 'coinbase-spot:BTC-USD');
      await tester.pumpAndSettle();
      expect(icon(), findsOneWidget);
    });

    testWidgets('badge letters and colour come from the coin', (tester) async {
      await pumpAvatar(tester, 'bybit-spot:KASUSDT', noFeed: true);
      expect(find.text('KAS'), findsOneWidget);
      final box = tester.widget<DecoratedBox>(badge());
      expect((box.decoration as BoxDecoration).color, Color(badgeColor('KAS')));
      expect(badgeLetters('bybit-spot:KASUSDT'), 'KAS');
      expect(badgeLetters('hyperliquid-perpetual:kPEPE'), 'KPE');
      expect(badgeLetters('coinbase-spot:BTC-USD'), 'BTC');
      expect(badgeLetters('bybit-spot:ABC'), 'ABC');
    });
  });
}
