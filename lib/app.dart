import 'package:material_ui/material_ui.dart';

import 'data/market_repository.dart';
import 'screens/watchlist_screen.dart';
import 'state/app_state.dart';

class FinChartApp extends StatelessWidget {
  const FinChartApp({super.key, required this.state, required this.repository});

  final AppState state;
  final MarketRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinChart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2962FF),
          brightness: Brightness.dark,
        ),
      ),
      home: WatchlistScreen(state: state, repository: repository),
    );
  }
}
