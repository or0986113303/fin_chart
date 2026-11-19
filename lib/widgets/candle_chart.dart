import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../indicators/macd.dart';
import '../models/candle.dart';
import '../util/format.dart';

/// 疊加在 K 線圖上的一條線（例如均線）。
class ChartOverlay {
  const ChartOverlay({
    required this.label,
    required this.color,
    required this.values,
  });

  final String label;
  final Color color;

  /// 與 K 線等長；無值的位置為 null。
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

/// 可拖曳、縮放的 K 線圖。
///
/// - 單指拖曳：左右捲動
/// - 雙指縮放／滑鼠滾輪：調整顯示根數
/// - 長按：顯示十字線與該根 K 線數值
class CandleChart extends StatefulWidget {
  const CandleChart({
    super.key,
    required this.candles,
    this.overlays = const [],
    this.bands = const [],
    this.subPanes = const [],
    this.showTime = true,
  });

  final List<Candle> candles;
  final List<ChartOverlay> overlays;

  /// Bands drawn on the price chart behind the candles.
  final List<ChartBand> bands;

  /// Sub-panes drawn top to bottom below the price chart.
  final List<SubPane> subPanes;

  /// 時間軸是否顯示時分（日線以上只顯示日期）。
  final bool showTime;

  @override
  State<CandleChart> createState() => _CandleChartState();
}

class _CandleChartState extends State<CandleChart> {
  static const double _minVisible = 10;

  double _visible = 120;
  double _offset = 0;
  double _startVisible = 120;
  int? _selected;
  Size _size = Size.zero;

  int get _count => widget.candles.length;

  double get _maxVisible => math.max(_minVisible, _count.toDouble());

  double get _maxOffset => math.max(0.0, _count - _minVisible);

  double get _chartWidth =>
      math.max(1.0, _size.width - CandleChartPainter.priceAxisWidth);

