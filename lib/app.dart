import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/alert_notifier.dart';
import 'data/coin_icon_repository.dart';
import 'data/market_hub.dart';
import 'data/market_repository.dart';
import 'data/onchain_repository.dart';
import 'l10n/app_strings.dart';
import 'models/app_language.dart';
import 'models/listing.dart';
import 'routing/app_routes.dart';
import 'screens/alerts_screen.dart';
import 'screens/chart_screen.dart';
import 'screens/watchlist_screen.dart';
import 'state/alert_monitor.dart';
import 'state/app_state.dart';
import 'data/holder_supply_repository.dart';
import 'state/coin_icon_feed.dart';
import 'state/holders_feed.dart';
import 'state/mvrv_feed.dart';
import 'state/stablecoin_feed.dart';
import 'util/app_version.dart';
import 'util/format.dart';

/// The asset holding the web3icons MIT licence notice (017 research D1).
const String web3iconsLicenseAsset = 'assets/licenses/web3icons.txt';

bool _licensesAdded = false;

/// Adds the licence notices of the bundled and downloaded icons to the
/// licence page, once per run.
void addAppLicenses() {
  if (_licensesAdded) {
    return;
  }
  _licensesAdded = true;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['web3icons'],
      await rootBundle.loadString(web3iconsLicenseAsset),
    );
  });
}

class FinChartApp extends StatefulWidget {
  const FinChartApp({
    super.key,
    required this.state,
    required this.repository,
    this.markets,
    this.notifier,
    this.onChain,
    this.holders,
    this.coinIcons,
    this.appVersion = appVersionDefine,
  });

  final AppState state;

  /// The app's version as `<version>+<build>` (030 research D2): the define
  /// of a release build by default; anything else is a development build.
  final String appVersion;

  /// The Binance spot market (as before 018).
  final MarketRepository repository;

  /// Further markets (018): they are added to, or replace, the Binance spot
  /// [repository] in the app's [MarketHub]; none means Binance spot only.
  final Map<Market, MarketRepository>? markets;

  /// On-chain values for the MVRV Z-Score sub-pane; none means no asset is
  /// supported (tests that do not pass a fake never reach the network).
  final OnChainRepository? onChain;

  /// Coins held per holder group for the holder sub-pane (029); none means
  /// the values are unavailable (tests that do not pass a fake never reach
  /// the network).
  final HolderSupplyRepository? holders;

  /// Coin icons (017); none means badges only (tests that do not pass a fake
  /// never reach the network).
  final CoinIconRepository? coinIcons;

  /// System notifications of alerts; the platform's when null (none under
  /// `flutter test`).
  final AlertNotifier? notifier;

  @override
  State<FinChartApp> createState() => _FinChartAppState();
}

class _FinChartAppState extends State<FinChartApp> {
  /// The repositories of the offered markets (018 research D2).
  late final MarketHub _hub = MarketHub({
    Market.binanceSpot: widget.repository,
    ...?widget.markets,
  });

  /// Watches the alerts of every symbol while the app runs, also hidden.
  late final AlertMonitor _monitor = AlertMonitor(
    state: widget.state,
    hub: _hub,
    notifier: widget.notifier ?? platformAlertNotifier(),
  );

  /// MVRV Z-Scores per asset, shared by every chart page of this run.
  late final MvrvFeed _mvrv = MvrvFeed(repository: widget.onChain);

  /// Stablecoin issuance and redemption, shared by every chart page of this
  /// run (024 research D4).
  late final StablecoinFeed _stablecoins =
      StablecoinFeed(repository: widget.onChain);

  /// Coins held per holder group, shared by every chart page (029 research
  /// D5).
  late final HoldersFeed _holders = HoldersFeed(repository: widget.holders);

  /// Coin icons, shared by every page of this run (017 research D4).
  late final CoinIconFeed _icons = CoinIconFeed(repository: widget.coinIcons);

  /// Shows fired alerts on whatever page is open.
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _navigator = GlobalKey<NavigatorState>();

  StreamSubscription<AlertFiring>? _firings;

  /// Tells the monitor whether the app is in front.
  AppLifecycleListener? _lifecycle;

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    addAppLicenses();
    _firings = _monitor.firings.listen(_showFiring);
    _lifecycle = AppLifecycleListener(
      onShow: () => _monitor.setInFront(true),
      onHide: () => _monitor.setInFront(false),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _firings?.cancel().ignore();
    _monitor.dispose();
    _mvrv.dispose();
    _stablecoins.dispose();
    _holders.dispose();
    _icons.dispose();
    super.dispose();
  }

  void _showFiring(AlertFiring firing) {
    final strings = AppStrings.forLanguage(_state.language);
    _messenger.currentState?.showSnackBar(
      SnackBar(
        key: const Key('alert-snackbar'),
        content: Text(
          strings.alertFired(
            strings.titleOf(firing.symbol),
            formatPrice(firing.level),
            formatPrice(firing.price),
          ),
        ),
        action: SnackBarAction(
          key: const Key('alert-snackbar-open'),
          label: strings.openChart,
          onPressed: () => _navigator.currentState
              ?.pushNamed(ChartRoute(firing.symbol).location),
        ),
      ),
    );
  }

  /// Builds the page for [route]. The route's location becomes the route
  /// name, which the navigator reports to the browser as the URL.
  Route<void> _buildRoute(AppRoute route) {
    final settings = RouteSettings(name: route.location);
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => switch (route) {
        HomeRoute() => WatchlistScreen(
            state: _state,
            hub: _hub,
            icons: _icons,
            appVersion: parseAppVersion(widget.appVersion),
          ),
        ChartRoute(:final symbol, :final interval) => ChartScreen(
            symbol: symbol,
            initialInterval: interval,
            state: _state,
            hub: _hub,
            monitor: _monitor,
            mvrv: _mvrv,
            stablecoins: _stablecoins,
            holders: _holders,
            icons: _icons,
          ),
        AlertsRoute() => AlertsScreen(state: _state, monitor: _monitor),
      },
    );
  }

  /// The start-up stack: a chart or alert list URL (e.g. after a browser
  /// reload) opens that page on top of the watchlist, so going back still
  /// reaches the list.
  List<Route<dynamic>> _initialRoutes(String initialRoute) {
    final route = AppRoute.parse(initialRoute);
    return [
      _buildRoute(const HomeRoute()),
      if (route is! HomeRoute) _buildRoute(route),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilding MaterialApp with a new locale keeps the navigator and its
    // pages (the initial routes are generated once), so a language change
    // keeps the open page and its state.
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) => MaterialApp(
        title: 'FinChart',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        navigatorKey: _navigator,
        // The language follows only the in-app setting, never the device.
        locale: appLocale(_state.language),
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
