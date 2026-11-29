import 'package:fin_chart/data/market_hub.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_repository.dart';

void main() {
  test('repositoryFor gives the repository of each offered market', () {
    final binance = FakeRepository();
    final bybit = FakeRepository();
    final hub = MarketHub({
      Market.bybitPerpetual: bybit,
      Market.binanceSpot: binance,
    });
    expect(hub.repositoryFor(Market.binanceSpot), same(binance));
    expect(hub.repositoryFor(Market.bybitPerpetual), same(bybit));
  });

  test('repositoryFor is null for a market that is not offered', () {
    final hub = MarketHub({Market.binanceSpot: FakeRepository()});
    expect(hub.repositoryFor(Market.coinbaseSpot), isNull);
  });

  test('markets lists the offered markets in Market order', () {
    final hub = MarketHub({
      Market.coinbaseSpot: FakeRepository(),
      Market.binanceSpot: FakeRepository(),
      Market.hyperliquidSpot: FakeRepository(),
    });
    expect(hub.markets, [
      Market.binanceSpot,
      Market.hyperliquidSpot,
      Market.coinbaseSpot,
    ]);
  });

  test('repositoryOf never misses: a market not offered fails every fetch',
      () async {
    final binance = FakeRepository();
    final hub = MarketHub({Market.binanceSpot: binance});
    expect(hub.repositoryOf(Market.binanceSpot), same(binance));
    final none = hub.repositoryOf(Market.bybitSpot);
    expect(none, isA<UnavailableMarketRepository>());
    final notOffered = isA<MarketDataException>()
        .having((e) => e.kind, 'kind', MarketDataErrorKind.network);
    await expectLater(none.fetchPrices(), throwsA(notOffered));
    await expectLater(none.fetchCandles('BTCUSDT', '1d'), throwsA(notOffered));
    await expectLater(none.fetchDayOpens({'BTCUSDT'}), throwsA(notOffered));
    expect(await none.watchPrices({'BTCUSDT'}).toList(), isEmpty);
    expect(await none.watchCandles('BTCUSDT', '1d').toList(), isEmpty);
  });

  test('the map given is copied', () {
    final repositories = {Market.binanceSpot: FakeRepository()};
    final hub = MarketHub(repositories);
    repositories[Market.bybitSpot] = FakeRepository();
    expect(hub.markets, [Market.binanceSpot]);
  });
}
