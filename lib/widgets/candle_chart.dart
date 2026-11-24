import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../indicators/macd.dart';
import '../l10n/app_strings.dart';
import '../models/candle.dart';
import '../models/remembered_view.dart';
import '../util/format.dart';
import 'chart_viewport.dart';

/// Called with the view after the user moved or zoomed the chart.
typedef ChartViewChanged = ValueChanged<RememberedView>;

/// A line drawn over the price pane (e.g. a moving average).
class ChartOverlay {
  const ChartOverlay({
    required this.label,
    required this.color,
    required this.values,
  });

  final String label;
  final Color color;

  /// As long as the candles; null where there is no value.
  final List<double?> values;
}

/// A price-chart band (e.g. Bollinger Bands): upper and lower lines with a
/// translucent fill between them, plus a middle line.
class ChartBand {
  const ChartBand({
    required this.label,
    required this.color,
    required this.upper,
    required this.middle,
    required this.lower,
  });

  final String label;
  final Color color;

  /// Each list has the same length as the candles; gaps are null.
  final List<double?> upper;
  final List<double?> middle;
  final List<double?> lower;
}

/// A sub-pane stacked below the price chart. Every sub-pane shares the
/// price chart's horizontal scroll, zoom and crosshair.
sealed class SubPane {
  const SubPane();
}

/// Volume bars coloured by candle direction, plus a moving average line.
class VolumePane extends SubPane {
  const VolumePane({
    required this.maLabel,
    required this.ma,
    required this.maColor,
  });

  final String maLabel;

  /// Same length as the candles.
  final List<double?> ma;
  final Color maColor;
}

/// Order-flow sub-pane: a volume delta histogram around zero (green when
/// takers bought more, red when they sold more) and/or a cumulative volume
/// delta line. Each series has its own vertical scale; the right axis labels
/// the CVD line when it is shown.
class DeltaPane extends SubPane {
  const DeltaPane({
    this.deltaLabel = 'Delta',
    this.deltas,
    this.cvdLabel = 'CVD',
    this.cvd,
    required this.cvdColor,
  }) : assert(deltas != null || cvd != null);

  final String deltaLabel;

  /// Same length as the candles; null when the histogram is hidden.
  final List<double?>? deltas;

  final String cvdLabel;

  /// Same length as the candles; null when the line is hidden.
  final List<double?>? cvd;
  final Color cvdColor;
}

/// RSI line on a fixed 0–100 scale with overbought / oversold levels.
class RsiPane extends SubPane {
  const RsiPane({
    required this.label,
    required this.values,
    required this.color,
    required this.overbought,
    required this.oversold,
  });

  final String label;

  /// Same length as the candles.
  final List<double?> values;
  final Color color;
  final double overbought;
  final double oversold;
}

/// MACD histogram, MACD line and signal line.
class MacdPane extends SubPane {
  const MacdPane({
    required this.label,
    required this.result,
    required this.macdColor,
    required this.signalColor,
  });

  final String label;

  /// Same length as the candles.
  final MacdResult result;
  final Color macdColor;
  final Color signalColor;
}

/// Candlestick chart that can be dragged and zoomed.
///
/// - One-finger drag: scroll left and right
/// - Pinch or mouse wheel: change the number of visible candles
/// - Long press: show the crosshair and the values of that candle
///
/// The view (zoom, scroll, crosshair) is reset only when [viewResetCount]
/// changes (a load); any other change of [candles] (live updates, catching
/// up) keeps it with [ChartViewport.follow].
class CandleChart extends StatefulWidget {
  const CandleChart({
    super.key,
    required this.candles,
    this.overlays = const [],
    this.bands = const [],
    this.subPanes = const [],
    this.pricePaneIndex = 0,
    this.showTime = true,
    this.viewResetCount = 0,
    this.initialView,
    this.onViewChanged,
  });

  /// Changes when the view must be reset (a load of new candles).
  final int viewResetCount;

  /// The view applied on every reset ([viewResetCount] change) and when the
  /// chart is created; null gives the default view.
  final RememberedView? initialView;

  /// Called after a drag or pinch ends and after each wheel zoom step.
  final ChartViewChanged? onViewChanged;

  final List<Candle> candles;
  final List<ChartOverlay> overlays;

  /// Bands drawn on the price chart behind the candles.
  final List<ChartBand> bands;

  /// Sub-panes drawn top to bottom.
  final List<SubPane> subPanes;

  /// How many of [subPanes] sit above the price chart (0 = price on top).
  final int pricePaneIndex;

