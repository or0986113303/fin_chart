import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/market_repository.dart';
import '../indicators/volume_delta.dart';
import '../models/app_language.dart';
import '../models/holder_supply.dart';
import '../models/listing.dart';
import '../models/market_source.dart';
import '../models/moon_phase.dart';
import '../models/pane_order.dart';
import 'app_strings_en.dart';
import 'app_strings_zh_hant.dart';

/// The locale of [language] for `MaterialApp.locale`. Traditional Chinese uses
/// the `Hant` script, so Material's own texts are Traditional Chinese too.
Locale appLocale(AppLanguage language) => switch (language) {
      AppLanguage.zhHant =>
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      AppLanguage.en => const Locale('en'),
    };

/// Every user-visible text of the app, implemented once per language
/// ([AppStringsZhHant], [AppStringsEn]); a missing text is an analyzer error.
///
/// Values are passed already formatted (prices through `formatPrice()`), so
/// each language only places them. Symbols, numbers, intervals and indicator
/// abbreviations are not translated.
///
/// To add a text: declare it here, then implement it in both languages.
abstract class AppStrings {
  const AppStrings();

  /// The strings of the current locale; needs [delegate] in the app.
  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings)!;

  static AppStrings forLanguage(AppLanguage language) => switch (language) {
        AppLanguage.zhHant => const AppStringsZhHant(),
        AppLanguage.en => const AppStringsEn(),
      };

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  // Language selector.

  /// The name of this language, written in this language.
  String get languageName;
  String get menuTooltip;
  String get language;

  // About (030).

  /// The watchlist menu entry that opens the about dialog.
  String get aboutMenu;

  /// The version line of a release build, e.g. `0.2.0 (build 2)`.
  String appVersion(String version, String build);

  /// The version line of every build not made by the release script.
  String get developmentBuild;

  // Watchlist and symbol search.

  String get watchlistTitle;
  String get refresh;
  String get addSymbol;
  String get remove;
  String get retry;

  /// Tooltip and semantics label of the not-live indication (the live
  /// connection is lost and being re-established).
  String get liveReconnecting;

  /// The prices of one market could not be loaded: the [market] name (see
  /// [marketName]) and the already rendered error text [detail] (see
  /// [errorText]).
  String pricesError(String market, String detail);

  /// A market named by its source as is and its translated kind
  /// (`Bybit · Perpetual`), as the search's and the watchlist's failure
  /// notices show it (018).
  String marketName(Market market) =>
      sourceAndKind(market.source.displayName, marketKind(market.kind));
  String get emptyWatchlistHint;
  String symbolAlreadyInWatchlist(String symbol);
  String get searchHint;
  String get searchNoMatch;

  // Chart page and chart legends.

  String get indicators;
  String get noData;

  /// Tooltip of the button that fits a moved price range to the candles
  /// again (022).
  String get fitPrices;
  String ohlcLegend(String open, String high, String low, String close);
  String bandLegend(String label, String upper, String middle, String lower);

  /// The name of a moon phase (023).
  String moonPhaseName(MoonPhase phase);

  /// The legend line of a moon phase at the crosshair: [name] from
  /// [moonPhaseName] and [moment] from `formatUtcMoment()`, in UTC.
  String moonPhaseLegend(String name, String moment);

  // Market data errors.

  String networkError(String detail);
  String serverError(int status, String detail);

  // Pane names and CVD labels.

  String get panePrice;
  String get paneVolume;
  String get paneDelta;
  String get paneRsi;
  String get paneMacd;
  String get paneMvrv;

  /// The holder sub-pane's name: coins held by holder group (029).
  String get holdersTitle;

  /// The explanation under the holder switch.
  String get holdersHint;

  /// The two forms of the holder sub-pane.
  String get holdersFormTime;
  String get holdersFormAmount;

  /// The holding-time groups: coins unmoved for over a year, and the rest.
  String get holdersMoreThanYear;
  String get holdersLessThanYear;

  /// Why the switch is off for a coin other than BTC and ETH.
  String get holdersUnsupported;

  /// Why the holding-amount form is off on ETH (research D4).
  String get holdersBtcOnly;

  /// The legend while the values load, and after a failure (tap to retry).
  String get holdersLoading;
  String get holdersUnavailable;

  /// The day of the values in the legend; [date] formatted.
  String holdersDay(String date);

  /// The day of an intraday candle: the values are of the whole day.
  String holdersDaily(String date);

  /// The latest published day.
  String holdersLatest(String date);

  /// The holder data source, credited in the legend (029 L5); a name, not
  /// translated.
  String get holdersSource => 'BGeometrics';

  /// The label of a holder group in the legend. The balance bands are
  /// amounts in coins and stay the same in every language.
  String holderGroupName(HolderGroup group) => switch (group) {
        HolderGroup.moreThanYear => holdersMoreThanYear,
        HolderGroup.lessThanYear => holdersLessThanYear,
        HolderGroup.under1 => '< 1',
        HolderGroup.from1To10 => '1–10',
        HolderGroup.from10To100 => '10–100',
        HolderGroup.from100To1k => '100–1K',
        HolderGroup.atLeast1k => '≥ 1K',
      };

  /// The stablecoin sub-pane (024): the indicator sheet switch and the pane
  /// order name.
  String get stablecoinTitle;

  /// The explanation under the stablecoin switch.
  String get stablecoinHint;

  /// The two forms of the stablecoin sub-pane.
  String get stablecoinFormIssuedRedeemed;
  String get stablecoinFormNet;

  /// The stablecoin legend while the values load, and after a failure
  /// (tap to retry).
  String get stablecoinLoading;
  String get stablecoinUnavailable;

  /// The day of a daily candle in the stablecoin legend; [date] formatted.
  String stablecoinDay(String date);

  /// The day of an intraday candle: the values are of the whole day.
  String stablecoinDaily(String date);

  /// The week of a weekly candle, from its first day [date].
  String stablecoinWeek(String date);

  /// The latest day published for every coin.
  String stablecoinLatest(String date);

  /// The on-chain data source, credited in the MVRV Z and stablecoin
  /// legends (024 FR-008, FR-008a); a name, not translated.
  String get onChainSource => 'Coin Metrics';

  /// Why MVRV Z is off for a symbol whose base asset has no on-chain values
  /// (the settings switch and the sub-pane).
  String get mvrvUnsupported;

  /// The title of the moon phase marks switch in the indicator sheet (023).
  String get moonPhasesTitle;

  /// The hint under the moon phase switch: the setting is app-wide.
  String get moonPhasesHint;

  /// The title of the date lines switch in the indicator sheet (025).
  String get dateLinesTitle;

  /// The hint under the date lines switch: the period follows the interval
  /// and the setting is app-wide.
  String get dateLinesHint;

  /// The MVRV Z-Score sub-pane while its values load.
  String get mvrvLoading;

  /// The MVRV Z-Score sub-pane when its values failed to load; tapping
  /// retries.
  String get mvrvUnavailable;

  /// The MVRV Z-Score legend of a candle after the latest published day:
  /// that day's [value] and its UTC [date], both formatted.
  String mvrvLatest(String value, String date);
  String get cvdLabelNone;
  String get cvdLabelDaily;
  String get cvdLabelWeekly;

  // Market source and kind (017). Source names are shown as is.

  /// A spot market.
  String get marketKindSpot;

  /// A perpetual futures market.
  String get marketKindPerpetual;

  /// The chart page line naming where the data comes from: the [source]
  /// name as is and the translated market [kind].
  String sourceAndKind(String source, String kind);

  /// What a screen reader reads for the chart page title: the [symbol], the
  /// [source] name as is and the translated market [kind], once each.
  String chartTitleSemantics(String symbol, String source, String kind);

  // More market sources (018 research D14).

  /// The short mark of a perpetual futures listing in rows and results.
  String get perpetualMark;

  /// The chip that shows every source or every market kind in the search.
  String get searchAll;

  /// The search notice of a source whose symbols could not be loaded; the
  /// [source] name is placed as is.
  String searchFailed(String source);

  /// The action that loads a failed source's symbols again.
  String get searchRetry;

  /// What a screen reader reads for a row whose market is not live.
  String get rowNotLive;

  /// A listing named with its [source] (as is) and, for perpetual futures,
  /// its translated [kind] (null for spot): alert messages and the alert
  /// list.
  String listingTitle(String symbol, String source, String? kind);

  /// [listingTitle] of the listing key [key]; the key itself when it does
  /// not parse.
  String titleOf(String key) {
    final listing = Listing.parse(key);
    if (listing == null) {
      return key;
    }
    final market = listing.market;
    return listingTitle(
      listing.symbol,
      market.source.displayName,
      market.kind == MarketKind.perpetual ? marketKind(market.kind) : null,
    );
  }

  // Indicator sheet.

  /// A pane name marked as not shown on the chart.
  String paneOff(String pane);
  String get moveUp;
  String get moveDown;
  String get apply;
  String get applyMacd;
  String get maSectionTitle;
  String get noIndicators;
  String get maPeriodLabel;
  String get addMovingAverage;
  String maPeriodError(int min, int max);
  String get maDuplicate;
  String get bollingerTitle;
  String get period;
  String get bollingerMultiplier;
  String bollingerError(
    int min,
    int max,
    String minMultiplier,
    String maxMultiplier,
  );
  String get volumeTitle;
  String get volumeMaPeriod;
  String periodRangeError(int min, int max);
  String get deltaSectionTitle;
  String get deltaHistogram;
  String get deltaHistogramHint;
  String get cvdLine;
  String get cvdLineHint;
  String get cvdResetNone;
  String get cvdResetDaily;
  String get cvdResetWeekly;
  String get rsiTitle;
  String get rsiPeriod;
  String get macdTitle;
  String get macdFast;
  String get macdSlow;
  String get macdSignal;
  String macdError(int min, int max);
  String get paneOrderTitle;
  String get paneOrderHint;
  String get resetChart;
  String resetChartMessage(String symbol);
  String get makeDefault;
  String makeDefaultMessage(String symbol);
  String get cancel;
  String get confirm;
  String get sort;
  String get sortManual;
  String get sortNameAsc;
  String get sortNameDesc;
  String get sortPriceAsc;
  String get sortPriceDesc;
  String get sortChangeAsc;
  String get sortChangeDesc;
  String get rowMenu;
  String get listAll;
  String get newGroup;
  String get renameGroup;
  String get deleteGroup;
  String deleteGroupMessage(String name);
  String get groupName;
  String get groupNameEmpty;
  String get groupNameDuplicate;
  String groupNameTooLong(int max);
  String get save;
  String get emptyGroupHint;
  String get groups;
  String get noGroupsHint;
  String symbolAlreadyInGroup(String symbol, String group);

  // Drawings (009).

  String get toolHorizontalLine;
  String get toolTrendLine;
  String get toolFibonacci;
  String get toolText;

  /// The vertical line drawing tool (026).
  String get toolVerticalLine;
  String get deleteDrawing;

  /// Title of the note dialog when placing a note.
  String get noteAddTitle;

  /// Title of the note dialog when editing, and the edit button's tooltip.
  String get noteEditTitle;

  /// Hint of the note text field.
  String get noteHint;

  // Drawing styles (013).

  /// Tooltip of the style button of a selected drawing.
  String get drawingStyleTooltip;

  /// Title of the style sheet.
  String get drawingStyleTitle;

  /// Label of the colour row.
  String get drawingColorLabel;

  /// Label of the size row for lines and Fibonacci retracements.
  String get drawingWidthLabel;

  /// Label of the size row for text notes.
  String get drawingTextSizeLabel;

  /// Semantics label of colour swatch [n] (1-based).
  String drawingColorOption(int n);

  /// Semantics label of size choice [n] (1-based, thinnest or smallest
  /// first).
  String drawingSizeOption(int n);

  // Price alerts (009).

  String get alert;
  String get alertOff;
  String get alertOnce;
  String get alertEveryTime;
  String get alerts;
  String get noAlertsHint;
  String get alertStateWaiting;
  String get alertStateTriggered;
  String get alertStateOff;
  String get horizontalLine;
  String get trendLine;
  String get openChart;
  String get deleteAlert;
  String get notificationsOff;
  String get allowNotifications;

  /// The name of the Android notification channel of alerts.
  String get alertChannelName;

  /// Title of an alert's system notification.
  String alertTitle(String symbol);

  /// Body of an alert's system notification; values formatted.
  String alertBody(String level, String price);

  /// The in-app message of a fired alert; values formatted.
  String alertFired(String symbol, String level, String price);

  // Helpers shared by all languages.

  String paneName(ChartPane pane) => switch (pane) {
        ChartPane.price => panePrice,
        ChartPane.volume => paneVolume,
        ChartPane.delta => paneDelta,
        ChartPane.rsi => paneRsi,
        ChartPane.macd => paneMacd,
        ChartPane.mvrv => paneMvrv,
        ChartPane.stablecoins => stablecoinTitle,
        ChartPane.holders => holdersTitle,
      };

  String cvdLabel(CvdReset reset) => switch (reset) {
        CvdReset.none => cvdLabelNone,
        CvdReset.daily => cvdLabelDaily,
        CvdReset.weekly => cvdLabelWeekly,
      };

  String marketKind(MarketKind kind) => switch (kind) {
        MarketKind.spot => marketKindSpot,
        MarketKind.perpetual => marketKindPerpetual,
      };

  /// The text of a caught error: the app's own wording for
  /// [MarketDataException], with the detail shown as received.
  String errorText(Object error) => switch (error) {
        MarketDataException(
          kind: MarketDataErrorKind.network,
          :final detail,
        ) =>
          networkError(detail),
        MarketDataException(
          kind: MarketDataErrorKind.status,
          :final statusCode,
          :final detail,
        ) =>
          serverError(statusCode ?? 0, detail),
        _ => error.toString(),
      };
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => AppLanguage.values.any(
      (language) => appLocale(language).languageCode == locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) {
    final language = AppLanguage.values.firstWhere(
      (language) => appLocale(language).languageCode == locale.languageCode,
      orElse: () => AppLanguage.defaultLanguage,
    );
    return SynchronousFuture<AppStrings>(AppStrings.forLanguage(language));
  }

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
