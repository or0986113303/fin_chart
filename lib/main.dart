import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/binance_repository.dart';
import 'data/coin_icon_repository.dart';
import 'data/coin_metrics_repository.dart';
import 'data/settings_store.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(SettingsStore());
  await state.load();
  runApp(
    FinChartApp(
      state: state,
      repository: BinanceRepository(),
      onChain: CoinMetricsRepository(),
      coinIcons: JsDelivrCoinIconRepository(),
    ),
  );
}
