import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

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
    this.showTime = true,
  });

  final List<Candle> candles;
  final List<ChartOverlay> overlays;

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
                      showTime: widget.showTime,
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
    required this.showTime,
  });

  final Candle candle;
  final int index;
  final List<ChartOverlay> overlays;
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
            '${overlay.label} ${_valueText(overlay)}',
            style: base?.copyWith(color: overlay.color),
          ),
      ],
    );
  }

  String _valueText(ChartOverlay overlay) {
    if (index >= overlay.values.length) {
      return '—';
    }
    final value = overlay.values[index];
    return value == null ? '—' : formatPrice(value);
  }
}

class CandleChartPainter extends CustomPainter {
  CandleChartPainter({
    required this.candles,
    required this.overlays,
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

  final List<Candle> candles;
  final List<ChartOverlay> overlays;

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
    final chartH = math.max(1.0, size.height - timeAxisHeight);
    final candleW = chartW / visible;
    final end = count - offset;
    final first = math.max(0, (end - visible).floor());
    final last = math.min(count - 1, end.ceil() - 1);
    if (last < first) {
      return;
    }

    // 價格範圍：涵蓋可見 K 線與均線。
    var lo = double.infinity;
    var hi = double.negativeInfinity;
    for (var i = first; i <= last; i++) {
      lo = math.min(lo, candles[i].low);
      hi = math.max(hi, candles[i].high);
      for (final overlay in overlays) {
        if (i < overlay.values.length) {
          final v = overlay.values[i];
          if (v != null) {
            lo = math.min(lo, v);
            hi = math.max(hi, v);
          }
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
    canvas.drawLine(Offset(chartW, 0), Offset(chartW, chartH), gridPaint);
    canvas.drawLine(Offset(0, chartH), Offset(size.width, chartH), gridPaint);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, chartW, chartH));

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
        Offset(x, chartH + 5),
        textColor,
        center: true,
      );
    }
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
        oldDelegate.visible != visible ||
        oldDelegate.offset != offset ||
        oldDelegate.selected != selected ||
        oldDelegate.showTime != showTime ||
        oldDelegate.textColor != textColor ||
        oldDelegate.gridColor != gridColor;
  }
}
