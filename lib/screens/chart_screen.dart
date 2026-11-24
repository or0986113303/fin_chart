import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/market_repository.dart';
import '../indicators/bollinger.dart';
import '../indicators/macd.dart';
import '../indicators/moving_average.dart';
import '../indicators/rsi.dart';
import '../indicators/volume_delta.dart';
import '../l10n/app_strings.dart';
import '../models/bollinger_config.dart';
import '../models/candle.dart';
import '../models/cvd_config.dart';
import '../models/macd_config.dart';
import '../models/pane_order.dart';
import '../models/remembered_view.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';
import '../routing/app_routes.dart';
import '../state/app_state.dart';
import '../state/candle_feed.dart';
import '../widgets/candle_chart.dart';
import '../widgets/indicator_sheet.dart';

/// Candlestick chart screen of one symbol.
class ChartScreen extends StatefulWidget {
  const ChartScreen({
    super.key,
    required this.symbol,
    this.initialInterval = ChartRoute.defaultInterval,
    required this.state,
    required this.repository,
  });

  static const List<String> intervals = ChartRoute.intervals;

  final String symbol;

  /// Interval shown first, e.g. restored from the URL after a page reload.
  final String initialInterval;
  final AppState state;
  final MarketRepository repository;

  @override
  State<ChartScreen> createState() => _ChartScreenState();
}

class _ChartScreenState extends State<ChartScreen> {
  /// Loading, live updates and catching up of the shown candles.
  late final CandleFeed _feed = CandleFeed(
    repository: widget.repository,
    symbol: widget.symbol,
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
      onShow: _feed.resume,
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _feed.dispose();
    super.dispose();
  }

  void _setInterval(String interval) {
    if (interval == _feed.interval) {
      return;
    }
    _feed.select(interval);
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

  void _openIndicators() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => IndicatorSheet(
        state: widget.state,
        symbol: widget.symbol,
        onReset: () => setState(() => _manualResets++),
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
            title: Text(widget.symbol),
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
      listenable: widget.state,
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
