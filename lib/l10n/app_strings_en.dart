import '../models/moon_phase.dart';
import 'app_strings.dart';

/// English texts.
final class AppStringsEn extends AppStrings {
  const AppStringsEn();

  @override
  String get languageName => 'English';
  @override
  String get menuTooltip => 'Menu';
  @override
  String get language => 'Language';
  @override
  String get aboutMenu => 'About';
  @override
  String appVersion(String version, String build) => '$version (build $build)';
  @override
  String get developmentBuild => 'Development build';

  @override
  String get watchlistTitle => 'Watchlist';
  @override
  String get refresh => 'Refresh';
  @override
  String get addSymbol => 'Add symbol';
  @override
  String get remove => 'Remove';
  @override
  String get retry => 'Retry';
  @override
  String get liveReconnecting => 'Not live, reconnecting';
  @override
  String pricesError(String market, String detail) =>
      'Could not load $market prices: $detail';
  @override
  String get emptyWatchlistHint =>
      'Tap "+" at the bottom right to add a symbol';
  @override
  String symbolAlreadyInWatchlist(String symbol) =>
      '$symbol is already in the watchlist';
  @override
  String get searchHint => 'Enter a symbol, e.g. BTCUSDT';
  @override
  String get searchNoMatch =>
      'No matching symbol; press Enter to add the code as typed';

  @override
  String get indicators => 'Indicators';
  @override
  String get noData => 'No data';
  @override
  String get fitPrices => 'Fit prices to candles';
  @override
  String ohlcLegend(String open, String high, String low, String close) =>
      'O $open  H $high  L $low  C $close';
  @override
  String bandLegend(String label, String upper, String middle, String lower) =>
      '$label U $upper  M $middle  L $lower';
  @override
  String moonPhaseName(MoonPhase phase) => switch (phase) {
        MoonPhase.newMoon => 'New moon',
        MoonPhase.fullMoon => 'Full moon',
      };
  @override
  String moonPhaseLegend(String name, String moment) => '$name $moment UTC';

  @override
  String networkError(String detail) =>
      'Cannot reach the market data server: $detail';
  @override
  String serverError(int status, String detail) =>
      'Market data server responded $status: $detail';

  @override
  String get panePrice => 'Price chart (candles)';
  @override
  String get paneVolume => 'Volume';
  @override
  String get paneDelta => 'Delta/CVD';
  @override
  String get paneRsi => 'RSI';
  @override
  String get paneMacd => 'MACD';
  @override
  String get paneMvrv => 'MVRV Z';

  @override
  String get holdersTitle => 'Holders';
  @override
  String get holdersHint =>
      'BTC and ETH held by long and short-term holders or by wallet size';
  @override
  String get holdersFormTime => 'Holding time';
  @override
  String get holdersFormAmount => 'Wallet size';
  @override
  String get holdersMoreThanYear => 'Over 1 year';
  @override
  String get holdersLessThanYear => 'Under 1 year';
  @override
  String get holdersUnsupported => 'Only for BTC and ETH';
  @override
  String get holdersBtcOnly => 'Wallet size: BTC only';
  @override
  String get holdersLoading => 'Loading…';
  @override
  String get holdersUnavailable => 'Values unavailable – tap to retry';
  @override
  String holdersDay(String date) => date;
  @override
  String holdersDaily(String date) => '$date (daily)';
  @override
  String holdersLatest(String date) => 'Latest $date';
  @override
  String get stablecoinTitle => 'Stablecoin issuance / redemption';
  @override
  String get stablecoinHint => 'USDT and USDC created and redeemed per day';
  @override
  String get stablecoinFormIssuedRedeemed => 'Issued / redeemed';
  @override
  String get stablecoinFormNet => 'Net change';
  @override
  String get stablecoinLoading => 'Loading…';
  @override
  String get stablecoinUnavailable => 'Values unavailable – tap to retry';
  @override
  String stablecoinDay(String date) => date;
  @override
  String stablecoinDaily(String date) => '$date (daily)';
  @override
  String stablecoinWeek(String date) => 'Week of $date';
  @override
  String stablecoinLatest(String date) => 'Latest $date';
  @override
  String get mvrvLoading => 'Loading…';
  @override
  String get mvrvUnavailable => 'Values unavailable – tap to retry';
  @override
  String get mvrvUnsupported => 'Not available for this asset';

