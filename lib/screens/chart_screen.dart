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
import '../models/rsi_config.dart';
import '../models/volume_config.dart';
import '../routing/app_routes.dart';
import '../state/app_state.dart';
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
  late String _interval = ChartScreen.intervals.contains(widget.initialInterval)
      ? widget.initialInterval
      : ChartRoute.defaultInterval;
  List<Candle>? _candles;

  /// The caught error, rendered in the current language at build time.
  Object? _error;
  bool _loading = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final candles =
          await widget.repository.fetchCandles(widget.symbol, _interval);
      if (!mounted || id != _requestId) {
        return;
      }
      setState(() {
        _candles = candles;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _requestId) {
        return;
      }
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _setInterval(String interval) {
    if (interval == _interval) {
      return;
    }
    _interval = interval;
    _load();
    // Keep the browser URL in step so a reload reopens this interval.
    // Replace the history entry: switching intervals is not navigation.
    SystemNavigator.routeInformationUpdated(
      uri: Uri.parse(ChartRoute(widget.symbol, interval).location),
      replace: true,
    );
  }

  void _openIndicators() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => IndicatorSheet(state: widget.state),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.symbol),
        actions: [
          IconButton(
            key: const Key('indicators-button'),
            tooltip: strings.indicators,
            icon: const Icon(Icons.show_chart),
            onPressed: _openIndicators,
          ),
          IconButton(
            tooltip: strings.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: _load,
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
                      selected: interval == _interval,
                      onSelected: (_) => _setInterval(interval),
                    ),
                  ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          Expanded(child: _buildChart()),
        ],
      ),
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
    final state = widget.state;
    switch (pane) {
      case ChartPane.price:
        return null;
      case ChartPane.volume:
        final config = state.volume;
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
        final delta = state.delta;
        final cvd = state.cvd;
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
        final config = state.rsi;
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
        final config = state.macd;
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
    final error = _error;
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
              FilledButton(onPressed: _load, child: Text(strings.retry)),
            ],
          ),
        ),
      );
    }
    final candles = _candles;
    if (candles == null) {
      return const SizedBox.shrink();
    }
    final closes = [for (final c in candles) c.close];
    final deltas = volumeDelta(
      [for (final c in candles) c.volume],
      [for (final c in candles) c.takerBuyVolume],
    );
    final withTime = _interval != '1d' && _interval != '1w';
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        // Enabled sub-panes in the user's order; the price pane goes after
        // the sub-panes listed before it.
        final subPanes = <SubPane>[];
        var pricePaneIndex = 0;
        for (final pane in widget.state.paneOrder) {
          if (pane == ChartPane.price) {
            pricePaneIndex = subPanes.length;
          } else if (_subPane(pane, candles, closes, deltas)
              case final subPane?) {
            subPanes.add(subPane);
          }
        }
        final bbConfig = widget.state.bollinger;
        final bb = bbConfig.enabled
            ? bollinger(
                closes,
                period: bbConfig.period,
                multiplier: bbConfig.multiplier,
              )
            : null;
        return CandleChart(
          candles: candles,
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
            for (final indicator in widget.state.indicators)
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