  /// Whether the time axis shows hours and minutes (daily and longer intervals
  /// show only the date).
  final bool showTime;

  @override
  State<CandleChart> createState() => _CandleChartState();
}

class _CandleChartState extends State<CandleChart> {
  /// Set from [CandleChart.initialView] in [initState] and on every reset.
  late ChartViewport _view;
  double _startVisible = 120;
  int? _selected;
  Size _size = Size.zero;

  int get _count => widget.candles.length;

  double get _chartWidth =>
      math.max(1.0, _size.width - CandleChartPainter.priceAxisWidth);

  @override
  void initState() {
    super.initState();
    _view = ChartViewport.restore(widget.initialView, widget.candles);
  }

  @override
  void didUpdateWidget(CandleChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewResetCount != widget.viewResetCount) {
      _view = ChartViewport.restore(widget.initialView, widget.candles);
      _selected = null;
    } else if (!identical(oldWidget.candles, widget.candles)) {
      final followed =
          _view.follow(oldWidget.candles, widget.candles, _selected);
      _view = followed.view;
      _selected = followed.selected;
    }
  }

  int? _indexAt(double dx) => _view.indexAt(dx, _chartWidth, _count);

  void _onScaleStart(ScaleStartDetails details) {
    _startVisible = _view.visible;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      if (details.pointerCount > 1) {
        _view = _view.zoom(_startVisible / details.scale, _count);
      }
      final candleWidth = _chartWidth / _view.visible;
      _view = _view.pan(details.focalPointDelta.dx / candleWidth, _count);
    });
  }

  /// Reports the current view to [CandleChart.onViewChanged].
  void _reportView() =>
      widget.onViewChanged?.call(_view.remember(widget.candles));

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      setState(() {
        final factor = event.scrollDelta.dy > 0 ? 1.1 : 0.9;
        _view = _view.zoom(_view.visible * factor, _count);
      });
      _reportView();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.candles.isEmpty) {
      return Center(child: Text(AppStrings.of(context).noData));
    }
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        final view = _view.clamp(_count);
        final visible = view.visible;
        final offset = view.offset;
        final lastVisible =
            ((_count - offset).ceil() - 1).clamp(0, _count - 1).toInt();
        final legendIndex = _selected ?? lastVisible;
        final panes = widget.subPanes;
        final plotH = math.max(
          1.0,
          constraints.maxHeight - CandleChartPainter.timeAxisHeight,
        );
        final layout = PaneLayout(
          plotHeight: plotH,
          subPaneCount: panes.length,
          pricePaneIndex: widget.pricePaneIndex,
        );
        return Listener(
          onPointerSignal: _onPointerSignal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: (_) => _reportView(),
            onLongPressStart: (d) =>
                setState(() => _selected = _indexAt(d.localPosition.dx)),
            onLongPressMoveUpdate: (d) =>
                setState(() => _selected = _indexAt(d.localPosition.dx)),
            onLongPressEnd: (_) => setState(() => _selected = null),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: CandleChartPainter(
                      candles: widget.candles,
                      overlays: widget.overlays,
                      bands: widget.bands,
                      subPanes: panes,
                      pricePaneIndex: widget.pricePaneIndex,
                      visible: visible,
                      offset: offset,
                      selected: _selected,
                      showTime: widget.showTime,
                      textColor: scheme.onSurfaceVariant,
                      gridColor: scheme.outlineVariant,
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  top: layout.priceTop + 4,
                  right: CandleChartPainter.priceAxisWidth + 8,
                  child: IgnorePointer(
                    child: _Legend(
                      candle: widget.candles[legendIndex],
                      index: legendIndex,
                      overlays: widget.overlays,
                      bands: widget.bands,
                      showTime: widget.showTime,
                    ),
                  ),
                ),
                for (var k = 0; k < panes.length; k++)
                  Positioned(
                    left: 8,
                    top: layout.subPaneTop(k) + 2,
                    right: CandleChartPainter.priceAxisWidth + 8,
                    child: IgnorePointer(
                      child: _SubPaneLegend(
                        pane: panes[k],
                        index: legendIndex,
                        candle: widget.candles[legendIndex],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.candle,
    required this.index,
    required this.overlays,
    required this.bands,
    required this.showTime,
  });

  final Candle candle;
  final int index;
  final List<ChartOverlay> overlays;
  final List<ChartBand> bands;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final base = Theme.of(context).textTheme.labelSmall;
    final priceColor =
        candle.isBull ? CandleChartPainter.bull : CandleChartPainter.bear;
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      children: [
        Text(formatTime(candle.time, withTime: showTime), style: base),
        Text(
          strings.ohlcLegend(
            formatPrice(candle.open),
            formatPrice(candle.high),
            formatPrice(candle.low),
            formatPrice(candle.close),
          ),
          key: const Key('price-legend'),
          style: base?.copyWith(color: priceColor),
        ),
        for (final overlay in overlays)
          Text(
            '${overlay.label} ${_valueText(overlay.values)}',
            style: base?.copyWith(color: overlay.color),
          ),
        for (final band in bands)
          Text(
            strings.bandLegend(
              band.label,
              _valueText(band.upper),
              _valueText(band.middle),
              _valueText(band.lower),
            ),
            key: ValueKey('band-legend-${band.label}'),
            style: base?.copyWith(color: band.color),
          ),
      ],
    );
  }

  String _valueText(List<double?> values) {
    if (index >= values.length) {
      return '—';
    }
    final value = values[index];
    return value == null ? '—' : formatPrice(value);
  }
}