  @override
  String get moonPhasesTitle => 'Moon phases';

  @override
  String get moonPhasesHint => 'New and full moons, on every chart';

  @override
  String get dateLinesTitle => 'Date lines';

  @override
  String get dateLinesHint =>
      'Day, week, month or year starts by interval, on every chart';
  @override
  String mvrvLatest(String value, String date) => 'Latest $value ($date)';
  @override
  String get cvdLabelNone => 'CVD';
  @override
  String get cvdLabelDaily => 'CVD (daily)';
  @override
  String get cvdLabelWeekly => 'CVD (weekly)';

  @override
  String get marketKindSpot => 'Spot';

  @override
  String get marketKindPerpetual => 'Perpetual';

  @override
  String sourceAndKind(String source, String kind) => '$source · $kind';

  @override
  String chartTitleSemantics(String symbol, String source, String kind) =>
      '$symbol, $source, $kind';

  @override
  String get perpetualMark => 'Perp';

  @override
  String get searchAll => 'All';

  @override
  String searchFailed(String source) => 'Could not search $source';

  @override
  String get searchRetry => 'Retry';

  @override
  String get rowNotLive => 'Not live';

  @override
  String listingTitle(String symbol, String source, String? kind) =>
      kind == null ? '$symbol · $source' : '$symbol · $source · $kind';

  @override
  String paneOff(String pane) => '$pane (off)';
  @override
  String get moveUp => 'Move up';
  @override
  String get moveDown => 'Move down';
  @override
  String get apply => 'Apply';
  @override
  String get applyMacd => 'Apply MACD settings';
  @override
  String get maSectionTitle => 'Moving averages';
  @override
  String get noIndicators => 'No indicators added';
  @override
  String get maPeriodLabel => 'Period (e.g. 50, 100, 200)';
  @override
  String get addMovingAverage => 'Add moving average';
  @override
  String maPeriodError(int min, int max) =>
      'Period must be an integer from $min to $max';
  @override
  String get maDuplicate => 'This moving average already exists';
  @override
  String get bollingerTitle => 'Bollinger Bands (price chart)';
  @override
  String get period => 'Period';
  @override
  String get bollingerMultiplier => 'Standard deviation multiplier';
  @override
  String bollingerError(
    int min,
    int max,
    String minMultiplier,
    String maxMultiplier,
  ) =>
      'Period must be $min–$max, multiplier $minMultiplier–$maxMultiplier';
  @override
  String get volumeTitle => 'Volume (sub-pane)';
  @override
  String get volumeMaPeriod => 'Volume moving average period';
  @override
  String periodRangeError(int min, int max) => 'Period must be $min–$max';
  @override
  String get deltaSectionTitle => 'Volume Delta/CVD (one sub-pane)';
  @override
  String get deltaHistogram => 'Delta histogram';
  @override
  String get deltaHistogramHint =>
      'Taker buy volume minus taker sell volume per candle';
  @override
  String get cvdLine => 'CVD line';
  @override
  String get cvdLineHint =>
      'Running sum of Delta, from the first loaded candle or each period (UTC)';
  @override
  String get cvdResetNone => 'No reset';
  @override
  String get cvdResetDaily => 'Daily';
  @override
  String get cvdResetWeekly => 'Weekly';
  @override
  String get rsiTitle => 'RSI (sub-pane)';
  @override
  String get rsiPeriod => 'RSI period';
  @override
  String get macdTitle => 'MACD (sub-pane)';
  @override
  String get macdFast => 'Fast';
  @override
  String get macdSlow => 'Slow';
  @override
  String get macdSignal => 'Signal';
  @override
  String macdError(int min, int max) =>
      'Periods must be $min–$max and fast below slow';
  @override
  String get paneOrderTitle => 'Chart order';
  @override
  String get paneOrderHint =>
      'Top to bottom; sub-panes that are off are hidden but keep their place';
  @override
  String get resetChart => 'Reset this chart';
  @override
  String resetChartMessage(String symbol) =>
      'The indicators of $symbol return to the default setup, and all of its '
      'charts to the default view.';
  @override
  String get makeDefault => 'Make default';
  @override
  String makeDefaultMessage(String symbol) =>
      'Symbols opened for the first time from now on start with the setup of '
      '$symbol; other symbols stay unchanged.';
  @override
  String get cancel => 'Cancel';
  @override
  String get confirm => 'Confirm';
  @override
  String get sort => 'Sort';
  @override
  String get sortManual => 'Manual order';
  @override
  String get sortNameAsc => 'Name A to Z';
  @override
  String get sortNameDesc => 'Name Z to A';
  @override
  String get sortPriceAsc => 'Price, low to high';
  @override
  String get sortPriceDesc => 'Price, high to low';
  @override
  String get sortChangeAsc => 'Change, low to high';
  @override
  String get sortChangeDesc => 'Change, high to low';
  @override
  String get rowMenu => 'More actions';
  @override
  String get listAll => 'All';
  @override
  String get newGroup => 'New group';
  @override
  String get renameGroup => 'Rename group';
  @override
  String get deleteGroup => 'Delete group';
  @override
  String deleteGroupMessage(String name) =>
      'Delete the group "$name"? Its symbols stay in All.';
  @override
  String get groupName => 'Group name';
  @override
  String get groupNameEmpty => 'Enter a group name';
  @override
  String get groupNameDuplicate => 'This name is already used';
  @override
  String groupNameTooLong(int max) => 'At most $max characters';
  @override
  String get save => 'Save';
  @override
  String get emptyGroupHint =>
      'No symbols in this group yet. Add one with +, or from a row menu in All.';
  @override
  String get groups => 'Groups';
  @override
  String get noGroupsHint =>
      'No groups yet. Create one with New group at the top of the list.';
  @override
  String symbolAlreadyInGroup(String symbol, String group) =>
      '$symbol is already in $group';
  @override
  String get toolHorizontalLine => 'Horizontal line';
  @override
  String get toolTrendLine => 'Trend line';

