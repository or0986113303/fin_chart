import 'package:material_ui/material_ui.dart';

import 'data/market_repository.dart';
import 'l10n/app_strings.dart';
import 'models/app_language.dart';
import 'routing/app_routes.dart';
import 'screens/chart_screen.dart';
import 'screens/watchlist_screen.dart';
import 'state/app_state.dart';

class FinChartApp extends StatelessWidget {
  const FinChartApp({super.key, required this.state, required this.repository});

  final AppState state;
  final MarketRepository repository;

  /// Builds the page for [route]. The route's location becomes the route
  /// name, which the navigator reports to the browser as the URL.
  Route<void> _buildRoute(AppRoute route) {
    final settings = RouteSettings(name: route.location);
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => switch (route) {
        HomeRoute() => WatchlistScreen(state: state, repository: repository),
        ChartRoute(:final symbol, :final interval) => ChartScreen(
            symbol: symbol,
            initialInterval: interval,
            state: state,
            repository: repository,
          ),
      },
    );
  }

  /// The start-up stack: a chart URL (e.g. after a browser reload) opens the
  /// chart on top of the watchlist, so going back still reaches the list.
  List<Route<dynamic>> _initialRoutes(String initialRoute) {
    final route = AppRoute.parse(initialRoute);
    return [
      _buildRoute(const HomeRoute()),
      if (route is ChartRoute) _buildRoute(route),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilding MaterialApp with a new locale keeps the navigator and its
    // pages (the initial routes are generated once), so a language change
    // keeps the open page and its state.
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'FinChart',
        debugShowCheckedModeBanner: false,
        // The language follows only the in-app setting, never the device.
        locale: appLocale(state.language),
        supportedLocales: [for (final l in AppLanguage.values) appLocale(l)],
        localizationsDelegates: const [
          AppStrings.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2962FF),
            brightness: Brightness.dark,
          ),
        ),
        onGenerateInitialRoutes: _initialRoutes,
        onGenerateRoute: (settings) =>
            _buildRoute(AppRoute.parse(settings.name)),
      ),
    );
  }
}