/// Values of one sub-pane at the crosshair (or the latest visible candle).
class _SubPaneLegend extends StatelessWidget {
  const _SubPaneLegend({
    required this.pane,
    required this.index,
    required this.candle,
  });

  final SubPane pane;
  final int index;
  final Candle candle;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.labelSmall;
    final children = switch (pane) {
      VolumePane(:final maLabel, :final ma, :final maColor) => [
          Text(
            'Vol ${formatVolume(candle.volume)}',
            key: const Key('volume-legend-value'),
            style: base?.copyWith(
              color: candle.isBull
                  ? CandleChartPainter.bull
                  : CandleChartPainter.bear,
            ),
          ),
          Text(
            '$maLabel ${_text(_at(ma), formatVolume)}',
            style: base?.copyWith(color: maColor),
          ),
        ],
      DeltaPane(
        :final deltaLabel,
        :final deltas,
        :final cvdLabel,
        :final cvd,
        :final cvdColor
      ) =>
        [
          if (deltas != null) ...[
            Text(deltaLabel, style: base),
            Text(
              _text(_at(deltas), formatSignedVolume),
              key: const Key('delta-legend-value'),
              style: base?.copyWith(color: _signColor(_at(deltas))),
            ),
          ],
          if (cvd != null) ...[
            Text(cvdLabel, style: base?.copyWith(color: cvdColor)),
            Text(
              _text(_at(cvd), formatSignedVolume),
              key: const Key('cvd-legend-value'),
              style: base?.copyWith(color: cvdColor),
            ),
          ],
        ],
      RsiPane(:final label, :final values, :final color) => [
          Text(label, style: base),
          Text(
            _text(_at(values), (v) => v.toStringAsFixed(2)),
            key: const Key('rsi-legend-value'),
            style: base?.copyWith(color: color),
          ),
        ],
      MacdPane(
        :final label,
        :final result,
        :final macdColor,
        :final signalColor
      ) =>
        [
          Text(label, style: base),
          Text(
            _text(_at(result.histogram), formatPrice),
            key: const Key('macd-legend-histogram'),
            style: base?.copyWith(
              color: (_at(result.histogram) ?? 0) >= 0
                  ? CandleChartPainter.bull
                  : CandleChartPainter.bear,
            ),
          ),
          Text(
            _text(_at(result.macd), formatPrice),
            style: base?.copyWith(color: macdColor),
          ),
          Text(
            _text(_at(result.signal), formatPrice),
            style: base?.copyWith(color: signalColor),
          ),
        ],
    };
    return Wrap(spacing: 10, runSpacing: 2, children: children);
  }

  double? _at(List<double?> values) =>
      index < values.length ? values[index] : null;

  String _text(double? value, String Function(double) format) =>
      value == null ? '—' : format(value);

  /// Bull colour for non-negative values, bear for negative, null if unknown.
  Color? _signColor(double? value) => value == null
      ? null
      : value >= 0
          ? CandleChartPainter.bull
          : CandleChartPainter.bear;
}

class CandleChartPainter extends CustomPainter {
  CandleChartPainter({
    required this.candles,
    required this.overlays,
    this.bands = const [],
    this.subPanes = const [],
    this.pricePaneIndex = 0,
    required this.visible,
    required this.offset,
    required this.selected,
    required this.showTime,
    required this.textColor,
    required this.gridColor,
  });