  @override
  void didUpdateWidget(CandleChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.candles, widget.candles)) {
      _offset = 0;
      _selected = null;
      _visible = _visible.clamp(_minVisible, _maxVisible).toDouble();
    }
  }

  int _indexAt(double dx) {
    final candleWidth = _chartWidth / _visible;
    final end = _count - _offset;
    final index = (end - (_chartWidth - dx) / candleWidth).floor();
    return index.clamp(0, _count - 1).toInt();
  }

  void _onScaleStart(ScaleStartDetails details) {
    _startVisible = _visible;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      if (details.pointerCount > 1) {
        _visible = (_startVisible / details.scale)
            .clamp(_minVisible, _maxVisible)
            .toDouble();
      }
      final candleWidth = _chartWidth / _visible;
      _offset = (_offset + details.focalPointDelta.dx / candleWidth)
          .clamp(0.0, _maxOffset)
          .toDouble();
    });
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      setState(() {
        final factor = event.scrollDelta.dy > 0 ? 1.1 : 0.9;
        _visible =
            (_visible * factor).clamp(_minVisible, _maxVisible).toDouble();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.candles.isEmpty) {
      return const Center(child: Text('沒有資料'));
    }
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        final visible = _visible.clamp(_minVisible, _maxVisible).toDouble();
        final offset = _offset.clamp(0.0, _maxOffset).toDouble();
        final lastVisible =
            ((_count - offset).ceil() - 1).clamp(0, _count - 1).toInt();
        final legendIndex = _selected ?? lastVisible;
        final panes = widget.subPanes;
        final plotH = math.max(
          1.0,
          constraints.maxHeight - CandleChartPainter.timeAxisHeight,
        );
        final mainH = CandleChartPainter.mainPaneHeight(plotH, panes.length);
        final subH = CandleChartPainter.subPaneHeight(plotH, panes.length);
        return Listener(
          onPointerSignal: _onPointerSignal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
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
                  top: 4,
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
                    top: mainH + k * subH + 2,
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
    final base = Theme.of(context).textTheme.labelSmall;
    final priceColor =
        candle.isBull ? CandleChartPainter.bull : CandleChartPainter.bear;
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      children: [
        Text(formatTime(candle.time, withTime: showTime), style: base),
        Text(
          '開 ${formatPrice(candle.open)}  高 ${formatPrice(candle.high)}  '
          '低 ${formatPrice(candle.low)}  收 ${formatPrice(candle.close)}',
          style: base?.copyWith(color: priceColor),
        ),
        for (final overlay in overlays)
          Text(
            '${overlay.label} ${_valueText(overlay.values)}',
            style: base?.copyWith(color: overlay.color),
          ),
        for (final band in bands)
          Text(
            '${band.label} 上 ${_valueText(band.upper)}  '
            '中 ${_valueText(band.middle)}  下 ${_valueText(band.lower)}',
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
}

class CandleChartPainter extends CustomPainter {
  CandleChartPainter({
    required this.candles,
    required this.overlays,
    this.bands = const [],
    this.subPanes = const [],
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

  /// 畫面上顯示的 K 線根數。
  final double visible;

  /// 最新一根 K 線右側被捲出畫面的根數。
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
    final chartH = mainPaneHeight(plotH, subPanes.length);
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

    double yOf(double price) => chartH * (1 - (price - lo) / (hi - lo));
    double xOf(int index) => chartW - (end - index - 0.5) * candleW;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;

    // 水平格線與價格刻度。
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
          (y - 6).clamp(0.0, math.max(0.0, chartH - 12)).toDouble(),
        ),
        textColor,
      );
    }
    canvas.drawLine(Offset(chartW, 0), Offset(chartW, plotH), gridPaint);
    canvas.drawLine(Offset(0, chartH), Offset(size.width, chartH), gridPaint);
    if (plotH > chartH) {
      canvas.drawLine(Offset(0, plotH), Offset(size.width, plotH), gridPaint);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, chartW, chartH));

    // Bands go first so candles stay on top of the fill.
    final bandFrom = math.max(0, first - 1);
    final bandTo = math.min(count - 1, last + 1);
    for (final band in bands) {
      _paintBand(canvas, band, bandFrom, bandTo, xOf, yOf);
    }

    // K 線。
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

    // 均線。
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

    // 十字線。
    final sel = selected;
    if (sel != null && sel >= first && sel <= last) {
      final crossPaint = Paint()
        ..color = textColor
        ..strokeWidth = 0.5;
      final x = xOf(sel);
      final y = yOf(candles[sel].close);
      canvas.drawLine(Offset(x, 0), Offset(x, chartH), crossPaint);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), crossPaint);
    }
    canvas.restore();

    final subH = subPaneHeight(plotH, subPanes.length);
    for (var k = 0; k < subPanes.length; k++) {
      final top = chartH + k * subH;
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
      if (k > 0) {
        canvas.drawLine(Offset(0, top), Offset(size.width, top), gridPaint);
      }
      final pane = subPanes[k];
      _drawAxisLabels(canvas, frame, pane);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, frame.top, chartW, frame.bottom));
      switch (pane) {
        case VolumePane():
          _paintVolume(canvas, frame, pane);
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

    // 最新價標籤。
    final lastCandle = candles[count - 1];
    final lastY = yOf(lastCandle.close);
    if (lastY >= 0 && lastY <= chartH) {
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

    // 時間刻度。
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
      case MacdPane():
        final r = pane.result;
        var lo = 0.0;
        var hi = 0.0;
        for (var i = f.first; i <= f.last; i++) {
          for (final series in [r.macd, r.signal, r.histogram]) {
            final v = i < series.length ? series[i] : null;
            if (v != null) {
              lo = math.min(lo, v);
              hi = math.max(hi, v);
            }
          }
        }
        if (hi - lo < 1e-12) {
          lo -= 1;
          hi += 1;
        }
        final pad = (hi - lo) * 0.08;
        return (lo - pad, hi + pad);
    }
  }

  /// Maps a value of [pane] to a y coordinate inside [f].
  double Function(double) _yMapper(_PaneFrame f, SubPane pane) {
    final (lo, hi) = _range(f, pane);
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
      MacdPane() => [
          // Undo the 8% padding added in _range to label the data extremes.
          for (final v in [
            hi - (hi - lo) * 0.08 / 1.16,
            0.0,
            lo + (hi - lo) * 0.08 / 1.16,
          ])
            (v, formatPrice(v)),
        ],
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
        textColor,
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
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(f.chartW, zeroY),
      Paint()
        ..color = gridColor
        ..strokeWidth = 0.5,
    );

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
    double Function(double) yOf,
  ) {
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
        ..strokeWidth = 1.2,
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
        oldDelegate.visible != visible ||
        oldDelegate.offset != offset ||
        oldDelegate.selected != selected ||
        oldDelegate.showTime != showTime ||
        oldDelegate.textColor != textColor ||
        oldDelegate.gridColor != gridColor;
  }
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
