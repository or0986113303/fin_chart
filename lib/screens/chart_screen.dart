import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../models/listing.dart';

import '../data/market_hub.dart';
import '../data/market_repository.dart';
import '../indicators/bollinger.dart';
import '../indicators/holder_supply.dart';
import '../indicators/macd.dart';
import '../models/holder_supply.dart';
import '../state/holders_feed.dart';
import '../indicators/moving_average.dart';
import '../indicators/mvrv.dart';
import '../indicators/stablecoin_flows.dart';
import '../indicators/rsi.dart';
import '../models/mvrv_day.dart';
import '../state/mvrv_feed.dart';
import '../state/stablecoin_feed.dart';
import '../indicators/volume_delta.dart';
import '../l10n/app_strings.dart';
import '../models/bollinger_config.dart';
import '../models/candle.dart';
import '../models/cvd_config.dart';
import '../models/drawing.dart';
import '../models/macd_config.dart';
import '../models/pane_order.dart';
import '../models/remembered_view.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';
import '../routing/app_routes.dart';
import '../models/alert.dart';
import '../state/alert_monitor.dart';
import '../state/app_state.dart';
import '../state/candle_feed.dart';
import '../state/coin_icon_feed.dart';
import '../widgets/candle_chart.dart';
import '../widgets/coin_avatar.dart';
import '../widgets/indicator_sheet.dart';

/// Candlestick chart screen of one symbol.
class ChartScreen extends StatefulWidget {
  const ChartScreen({
    super.key,
    required this.symbol,
    this.initialInterval = ChartRoute.defaultInterval,
    required this.state,
    required this.hub,
    this.monitor,
    this.mvrv,
    this.stablecoins,
    this.holders,
    this.icons,
  });

  static const List<String> intervals = ChartRoute.intervals;

  /// The coin avatar size of the page title (017 research D9).
  static const double avatarSize = 28;

  /// MVRV Z-Scores shared by the whole app; none in tests that build the
  /// screen alone (the sub-pane then says the asset is unsupported).
  final MvrvFeed? mvrv;

  /// Stablecoin issuance and redemption shared by the whole app (024); none
  /// in tests that build the screen alone (the sub-pane then stays loading).
  final StablecoinFeed? stablecoins;

  /// Coins held per holder group shared by the whole app (029); none in
  /// tests that build the screen alone (the sub-pane then says the values
  /// are unavailable).
  final HoldersFeed? holders;

  /// Coin icons shared by the whole app (017); the title shows the badge
  /// without one.
  final CoinIconFeed? icons;

  /// Asks for notification permission when an alert is turned on; none in
  /// tests that build the screen alone.
  final AlertMonitor? monitor;

  final String symbol;

  /// Interval shown first, e.g. restored from the URL after a page reload.
  final String initialInterval;
  final AppState state;

  /// The repositories of the offered markets (018).
  final MarketHub hub;

  /// The listing of [symbol] (a listing key), or null for a key that does not
  /// parse (an unusual entry stored by an earlier version).
  Listing? get listing => Listing.parse(symbol);

  @override
  State<ChartScreen> createState() => _ChartScreenState();
}

class _ChartScreenState extends State<ChartScreen> {
  /// Loading, live updates and catching up of the shown candles: the
  /// listing's market and the symbol as its source names it; a key that does
  /// not parse loads nothing and shows the load error.
  late final CandleFeed _feed = CandleFeed(
    repository: switch (widget.listing) {
      final listing? => widget.hub.repositoryOf(listing.market),
      null => const UnavailableMarketRepository(),
    },
    symbol: widget.listing?.symbol ?? widget.symbol,
    interval: ChartScreen.intervals.contains(widget.initialInterval)
        ? widget.initialInterval
        : ChartRoute.defaultInterval,
  );