  static const double priceAxisWidth = 64;
  static const double timeAxisHeight = 22;
  static const Color bull = Color(0xFF26A69A);
  static const Color bear = Color(0xFFEF5350);

  /// Space reserved for the legend at the top of each sub-pane.
  static const double subPaneLegendSpace = 16;

  /// Share of the plot height given to all sub-panes together: 30% for one,
  /// growing by 20% per extra pane, capped at 50% so prices stay readable.
  static double subPaneShare(int subPaneCount) =>
      subPaneCount <= 0 ? 0 : math.min(0.5, 0.1 + 0.2 * subPaneCount);

  /// Height of the price pane, given the plot height (excluding time axis).
  static double mainPaneHeight(double plotHeight, int subPaneCount) =>
      plotHeight * (1 - subPaneShare(subPaneCount));

  /// Height of each sub-pane; all sub-panes share the same height.
  static double subPaneHeight(double plotHeight, int subPaneCount) =>
      subPaneCount <= 0
          ? 0
          : plotHeight * subPaneShare(subPaneCount) / subPaneCount;

  final List<Candle> candles;
  final List<ChartOverlay> overlays;
  final List<ChartBand> bands;
  final List<SubPane> subPanes;

  /// How many of [subPanes] sit above the price pane.
  final int pricePaneIndex;

  /// Number of candles visible on screen.
  final double visible;

  /// Number of candles scrolled out of view to the right of the newest one.
  final double offset;
  final int? selected;
  final bool showTime;
  final Color textColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final count = candles.length;
    if (count == 0) {
      return;
    }
    final chartW = math.max(1.0, size.width - priceAxisWidth);
    final plotH = math.max(1.0, size.height - timeAxisHeight);
    final layout = PaneLayout(
      plotHeight: plotH,
      subPaneCount: subPanes.length,
      pricePaneIndex: pricePaneIndex,
    );
    final chartH = layout.priceHeight;
    final mainTop = layout.priceTop;
    final mainBottom = layout.priceBottom;
    final candleW = chartW / visible;
    final end = count - offset;
    final first = math.max(0, (end - visible).floor());
    final last = math.min(count - 1, end.ceil() - 1);
    if (last < first) {
      return;
    }

    // Price range: visible candles, overlay lines and band edges.
    final lines = [
      for (final overlay in overlays) overlay.values,
      for (final band in bands) ...[band.upper, band.lower],
    ];
    var lo = double.infinity;
    var hi = double.negativeInfinity;
    for (var i = first; i <= last; i++) {
      lo = math.min(lo, candles[i].low);
      hi = math.max(hi, candles[i].high);
      for (final values in lines) {
        final v = i < values.length ? values[i] : null;
        if (v != null) {
          lo = math.min(lo, v);
          hi = math.max(hi, v);
        }
      }
    }
    if (hi - lo < 1e-12) {
      hi = lo + 1;
    }
    final pad = (hi - lo) * 0.06;
    lo -= pad;
    hi += pad;

    double yOf(double price) =>
        mainTop + chartH * (1 - (price - lo) / (hi - lo));
    double xOf(int index) => chartW - (end - index - 0.5) * candleW;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;

