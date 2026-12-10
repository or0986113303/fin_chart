import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/bgeometrics_repository.dart';
import 'data/binance_repository.dart';
import 'data/bybit_repository.dart';
import 'data/coin_icon_repository.dart';
import 'data/coin_metrics_repository.dart';
import 'data/coinbase_repository.dart';
import 'data/hyperliquid_repository.dart';
import 'data/settings_store.dart';
import 'models/listing.dart';
import 'models/market_source.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(SettingsStore());
  await state.load();
  runApp(
    FinChartApp(
      state: state,
      repository: BinanceRepository(),
      // The five markets of 018 next to Binance spot.
      markets: {
        Market.bybitSpot: BybitRepository('spot'),
        Market.bybitPerpetual: BybitRepository('linear'),
        Market.hyperliquidSpot: HyperliquidRepository(MarketKind.spot),
        Market.hyperliquidPerpetual:
            HyperliquidRepository(MarketKind.perpetual),
        Market.coinbaseSpot: CoinbaseRepository(),
      },
      onChain: CoinMetricsRepository(),
      holders: BGeometricsRepository(),
      coinIcons: JsDelivrCoinIconRepository(),
    ),
  );
}