  /// Pauses the feed while the app is hidden (background, hidden browser
  /// tab) and catches up when it is shown again. The chart stays live while
  /// the indicator sheet is open.
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // A symbol opened for the first time keeps a copy of the default setup,
    // so a later "make default" does not change it.
    widget.state.openSymbol(widget.symbol).ignore();
    _feed.start();
    _lifecycle = AppLifecycleListener(
      onHide: _feed.pause,
      onShow: () {
        _feed.resume();
        _ensureMvrv();
        _ensureStablecoins();
        _ensureHolders();
      },
    );
    _mvrvOn = widget.state.setupFor(widget.symbol).mvrv.enabled;
    _stablecoinsOn = widget.state.setupFor(widget.symbol).stablecoins.enabled;
    _holdersShown = _holderForm();
    widget.state.addListener(_onStateChanged);
    // After this build: the feeds notify as soon as a load starts.
    Future.microtask(_ensureMvrv).ignore();
    Future.microtask(_ensureStablecoins).ignore();
    Future.microtask(_ensureHolders).ignore();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _lifecycle?.dispose();
    _feed.dispose();
    super.dispose();
  }

  /// Whether the MVRV sub-pane of this symbol was on at the last state
  /// change, so turning it on loads its values once.
  bool _mvrvOn = false;

  void _onStateChanged() {
    final setup = widget.state.setupFor(widget.symbol);
    final on = setup.mvrv.enabled;
    if (on && !_mvrvOn) {
      _ensureMvrv();
    }
    _mvrvOn = on;
    final stablecoinsOn = setup.stablecoins.enabled;
    if (stablecoinsOn && !_stablecoinsOn) {
      _ensureStablecoins();
    }
    _stablecoinsOn = stablecoinsOn;
    final holdersForm = _holderForm();
    if (holdersForm != null && holdersForm != _holdersShown) {
      _ensureHolders();
    }
    _holdersShown = holdersForm;
  }

  /// Asks the feed for this symbol's MVRV values when the sub-pane is on;
  /// the feed decides whether a request is due. Never awaited: the candles
  /// do not wait for on-chain values (SC-003).
  void _ensureMvrv() {
    final feed = widget.mvrv;
    final asset = mvrvAssetOf(widget.symbol);
    bool skip() =>
        !mounted ||
        feed == null ||
        asset == null ||
        !widget.state.setupFor(widget.symbol).mvrv.enabled ||
        feed.support(widget.symbol) == MvrvSupport.unsupported;
    if (skip()) {
      return;
    }
    // The catalog first, so an unsupported asset is never requested; while
    // it is unknown (loading failed) the values are asked for (research D3).
    () async {
      await feed!.ensureCatalog();
      if (!skip()) {
        await feed.ensure(asset!);
      }
    }()
        .ignore();
  }

  /// Whether the stablecoin sub-pane of this symbol was on at the last state
  /// change, so turning it on loads the values once.
  bool _stablecoinsOn = false;

  /// Asks the app-wide feed for the stablecoin flows when the sub-pane is
  /// on; the feed decides whether a request is due. Never awaited: the
  /// candles do not wait for on-chain values (024 SC-004).
  void _ensureStablecoins() {
    final feed = widget.stablecoins;
    if (!mounted ||
        feed == null ||
        !widget.state.setupFor(widget.symbol).stablecoins.enabled) {
      return;
    }
    feed.ensure().ignore();
  }

  /// The form of the holder sub-pane of this symbol at the last state
  /// change, null while it is off, so turning it on or switching the form
  /// loads the values once.
  HolderForm? _holdersShown;

  /// The holder form this symbol shows, or null when the sub-pane is off.
  HolderForm? _holderForm() {
    final config = widget.state.setupFor(widget.symbol).holders;
    return config.enabled ? config.form : null;
  }

  /// Asks the app-wide feed for this symbol's holder series when the
  /// sub-pane is on for BTC or ETH; the feed decides whether a request is
  /// due. Never awaited: the candles do not wait for it (029 L1).
  void _ensureHolders() {
    final feed = widget.holders;
    final coin = HolderCoin.fromAsset(mvrvAssetOf(widget.symbol));
    final form = _holderForm();
    if (!mounted || feed == null || coin == null || form == null) {
      return;
    }
    feed.ensure(coin, _shownHolderForm(coin, form)).ignore();
  }

  /// The form shown for [coin]: [form], or the holding time when the coin
  /// has no series of [form] (ETH by balance, 029 research D4), as a setup
  /// copied from a BTC chart by "make default" can hold.
  static HolderForm _shownHolderForm(HolderCoin coin, HolderForm form) =>
      coin.supports(form) ? form : HolderForm.holdingTime;

  void _setInterval(String interval) {
    if (interval == _feed.interval) {
      return;
    }
    // The tool, an unfinished trend line and the selection do not carry
    // over to another interval (research.md D5).
    setState(() {
      _tool = null;
      _selectedDrawingId = null;
    });
    _feed.select(interval);
    // The feed decides whether a request is due (hourly while yesterday is
    // missing, or after a failure).
    _ensureMvrv();
    _ensureStablecoins();
    _ensureHolders();
    // Keep the browser URL in step so a reload reopens this interval.
    // Replace the history entry: switching intervals is not navigation.
    SystemNavigator.routeInformationUpdated(
      uri: Uri.parse(ChartRoute(widget.symbol, interval).location),
      replace: true,
    );
  }

  /// Remembers the view the user left the chart in. Ignored while a load
  /// runs: after an interval switch the previous interval's candles are
  /// still shown, while [CandleFeed.interval] already names the new one.
  void _saveView(RememberedView view) {
    if (_feed.loading) {
      return;
    }
    widget.state.saveView(widget.symbol, _feed.interval, view);
  }

  /// Confirmed resets of this symbol; added to the feed's count so the chart
  /// returns to the default view.
  int _manualResets = 0;

  /// The chosen drawing tool; null is none.
  DrawingTool? _tool;

  /// The selected drawing of this symbol.
  String? _selectedDrawingId;

  /// Chooses [tool], or puts it away when it is the chosen one; choosing a
  /// tool clears the selection, so the actions of a selected drawing never
  /// show with an active tool (013 research D7).
  void _toggleTool(DrawingTool tool) => setState(() {
        _tool = _tool == tool ? null : tool;
        if (_tool != null) {
          _selectedDrawingId = null;
        }
      });

  /// Opens the style sheet of the selected drawing (013 research D7).
  void _openStyleSheet() {
    final id = _selectedDrawingId;
    if (id == null) {
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) =>
          _StyleSheet(state: widget.state, symbol: widget.symbol, id: id),
    );
  }

  /// Deletes the selected drawing.
  void _deleteSelected() {
    final id = _selectedDrawingId;
    if (id == null) {
      return;
    }
    setState(() => _selectedDrawingId = null);
    widget.state.removeDrawing(widget.symbol, id).ignore();
  }

  /// Stores a drawing placed with the tool and puts the tool away.
  void _place(Drawing drawing) {
    setState(() => _tool = null);
    widget.state.addDrawing(widget.symbol, drawing).ignore();
  }

  /// Asks for the text of a note at [at] and stores it; the tool is put
  /// away after save or cancel (011 research D6).
  Future<void> _placeNote(ChartPoint at) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _NoteDialog(),
    );
    if (!mounted) {
      return;
    }
    setState(() => _tool = null);
    if (text != null) {
      await widget.state
          .addDrawing(widget.symbol, TextNote(at: at, text: text));
    }
  }

  /// Opens the note dialog with the selected note's text and stores the new
  /// text on save.
  Future<void> _editSelectedNote() async {
    final id = _selectedDrawingId;
    final note = widget.state
        .drawingsFor(widget.symbol)
        .whereType<TextNote>()
        .where((d) => d.id == id)
        .firstOrNull;
    if (note == null) {
      return;
    }
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(initial: note.text),
    );
    if (!mounted || text == null) {
      return;
    }
    await widget.state.updateDrawing(widget.symbol, note.withText(text));
  }

  /// The length of one candle of [interval].
  static Duration _intervalLength(String interval) => switch (interval) {
        '15m' => const Duration(minutes: 15),
        '1h' => const Duration(hours: 1),
        '4h' => const Duration(hours: 4),
        '1w' => const Duration(days: 7),
        _ => const Duration(days: 1),
      };

  /// Off / once / every time for the selected line's alert; turning it on
  /// asks for notification permission the first time.
  void _openAlertSheet() {
    final id = _selectedDrawingId;
    if (id == null) {
      return;
    }
    // Only lines carry alerts (011 research D1).
    final drawing = widget.state
        .drawingsFor(widget.symbol)
        .whereType<LineDrawing>()
        .where((d) => d.id == id)
        .firstOrNull;
    if (drawing == null) {
      return;
    }
    final alert = drawing.alert;
    final current =
        alert == null || alert.state == AlertState.off ? null : alert.repeat;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final strings = AppStrings.of(sheetContext);
        Widget option(String key, String label, AlertRepeat? repeat) =>
            ListTile(
              key: Key(key),
              title: Text(label),
              trailing: current == repeat ? const Icon(Icons.check) : null,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _setAlert(id, repeat);
              },
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option('alert-off', strings.alertOff, null),
              option('alert-once', strings.alertOnce, AlertRepeat.once),
              option(
                'alert-every',
                strings.alertEveryTime,
                AlertRepeat.everyTime,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _setAlert(String id, AlertRepeat? repeat) async {
    await widget.state.setAlert(widget.symbol, id, repeat);
    if (repeat != null) {
      await widget.monitor?.ensurePermission();
    }
  }

  /// The drawing tools, and the actions on the selected drawing.
  Widget _buildToolRow(AppStrings strings) {
    final selectedId = _selectedDrawingId;
    final selected = selectedId == null
        ? null
        : widget.state
            .drawingsFor(widget.symbol)
            .where((d) => d.id == selectedId)
            .firstOrNull;
    // Compact buttons: five tools and up to three actions fit a 360 px phone
    // (026 research D7).
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(visualDensity: VisualDensity.compact),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            IconButton(
              key: const Key('tool-hline'),
              tooltip: strings.toolHorizontalLine,
              isSelected: _tool == DrawingTool.hline,
              icon: const Icon(Icons.horizontal_rule),
              onPressed: () => _toggleTool(DrawingTool.hline),
            ),
            IconButton(
              key: const Key('tool-trend'),
              tooltip: strings.toolTrendLine,
              isSelected: _tool == DrawingTool.trend,
              icon: const Icon(Icons.trending_up),
              onPressed: () => _toggleTool(DrawingTool.trend),
            ),
            IconButton(
              key: const Key('tool-fib'),
              tooltip: strings.toolFibonacci,
              isSelected: _tool == DrawingTool.fib,
              icon: const Icon(Icons.format_line_spacing),
              onPressed: () => _toggleTool(DrawingTool.fib),
            ),
            IconButton(
              key: const Key('tool-text'),
              tooltip: strings.toolText,
              isSelected: _tool == DrawingTool.text,
              icon: const Icon(Icons.text_fields),
              onPressed: () => _toggleTool(DrawingTool.text),
            ),
            // The horizontal line's glyph turned upright (026 research D6).
            IconButton(
              key: const Key('tool-vline'),
              tooltip: strings.toolVerticalLine,
              isSelected: _tool == DrawingTool.vline,
              icon: const RotatedBox(
                quarterTurns: 1,
                child: Icon(Icons.horizontal_rule),
              ),
              onPressed: () => _toggleTool(DrawingTool.vline),
            ),
            const Spacer(),
            if (selected is TextNote)
              IconButton(
                key: const Key('drawing-edit'),
                tooltip: strings.noteEditTitle,
                icon: const Icon(Icons.edit_outlined),
                onPressed: _editSelectedNote,
              ),
            // Only lines carry alerts (011 research D1).
            if (selected is LineDrawing)
              IconButton(
                key: const Key('drawing-alert'),
                tooltip: strings.alert,
                icon: const Icon(Icons.notifications_outlined),
                onPressed: _openAlertSheet,
              ),
            if (selected != null)
              IconButton(
                key: const Key('drawing-style'),
                tooltip: strings.drawingStyleTooltip,
                icon: const Icon(Icons.palette_outlined),
                onPressed: _openStyleSheet,
              ),
            if (_selectedDrawingId != null)
              IconButton(
                key: const Key('drawing-delete'),
                tooltip: strings.deleteDrawing,
                icon: const Icon(Icons.delete_outline),
                onPressed: _deleteSelected,
              ),
          ],
        ),
      ),
    );
  }

  void _openIndicators() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => IndicatorSheet(
        state: widget.state,
        symbol: widget.symbol,
        onReset: () => setState(() => _manualResets++),
        mvrv: widget.mvrv,
      ),
    );
  }

  /// The size of the source icon on the title's source line.
  static const double _sourceIconSize = 14;

  /// The page title (017 research D9, D13): the coin avatar, the symbol and
  /// the source line (`chart-source`: the source's icon, its name as is and
  /// the translated market kind), read by a screen reader as one label.
  Widget _title(BuildContext context, AppStrings strings) {
    final listing = widget.listing;
    final market = listing?.market ?? Market.binanceSpot;
    // The symbol as its source names it; the source line names the source.
    final symbol = listing?.symbol ?? widget.symbol;
    final source = market.source.displayName;
    final kind = strings.marketKind(market.kind);
    final small = Theme.of(context).textTheme.labelSmall;
    return Semantics(
      key: const Key('chart-title'),
      container: true,
      label: strings.chartTitleSemantics(symbol, source, kind),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CoinAvatar(
              key: const Key('chart-avatar'),
              symbol: widget.symbol,
              size: ChartScreen.avatarSize,
              feed: widget.icons,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol, overflow: TextOverflow.ellipsis),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipOval(
                        child: SvgPicture.asset(
                          market.source.iconAsset,
                          key: const Key('chart-source-icon'),
                          width: _sourceIconSize,
                          height: _sourceIconSize,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          strings.sourceAndKind(source, kind),
                          key: const Key('chart-source'),
                          style: small,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _feed,
      builder: (context, _) {
        final strings = AppStrings.of(context);
        return Scaffold(
          appBar: AppBar(
            title: _title(context, strings),
            actions: [
              if (_feed.status == LiveStatus.reconnecting)
                Tooltip(
                  key: const Key('live-offline'),
                  message: strings.liveReconnecting,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.cloud_off),
                  ),
                ),
              IconButton(
                key: const Key('alerts-button'),
                tooltip: strings.alerts,
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () => Navigator.of(context)
                    .pushNamed(const AlertsRoute().location),
              ),
              IconButton(
                key: const Key('indicators-button'),
                tooltip: strings.indicators,
                icon: const Icon(Icons.show_chart),
                onPressed: _openIndicators,
              ),
              IconButton(
                tooltip: strings.refresh,
                icon: const Icon(Icons.refresh),
                onPressed: _feed.reload,
              ),
            ],
          ),
          body: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    for (final interval in ChartScreen.intervals)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(interval),
                          selected: interval == _feed.interval,
                          onSelected: (_) => _setInterval(interval),
                        ),
                      ),
                  ],
                ),
              ),
              _buildToolRow(strings),
              if (_feed.loading) const LinearProgressIndicator(),
              Expanded(child: _buildChart()),
            ],
          ),
        );
      },
    );
  }

  /// The sub-pane for [pane] with its indicators computed, or null when it
  /// is turned off.
  SubPane? _subPane(
    ChartPane pane,
    List<Candle> candles,
    List<double> closes,
    List<double?> deltas,
  ) {
    final setup = widget.state.setupFor(widget.symbol);
    switch (pane) {
      case ChartPane.price:
        return null;
      case ChartPane.holders:
        final config = setup.holders;
        if (!config.enabled) {
          return null;
        }
        final label = AppStrings.of(context).holdersTitle;
        final coin = HolderCoin.fromAsset(mvrvAssetOf(widget.symbol));
        if (coin == null) {
          return HoldersPane(
            label: label,
            form: config.form,
            status: HoldersPaneStatus.unsupported,
          );
        }
        final form = _shownHolderForm(coin, config.form);
        final intraday = _feed.interval != '1d' && _feed.interval != '1w';
        final feed = widget.holders;
        return switch (feed?.stateOf(coin, form)) {
          HoldersReady(:final series) => HoldersPane(
              label: label,
              form: form,
              values: holderSupplyForCandles(
                candles,
                _intervalLength(_feed.interval),
                series,
              ),
              latest: series.latest,
              intraday: intraday,
            ),
          HoldersFailed() || null => HoldersPane(
              label: label,
              form: form,
              status: HoldersPaneStatus.unavailable,
              intraday: intraday,
              onRetry:
                  feed == null ? null : () => feed.retry(coin, form).ignore(),
            ),
          HoldersLoading() => HoldersPane(
              label: label,
              form: form,
              status: HoldersPaneStatus.loading,
              intraday: intraday,
            ),
        };
      case ChartPane.stablecoins:
        final config = setup.stablecoins;
        if (!config.enabled) {
          return null;
        }
        final label = AppStrings.of(context).stablecoinTitle;
        final dayNote = switch (_feed.interval) {
          '1w' => StablecoinDayNote.weekly,
          '1d' => StablecoinDayNote.daily,
          _ => StablecoinDayNote.intraday,
        };
        final feed = widget.stablecoins;
        return switch (feed?.state) {
          StablecoinReady(:final series) => StablecoinPane(
              label: label,
              values: stablecoinForCandles(
                candles,
                _intervalLength(_feed.interval),
                series,
              ),
              form: config.form,
              latest: stablecoinLatest(series),
              dayNote: dayNote,
            ),
          StablecoinFailed() => StablecoinPane(
              label: label,
              form: config.form,
              status: StablecoinPaneStatus.unavailable,
              dayNote: dayNote,
              onRetry: () => feed?.retry().ignore(),
            ),
          StablecoinLoading() || null => StablecoinPane(
              label: label,
              form: config.form,
              status: StablecoinPaneStatus.loading,
              dayNote: dayNote,
            ),
        };
      case ChartPane.mvrv:
        if (!setup.mvrv.enabled) {
          return null;
        }
        final feed = widget.mvrv;
        final asset = mvrvAssetOf(widget.symbol);
        if (feed == null ||
            asset == null ||
            feed.support(widget.symbol) == MvrvSupport.unsupported) {
          return const MvrvPane(
            values: [],
            upperZone: false,
            status: MvrvPaneStatus.unsupported,
          );
        }
        final upperZone = asset == mvrvUpperZoneAsset;
        return switch (feed.stateOf(asset)) {
          MvrvReady(:final z) => MvrvPane(
              values:
                  mvrvForCandles(candles, _intervalLength(_feed.interval), z),
              upperZone: upperZone,
              latest: mvrvLatest(z),
            ),
          MvrvLoading() => MvrvPane(
              values: const [],
              upperZone: upperZone,
              status: MvrvPaneStatus.loading,
            ),
          MvrvFailed() => MvrvPane(
              values: const [],
              upperZone: upperZone,
              status: MvrvPaneStatus.unavailable,
              onRetry: () => feed.retry(asset).ignore(),
            ),
        };
      case ChartPane.volume:
        final config = setup.volume;
        if (!config.enabled) {
          return null;
        }
        return VolumePane(
          maLabel: config.maLabel,
          ma: sma([for (final c in candles) c.volume], config.maPeriod),
          maColor: const Color(VolumeConfig.maColor),
        );
      case ChartPane.delta:
        // Delta histogram and CVD line share one sub-pane.
        final delta = setup.delta;
        final cvd = setup.cvd;
        if (!delta.enabled && !cvd.enabled) {
          return null;
        }
        return DeltaPane(
          deltaLabel: delta.label,
          deltas: delta.enabled ? deltas : null,
          cvdLabel: AppStrings.of(context).cvdLabel(cvd.reset),
          cvd: cvd.enabled
              ? cumulativeDelta(
                  deltas,
                  times: [for (final c in candles) c.time],
                  reset: cvd.reset,
                )
              : null,
          cvdColor: const Color(CvdConfig.lineColor),
        );
      case ChartPane.rsi:
        final config = setup.rsi;
        if (!config.enabled) {
          return null;
        }
        return RsiPane(
          label: config.label,
          values: rsi(closes, period: config.period),
          color: const Color(RsiConfig.lineColor),
          overbought: RsiConfig.overbought,
          oversold: RsiConfig.oversold,
        );
      case ChartPane.macd:
        final config = setup.macd;
        if (!config.enabled) {
          return null;
        }
        return MacdPane(
          label: config.label,
          result: macd(
            closes,
            fast: config.fast,
            slow: config.slow,
            signal: config.signal,
          ),
          macdColor: const Color(MacdConfig.macdColor),
          signalColor: const Color(MacdConfig.signalColor),
        );
    }
  }

  Widget _buildChart() {
    final error = _feed.error;
    if (error != null) {
      final strings = AppStrings.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(strings.errorText(error), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _feed.reload,
                child: Text(strings.retry),
              ),
            ],
          ),
        ),
      );
    }
    final candles = _feed.candles;
    if (candles == null) {
      return const SizedBox.shrink();
    }
    final closes = [for (final c in candles) c.close];
    final deltas = volumeDelta(
      [for (final c in candles) c.volume],
      [for (final c in candles) c.takerBuyVolume],
    );
    final interval = _feed.interval;
    final withTime = interval != '1d' && interval != '1w';
    final viewResetCount = _feed.viewResetCount + _manualResets;
    return ListenableBuilder(
      listenable: Listenable.merge(
        [widget.state, widget.mvrv, widget.stablecoins, widget.holders],
      ),
      builder: (context, _) {
        // Enabled sub-panes in the user's order; the price pane goes after
        // the sub-panes listed before it.
        final setup = widget.state.setupFor(widget.symbol);
        final subPanes = <SubPane>[];
        var pricePaneIndex = 0;
        for (final pane in setup.paneOrder) {
          if (pane == ChartPane.price) {
            pricePaneIndex = subPanes.length;
          } else if (_subPane(pane, candles, closes, deltas)
              case final subPane?) {
            subPanes.add(subPane);
          }
        }
        final bbConfig = setup.bollinger;
        final bb = bbConfig.enabled
            ? bollinger(
                closes,
                period: bbConfig.period,
                multiplier: bbConfig.multiplier,
              )
            : null;
        return CandleChart(
          candles: candles,
          drawings: widget.state.drawingsFor(widget.symbol),
          tool: _tool,
          newDrawingStyle: switch (_tool) {
            final tool? => widget.state.drawingStyleFor(tool.kind),
            null => null,
          },
          selectedDrawingId: _selectedDrawingId,
          interval: _intervalLength(interval),
          moonPhases: widget.state.moonPhases,
          showDateLines: widget.state.dateLines,
          paneHeights: widget.state.paneHeights,
          onPaneHeightsChanged: (heights) =>
              widget.state.setPaneHeights(heights).ignore(),
          onPlace: _place,
          onPlaceNote: (at) => _placeNote(at).ignore(),
          onSelect: (id) => setState(() => _selectedDrawingId = id),
          onMove: (drawing) =>
              widget.state.updateDrawing(widget.symbol, drawing).ignore(),
          viewResetCount: viewResetCount,
          initialView: widget.state.viewFor(widget.symbol, interval),
          onViewChanged: _saveView,
          showTime: withTime,
          bands: [
            if (bb != null)
              ChartBand(
                label: bbConfig.label,
                color: const Color(BollingerConfig.color),
                upper: bb.upper,
                middle: bb.middle,
                lower: bb.lower,
              ),
          ],
          subPanes: subPanes,
          pricePaneIndex: pricePaneIndex,
          overlays: [
            for (final indicator in setup.indicators)
              ChartOverlay(
                label: indicator.label,
                color: Color(indicator.colorValue),
                values: movingAverage(closes, indicator),
              ),
          ],
        );
      },
    );
  }
}