    // Horizontal grid lines and price axis labels.
    const gridLines = 5;
    for (var g = 0; g < gridLines; g++) {
      final price = lo + (hi - lo) * g / (gridLines - 1);
      final y = yOf(price);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
      _drawText(
        canvas,
        formatPrice(price),
        Offset(
          chartW + 4,
          (y - 6).clamp(mainTop, math.max(mainTop, mainBottom - 12)).toDouble(),
        ),
        textColor,
      );
    }
    canvas.drawLine(Offset(chartW, 0), Offset(chartW, plotH), gridPaint);
    for (final y in [...layout.separators, plotH]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, mainTop, chartW, chartH));

    // Bands go first so candles stay on top of the fill.
    final bandFrom = math.max(0, first - 1);
    final bandTo = math.min(count - 1, last + 1);
    for (final band in bands) {
      _paintBand(canvas, band, bandFrom, bandTo, xOf, yOf);
    }

    // Candles.
    final bodyW = math.max(1.0, candleW * 0.7);
    final bullPaint = Paint()
      ..color = bull
      ..strokeWidth = 1;
    final bearPaint = Paint()
      ..color = bear
      ..strokeWidth = 1;
    for (var i = first; i <= last; i++) {
      final c = candles[i];
      final paint = c.isBull ? bullPaint : bearPaint;
      final x = xOf(i);
      canvas.drawLine(Offset(x, yOf(c.high)), Offset(x, yOf(c.low)), paint);
      final top = yOf(math.max(c.open, c.close));
      final bottom = yOf(math.min(c.open, c.close));
      canvas.drawRect(
        Rect.fromLTRB(
          x - bodyW / 2,
          top,
          x + bodyW / 2,
          math.max(bottom, top + 1),
        ),
        paint,
      );
    }

    // Moving averages.
    final from = math.max(0, first - 1);
    final to = math.min(count - 1, last + 1);
    for (final overlay in overlays) {
      final path = Path();
      var started = false;
      for (var i = from; i <= to && i < overlay.values.length; i++) {
        final v = overlay.values[i];
        if (v == null) {
          started = false;
          continue;
        }
        if (started) {
          path.lineTo(xOf(i), yOf(v));
        } else {
          path.moveTo(xOf(i), yOf(v));
          started = true;
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = overlay.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // Crosshair.
    final sel = selected;
    if (sel != null && sel >= first && sel <= last) {
      final crossPaint = Paint()
        ..color = textColor
        ..strokeWidth = 0.5;
      final x = xOf(sel);
      final y = yOf(candles[sel].close);
      canvas.drawLine(Offset(x, mainTop), Offset(x, mainBottom), crossPaint);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), crossPaint);
    }
    canvas.restore();

    final subH = layout.subHeight;
    for (var k = 0; k < subPanes.length; k++) {
      final top = layout.subPaneTop(k);
      final frame = _PaneFrame(
        top: top,
        innerTop: math.min(top + subH - 1, top + subPaneLegendSpace),
        bottom: top + subH,
        chartW: chartW,
        first: first,
        last: last,
        barW: bodyW,
        xOf: xOf,
      );
      final pane = subPanes[k];
      _drawAxisLabels(canvas, frame, pane);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, frame.top, chartW, frame.bottom));
      switch (pane) {
        case VolumePane():
          _paintVolume(canvas, frame, pane);
        case DeltaPane():
          _paintDelta(canvas, frame, pane);
        case RsiPane():
          _paintRsi(canvas, frame, pane);
        case MacdPane():
          _paintMacd(canvas, frame, pane);
      }
      // Continue the crosshair's vertical line through the sub-pane.
      final sel = selected;
      if (sel != null && sel >= first && sel <= last) {
        final x = xOf(sel);
        canvas.drawLine(
          Offset(x, frame.top),
          Offset(x, frame.bottom),
          Paint()
            ..color = textColor
            ..strokeWidth = 0.5,
        );
      }
      canvas.restore();
    }

    // Last price label.
    final lastCandle = candles[count - 1];
    final lastY = yOf(lastCandle.close);
    if (lastY >= mainTop && lastY <= mainBottom) {
      final tagColor = lastCandle.isBull ? bull : bear;
      canvas.drawRect(
        Rect.fromLTWH(chartW, lastY - 8, priceAxisWidth, 16),
        Paint()..color = tagColor,
      );
      _drawText(
        canvas,
        formatPrice(lastCandle.close),
        Offset(chartW + 4, lastY - 6),
        const Color(0xFFFFFFFF),
      );
    }

    // Time axis labels.
    final step = math.max(1, (visible / 4).round());
    for (var i = first; i <= last; i++) {
      if (i % step != 0) {
        continue;
      }
      final x = xOf(i);
      if (x < 30 || x > chartW - 30) {
        continue;
      }
      _drawText(
        canvas,
        formatTime(candles[i].time, withTime: showTime),
        Offset(x, plotH + 5),
        textColor,
        center: true,
      );
    }
  }

  /// Fills between the upper and lower lines of [band] for every contiguous
  /// run of values in [from]..[to], then strokes all three lines.
  void _paintBand(
    Canvas canvas,
    ChartBand band,
    int from,
    int to,
    double Function(int index) xOf,
    double Function(double price) yOf,
  ) {
    final fill = Paint()..color = band.color.withValues(alpha: 0.08);
    final edge = Paint()
      ..color = band.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final mid = Paint()
      ..color = band.color.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final upperPath = Path();
    final middlePath = Path();
    final lowerPath = Path();
    var runStart = -1;

    void closeRun(int end) {
      if (runStart < 0 || end < runStart) {
        return;
      }
      final area = Path()..moveTo(xOf(runStart), yOf(band.upper[runStart]!));
      for (var i = runStart + 1; i <= end; i++) {
        area.lineTo(xOf(i), yOf(band.upper[i]!));
      }
      for (var i = end; i >= runStart; i--) {
        area.lineTo(xOf(i), yOf(band.lower[i]!));
      }
      area.close();
      canvas.drawPath(area, fill);
      runStart = -1;
    }

    for (var i = from; i <= to; i++) {
      final u = i < band.upper.length ? band.upper[i] : null;
      final m = i < band.middle.length ? band.middle[i] : null;
      final l = i < band.lower.length ? band.lower[i] : null;
      if (u == null || m == null || l == null) {
        closeRun(i - 1);
        continue;
      }
      if (runStart < 0) {
        runStart = i;
        upperPath.moveTo(xOf(i), yOf(u));
        middlePath.moveTo(xOf(i), yOf(m));
        lowerPath.moveTo(xOf(i), yOf(l));
      } else {
        upperPath.lineTo(xOf(i), yOf(u));
        middlePath.lineTo(xOf(i), yOf(m));
        lowerPath.lineTo(xOf(i), yOf(l));
      }
    }
    closeRun(to);

    canvas
      ..drawPath(upperPath, edge)
      ..drawPath(lowerPath, edge)
      ..drawPath(middlePath, mid);
  }

  /// Value range of [pane] over the visible candles, as (lo, hi).
  (double, double) _range(_PaneFrame f, SubPane pane) {
    switch (pane) {
      case RsiPane():
        return (0, 100);
      case VolumePane():
        var hi = 0.0;
        for (var i = f.first; i <= f.last; i++) {
          hi = math.max(hi, candles[i].volume);
          final m = i < pane.ma.length ? pane.ma[i] : null;
          if (m != null) {
            hi = math.max(hi, m);
          }
        }
        return (0, hi <= 0 ? 1 : hi * 1.08);
      case DeltaPane():
        // The right axis follows the CVD line when shown.
        return pane.cvd != null ? _cvdRange(f, pane) : _deltaRange(f, pane);
      case MacdPane():
        final r = pane.result;
        return _paddedRange(
          f,
          [r.macd, r.signal, r.histogram],
          includeZero: true,
        );
    }
  }

  /// Scale of the delta histogram, always including zero.
  (double, double) _deltaRange(_PaneFrame f, DeltaPane pane) =>
      _paddedRange(f, [pane.deltas ?? const []], includeZero: true);

  /// Scale of the CVD line, fitted to its visible values only.
  (double, double) _cvdRange(_PaneFrame f, DeltaPane pane) =>
      _paddedRange(f, [pane.cvd ?? const []], includeZero: false);

  /// Fraction of the data range added above and below in [_paddedRange].
  static const double _rangePad = 0.08;

  /// Range of [series] over the visible candles, optionally widened to
  /// include zero, with [_rangePad] padding on both sides.
  (double, double) _paddedRange(
    _PaneFrame f,
    List<List<double?>> series, {
    required bool includeZero,
  }) {
    var lo = includeZero ? 0.0 : double.infinity;
    var hi = includeZero ? 0.0 : double.negativeInfinity;
    for (var i = f.first; i <= f.last; i++) {
      for (final values in series) {
        final v = i < values.length ? values[i] : null;
        if (v != null) {
          lo = math.min(lo, v);
          hi = math.max(hi, v);
        }
      }
    }
    if (lo > hi) {
      // No values at all.
      lo = 0;
      hi = 0;
    }
    if (hi - lo < 1e-12) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * _rangePad;
    return (lo - pad, hi + pad);
  }

  /// Undoes the padding of [_paddedRange], giving the data extremes.
  static (double, double) _unpadded(double lo, double hi) {
    final pad = (hi - lo) * _rangePad / (1 + 2 * _rangePad);
    return (lo + pad, hi - pad);
  }

  /// Maps a value of [pane] to a y coordinate inside [f].
  double Function(double) _yMapper(_PaneFrame f, SubPane pane) =>
      _rangeMapper(f, _range(f, pane));

  /// Maps values in the range (lo, hi) to y coordinates inside [f].
  static double Function(double) _rangeMapper(
    _PaneFrame f,
    (double, double) range,
  ) {
    final (lo, hi) = range;
    return (v) => f.innerTop + (f.bottom - f.innerTop) * (hi - v) / (hi - lo);
  }

  /// Right-axis labels for a sub-pane.
  void _drawAxisLabels(Canvas canvas, _PaneFrame f, SubPane pane) {
    final yOf = _yMapper(f, pane);
    final (lo, hi) = _range(f, pane);
    final List<(double, String)> labels = switch (pane) {
      RsiPane(:final overbought, :final oversold) => [
          (overbought, overbought.toStringAsFixed(0)),
          (oversold, oversold.toStringAsFixed(0)),
        ],
      VolumePane() => [(hi / 1.08, formatVolume(hi / 1.08))],
      // CVD scale (top / bottom of the line), or the delta scale alone.
      DeltaPane(:final cvd) => cvd != null
          ? [
              for (final v in [_unpadded(lo, hi).$2, _unpadded(lo, hi).$1])
                (v, formatVolume(v)),
            ]
          : [
              for (final v in [
                _unpadded(lo, hi).$2,
                0.0,
                _unpadded(lo, hi).$1,
              ])
                (v, formatVolume(v)),
            ],
      MacdPane() => [
          for (final v in [_unpadded(lo, hi).$2, 0.0, _unpadded(lo, hi).$1])
            (v, formatPrice(v)),
        ],
    };
    final color = switch (pane) {
      DeltaPane(:final cvd?, :final cvdColor) when cvd.isNotEmpty => cvdColor,
      _ => textColor,
    };
    for (final (value, text) in labels) {
      final y = yOf(value);
      _drawText(
        canvas,
        text,
        Offset(
          f.chartW + 4,
          (y - 6).clamp(f.top, math.max(f.top, f.bottom - 12)).toDouble(),
        ),
        color,
      );
    }
  }

  void _paintVolume(Canvas canvas, _PaneFrame f, VolumePane pane) {
    final yOf = _yMapper(f, pane);
    final baseY = yOf(0);
    for (var i = f.first; i <= f.last; i++) {
      final c = candles[i];
      final x = f.xOf(i);
      final y = math.min(yOf(c.volume), baseY - 1);
      canvas.drawRect(
        Rect.fromLTRB(x - f.barW / 2, y, x + f.barW / 2, baseY),
        Paint()..color = (c.isBull ? bull : bear).withValues(alpha: 0.6),
      );
    }
    _strokeSeries(canvas, f, pane.ma, pane.maColor, yOf);
  }

  /// Horizontal zero line across a sub-pane, when zero is inside it.
  void _drawZeroLine(Canvas canvas, _PaneFrame f, double zeroY) {
    if (zeroY < f.innerTop || zeroY > f.bottom) {
      return;
    }
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(f.chartW, zeroY),
      Paint()
        ..color = gridColor
        ..strokeWidth = 0.5,
    );
  }

  /// Delta histogram on its own zero-centred scale, then the CVD line on
  /// its own scale on top.
  void _paintDelta(Canvas canvas, _PaneFrame f, DeltaPane pane) {
    final deltas = pane.deltas;
    if (deltas != null) {
      final yOf = _rangeMapper(f, _deltaRange(f, pane));
      final zeroY = yOf(0);
      _drawZeroLine(canvas, f, zeroY);
      for (var i = f.first; i <= f.last && i < deltas.length; i++) {
        final d = deltas[i];
        if (d == null) {
          continue;
        }
        final x = f.xOf(i);
        final y = yOf(d);
        canvas.drawRect(
          Rect.fromLTRB(
            x - f.barW / 2,
            math.min(y, zeroY),
            x + f.barW / 2,
            math.max(math.max(y, zeroY), math.min(y, zeroY) + 1),
          ),
          Paint()..color = (d >= 0 ? bull : bear).withValues(alpha: 0.6),
        );
      }
    }
    final cvd = pane.cvd;
    if (cvd != null) {
      final yOf = _rangeMapper(f, _cvdRange(f, pane));
      _strokeSeries(canvas, f, cvd, pane.cvdColor, yOf, strokeWidth: 1.5);
    }
  }

  void _paintRsi(Canvas canvas, _PaneFrame f, RsiPane pane) {
    final yOf = _yMapper(f, pane);
    final upper = yOf(pane.overbought);
    final lower = yOf(pane.oversold);
    canvas.drawRect(
      Rect.fromLTRB(0, upper, f.chartW, lower),
      Paint()..color = pane.color.withValues(alpha: 0.08),
    );
    final levelPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;
    for (final y in [upper, yOf(50), lower]) {
      canvas.drawLine(Offset(0, y), Offset(f.chartW, y), levelPaint);
    }
    _strokeSeries(canvas, f, pane.values, pane.color, yOf);
  }

  void _paintMacd(Canvas canvas, _PaneFrame f, MacdPane pane) {
    final r = pane.result;
    final yOf = _yMapper(f, pane);
    final zeroY = yOf(0);
    _drawZeroLine(canvas, f, zeroY);

    // Histogram: full colour while momentum grows, faded while it shrinks.
    for (var i = f.first; i <= f.last && i < r.histogram.length; i++) {
      final h = r.histogram[i];
      if (h == null) {
        continue;
      }
      final prev = i > 0 ? r.histogram[i - 1] : null;
      final growing = prev == null || h.abs() >= prev.abs();
      final base = h >= 0 ? bull : bear;
      final x = f.xOf(i);
      final y = yOf(h);
      canvas.drawRect(
        Rect.fromLTRB(
          x - f.barW / 2,
          math.min(y, zeroY),
          x + f.barW / 2,
          math.max(math.max(y, zeroY), math.min(y, zeroY) + 1),
        ),
        Paint()..color = growing ? base : base.withValues(alpha: 0.45),
      );
    }

    _strokeSeries(canvas, f, r.macd, pane.macdColor, yOf);
    _strokeSeries(canvas, f, r.signal, pane.signalColor, yOf);
  }

  /// Draws [values] as a polyline, breaking the line at null gaps.
  void _strokeSeries(
    Canvas canvas,
    _PaneFrame f,
    List<double?> values,
    Color color,
    double Function(double) yOf, {
    double strokeWidth = 1.2,
  }) {
    final from = math.max(0, f.first - 1);
    final to = math.min(candles.length - 1, f.last + 1);
    final path = Path();
    var started = false;
    for (var i = from; i <= to && i < values.length; i++) {
      final v = values[i];
      if (v == null) {
        started = false;
        continue;
      }
      if (started) {
        path.lineTo(f.xOf(i), yOf(v));
      } else {
        path.moveTo(f.xOf(i), yOf(v));
        started = true;
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset at,
    Color color, {
    bool center = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center ? at - Offset(painter.width / 2, 0) : at);
  }

  @override
  bool shouldRepaint(CandleChartPainter oldDelegate) {
    return oldDelegate.candles != candles ||
        oldDelegate.overlays != overlays ||
        oldDelegate.bands != bands ||
        oldDelegate.subPanes != subPanes ||
        oldDelegate.pricePaneIndex != pricePaneIndex ||
        oldDelegate.visible != visible ||
        oldDelegate.offset != offset ||
        oldDelegate.selected != selected ||
        oldDelegate.showTime != showTime ||
        oldDelegate.textColor != textColor ||
        oldDelegate.gridColor != gridColor;
  }
}

/// Vertical layout of the price pane and the sub-panes inside the plot area
/// (everything above the time axis). Sub-panes keep their list order; the
/// price pane is inserted after the first [pricePaneIndex] of them.
class PaneLayout {
  PaneLayout({
    required this.plotHeight,
    required this.subPaneCount,
    required int pricePaneIndex,
  }) : pricePaneIndex = pricePaneIndex.clamp(0, subPaneCount).toInt();

  final double plotHeight;
  final int subPaneCount;
  final int pricePaneIndex;

  double get priceHeight =>
      CandleChartPainter.mainPaneHeight(plotHeight, subPaneCount);

  double get subHeight =>
      CandleChartPainter.subPaneHeight(plotHeight, subPaneCount);

  double get priceTop => pricePaneIndex * subHeight;

  double get priceBottom => priceTop + priceHeight;

  /// Top edge of sub-pane [k] (index into the sub-pane list).
  double subPaneTop(int k) => k < pricePaneIndex
      ? k * subHeight
      : priceBottom + (k - pricePaneIndex) * subHeight;

  /// Boundaries between neighbouring panes: the top of every pane except
  /// the topmost one, in ascending order.
  List<double> get separators => [
        for (final top in [
          priceTop,
          for (var k = 0; k < subPaneCount; k++) subPaneTop(k),
        ]..sort())
          if (top > 0) top,
      ];
}

/// Geometry of one sub-pane, shared by its painting helpers.
class _PaneFrame {
  const _PaneFrame({
    required this.top,
    required this.innerTop,
    required this.bottom,
    required this.chartW,
    required this.first,
    required this.last,
    required this.barW,
    required this.xOf,
  });

  final double top;

  /// Below the legend; values are mapped between [innerTop] and [bottom].
  final double innerTop;
  final double bottom;
  final double chartW;
  final int first;
  final int last;
  final double barW;
  final double Function(int index) xOf;
}