  @override
  String get toolFibonacci => 'Fibonacci retracement';
  @override
  String get toolText => 'Text';

  @override
  String get toolVerticalLine => 'Vertical line';
  @override
  String get deleteDrawing => 'Delete drawing';
  @override
  String get noteAddTitle => 'Add text';
  @override
  String get noteEditTitle => 'Edit text';
  @override
  String get noteHint => 'Enter text';
  @override
  String get drawingStyleTooltip => 'Style';
  @override
  String get drawingStyleTitle => 'Drawing style';
  @override
  String get drawingColorLabel => 'Colour';
  @override
  String get drawingWidthLabel => 'Line width';
  @override
  String get drawingTextSizeLabel => 'Text size';
  @override
  String drawingColorOption(int n) => 'Colour $n';
  @override
  String drawingSizeOption(int n) => 'Size $n';
  @override
  String get alert => 'Alert';
  @override
  String get alertOff => 'Off';
  @override
  String get alertOnce => 'Once';
  @override
  String get alertEveryTime => 'Every time';
  @override
  String get alerts => 'Alerts';
  @override
  String get noAlertsHint =>
      'No alerts yet. Select a line on a chart and turn on its alert.';
  @override
  String get alertStateWaiting => 'Waiting';
  @override
  String get alertStateTriggered => 'Triggered';
  @override
  String get alertStateOff => 'Off';
  @override
  String get horizontalLine => 'Horizontal line';
  @override
  String get trendLine => 'Trend line';
  @override
  String get openChart => 'Open chart';
  @override
  String get deleteAlert => 'Delete alert';
  @override
  String get notificationsOff =>
      'Notifications are off: alerts show only while the app is in front.';
  @override
  String get allowNotifications => 'Allow';
  @override
  String get alertChannelName => 'Price alerts';
  @override
  String alertTitle(String symbol) => '$symbol price alert';
  @override
  String alertBody(String level, String price) => 'Reached $level, now $price';
  @override
  String alertFired(String symbol, String level, String price) =>
      '$symbol reached $level (now $price)';
}