/// Asks for the text of a note (011 research D7); pops the trimmed text, or
/// null when cancelled. Owns its controller, so closing never disposes it
/// during the closing animation.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({this.initial});

  /// The text of the note being edited; null when placing a new one.
  final String? initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AlertDialog(
      key: const Key('note-dialog'),
      title: Text(
        widget.initial == null ? strings.noteAddTitle : strings.noteEditTitle,
      ),
      content: TextField(
        key: const Key('note-field'),
        controller: _controller,
        autofocus: true,
        maxLength: TextNote.maxLength,
        minLines: 1,
        maxLines: 4,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(hintText: strings.noteHint),
      ),
      actions: [
        TextButton(
          key: const Key('note-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final text = _controller.text.trim();
            return TextButton(
              key: const Key('note-save'),
              onPressed:
                  text.isEmpty ? null : () => Navigator.of(context).pop(text),
              child: Text(strings.save),
            );
          },
        ),
      ],
    );
  }
}

/// The colours and sizes of drawing [id] of [symbol] (013 research D7,
/// contracts/drawing-style.md "UI"): each tap restyles it at once and the
/// sheet stays open, following the drawing's current style.
class _StyleSheet extends StatelessWidget {
  const _StyleSheet({
    required this.state,
    required this.symbol,
    required this.id,
  });

  final AppState state;
  final String symbol;
  final String id;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final drawing =
            state.drawingsFor(symbol).where((d) => d.id == id).firstOrNull;
        if (drawing == null) {
          return const SizedBox.shrink();
        }
        final style = drawing.style;
        final isNote = drawing is TextNote;
        void restyle(DrawingStyle next) =>
            state.setDrawingStyle(symbol, id, next).ignore();
        Widget choice({
          required Key key,
          required String label,
          required bool selected,
          required VoidCallback onTap,
          required Widget child,
        }) =>
            Semantics(
              label: label,
              selected: selected,
              button: true,
              child: InkWell(
                key: key,
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? scheme.onSurface : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: child,
                ),
              ),
            );
        return SafeArea(
          child: Padding(
            key: const Key('style-sheet'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.drawingStyleTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Text(strings.drawingColorLabel),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < drawingColors.length; i++)
                      choice(
                        key: Key('style-color-$i'),
                        label: strings.drawingColorOption(i + 1),
                        selected: style.color == drawingColors[i],
                        onTap: () =>
                            restyle(style.copyWith(color: drawingColors[i])),
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: Color(drawingColors[i]),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  isNote
                      ? strings.drawingTextSizeLabel
                      : strings.drawingWidthLabel,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  children: [
                    for (var i = 0; i < lineWidths.length; i++)
                      choice(
                        key: Key('style-size-$i'),
                        label: strings.drawingSizeOption(i + 1),
                        selected: style.size == i,
                        onTap: () => restyle(style.copyWith(size: i)),
                        child: isNote
                            ? Icon(
                                Icons.text_fields,
                                size: noteFontSizes[i] * 1.4,
                                color: Color(style.color),
                              )
                            : Container(
                                width: 24,
                                height: lineWidths[i],
                                color: Color(style.color),
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
