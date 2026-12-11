import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../indicators/holder_supply.dart';
import '../indicators/macd.dart';
import '../indicators/mvrv.dart';
import '../models/holder_supply.dart';
import '../indicators/stablecoin_flows.dart';
import '../models/stablecoin.dart';
import '../models/stablecoin_config.dart';
import '../l10n/app_strings.dart';
import '../models/alert.dart';
import '../models/candle.dart';
import '../models/date_period.dart';
import '../models/drawing.dart';
import '../models/moon_phase.dart';
import '../models/mvrv_config.dart';
import '../models/pane_heights.dart';
import '../models/pane_order.dart';
import '../models/remembered_view.dart';
import '../util/contrast.dart';
import '../util/format.dart';
import 'chart_frame.dart';
import 'chart_viewport.dart';
import 'price_pan.dart';

/// Called with the view after the user moved or zoomed the chart.
typedef ChartViewChanged = ValueChanged<RememberedView>;

/// Called with a drawing the user placed or moved.
typedef DrawingChanged = ValueChanged<Drawing>;

/// The drawing tool chosen on the chart page; null is no tool.
enum DrawingTool {
  hline(DrawingKind.hline),
  trend(DrawingKind.trend),
  fib(DrawingKind.fib),
  text(DrawingKind.text),
  vline(DrawingKind.vline);

  const DrawingTool(this.kind);

  /// The kind of drawing this tool places.
  final DrawingKind kind;
}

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

  /// The pane kind, whose share of the height the user may set (028).
  ChartPane get pane => switch (this) {
        VolumePane() => ChartPane.volume,
        DeltaPane() => ChartPane.delta,
        RsiPane() => ChartPane.rsi,
        MacdPane() => ChartPane.macd,
        MvrvPane() => ChartPane.mvrv,
        StablecoinPane() => ChartPane.stablecoins,
        HoldersPane() => ChartPane.holders,
      };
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

/// What the MVRV Z-Score sub-pane can show (012 contracts/mvrv-pane.md).
enum MvrvPaneStatus {
  /// Values loaded (possibly an older series while a reload runs or failed).
  ready,

  /// No series yet; a load runs.
  loading,

  /// The load failed and there is no series; the legend offers a retry.
  unavailable,

  /// The symbol's asset has no on-chain values.
  unsupported,
}

/// MVRV Z-Score line with a zero line and its zones (012 research D7): the
/// lower zone below 0 always, the upper zone above 7 only when [upperZone]
/// (Bitcoin). The axis covers the visible values and 0, never forced to 7.
final class MvrvPane extends SubPane {
  const MvrvPane({
    this.label = 'MVRV Z',
    required this.values,
    required this.upperZone,
    this.status = MvrvPaneStatus.ready,
    this.onRetry,
    this.latest,
  });

  final String label;

  /// The latest published day of the series, shown in the legend of a
  /// candle after it (FR-011); null when not ready or empty.
  final MvrvLatest? latest;

  /// Same length as the candles when [status] is ready; may be empty
  /// otherwise.
  final List<double?> values;

  /// Whether the zone above [MvrvConfig.upperZone] is drawn.
  final bool upperZone;
  final MvrvPaneStatus status;

  /// Called from the legend when [status] is unavailable.
  final VoidCallback? onRetry;

  /// Whether the legend takes taps (the retry).
  bool get legendTakesTaps =>
      status == MvrvPaneStatus.unavailable && onRetry != null;
}

/// What the stablecoin sub-pane can show (024 data-model.md
/// "StablecoinPane").
enum StablecoinPaneStatus {
  /// Values loaded (possibly an older series while a reload runs or failed).
  ready,

  /// No series yet; a load runs.
  loading,

  /// The load failed and there is no series; the legend offers a retry.
  unavailable,
}

/// How the legend names the day of a candle: its own day, the whole day of
/// an intraday candle, or the week of a weekly candle.
enum StablecoinDayNote { daily, intraday, weekly }

/// Daily USDT and USDC issuance and redemption as stacked bars around a zero
/// line (024 research D7, D8).
final class StablecoinPane extends SubPane {
  const StablecoinPane({
    required this.label,
    this.values = const {},
    this.form = StablecoinForm.issuedRedeemed,
    this.status = StablecoinPaneStatus.ready,
    this.latest,
    this.dayNote = StablecoinDayNote.daily,
    this.onRetry,
  });

  /// The translated title.
  final String label;

  /// Per coin, as long as the candles when [status] is ready; may be empty
  /// otherwise.
  final Map<Stablecoin, List<StablecoinFlow?>> values;
  final StablecoinForm form;
  final StablecoinPaneStatus status;

  /// The latest day published for every coin, shown without the crosshair
  /// or on a candle without a flow; null when not ready or none.
  final StablecoinLatest? latest;
  final StablecoinDayNote dayNote;

  /// Called from the legend when [status] is unavailable.
  final VoidCallback? onRetry;

  /// Whether the legend takes taps (the retry).
  bool get legendTakesTaps =>
      status == StablecoinPaneStatus.unavailable && onRetry != null;
}

/// What the holder sub-pane can show (029 data-model.md "HoldersPane").
enum HoldersPaneStatus {
  /// Values loaded (possibly older ones while a refresh runs or failed).
  ready,

  /// No series yet; a load runs.
  loading,

  /// The load failed and there is no series; the legend offers a retry.
  unavailable,

  /// The coin, or the form for this coin, has no series (029 P2, P3).
  unsupported,
}

/// Coins held per holder group as one line per group on one axis fitted to
/// the visible values (029 research D6), broken at days without values
/// (A3). The groups, their names and colours follow [form].
final class HoldersPane extends SubPane {
  const HoldersPane({
    required this.label,
    required this.form,
    this.values = const [],
    this.status = HoldersPaneStatus.ready,
    this.latest,
    this.intraday = false,
    this.onRetry,
  });

  /// The translated title.
  final String label;
  final HolderForm form;

  /// One value per group of [form] for each candle, as long as the candles
  /// when [status] is ready; may be empty otherwise.
  final List<List<double>?> values;
  final HoldersPaneStatus status;

  /// The newest published day, shown without the crosshair or on a candle
  /// without values (A4); null when not ready or none.
  final HolderDay? latest;

  /// Whether the candles are shorter than a day, so the legend says the
  /// values are the whole day's (A1).
  final bool intraday;

  /// Called from the legend when [status] is unavailable.
  final VoidCallback? onRetry;

  /// Whether the legend takes taps (the retry).
  bool get legendTakesTaps =>
      status == HoldersPaneStatus.unavailable && onRetry != null;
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
    this.drawings = const [],
    this.tool,
    this.newDrawingStyle,
    this.selectedDrawingId,
    this.interval = const Duration(days: 1),
    this.onPlace,
    this.onPlaceNote,
    this.onSelect,
    this.onMove,
    this.moonPhases = false,
    this.showDateLines = false,
    this.paneHeights,
    this.onPaneHeightsChanged,
  });

  /// The pane heights the user chose (028); one app-wide setting, passed in
  /// by the chart page. Null gives `PaneHeights.empty` (the default layout).
  final PaneHeights? paneHeights;

  /// Called once when a border drag ends with changed heights, and with
  /// `PaneHeights.empty` on a double tap of a border (028).
  final ValueChanged<PaneHeights>? onPaneHeightsChanged;

  /// Whether new and full moons are marked on the price pane (023); one
  /// app-wide setting, passed in by the chart page.
  final bool moonPhases;

  /// Whether dashed vertical lines mark every period start through every pane
  /// (025); one app-wide setting, passed in by the chart page.
  final bool showDateLines;

  /// Called with the tapped moment and price when the text tool is chosen;
  /// the page asks for the text (011 research D6).
  final ValueChanged<ChartPoint>? onPlaceNote;

  /// The drawings of the symbol, in drawing order.
  final List<Drawing> drawings;

  /// The chosen drawing tool; null keeps the gestures as without drawings.
  final DrawingTool? tool;

  /// The style of the preview of an unfinished drawing of [tool]: the style
  /// the placed drawing will get (013 research D10); null gives the kind's
  /// default.
  final DrawingStyle? newDrawingStyle;

  /// The selected drawing, drawn with handles; a drag on it moves it.
  final String? selectedDrawingId;

  /// The candle length, for moments after the newest candle.
  final Duration interval;

  /// Called with a drawing placed with [tool]; its id is `''`.
  final DrawingChanged? onPlace;

  /// Called with the drawing tapped without a tool, or null for none.
  final ValueChanged<String?>? onSelect;

  /// Called with the moved drawing at the end of a drag.
  final DrawingChanged? onMove;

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

  /// Where the last pointer went down; a drag on the selected drawing is
  /// decided from it, before the touch slop moved the focal point.
  Offset? _down;

  /// The drawing being dragged: as it was, the trend line end dragged (null
  /// for the whole drawing) and where the drag started.
  ({Drawing original, int? end, Offset from})? _move;

  /// [_move]'s drawing where the finger has taken it.
  Drawing? _moved;

  /// The first point of an unfinished two-point drawing: a trend line or a
  /// Fibonacci retracement (011 research D8).
  ChartPoint? _pendingStart;

  /// Where the preview of an unfinished drawing ends: the last pointer
  /// position over the chart.
  Offset? _pointer;

  /// The price range the user moved the price pane to (022); null fits it
  /// to the candles in view. View state only: reset by a load, never stored.
  PriceRange? _movedRange;

  /// The vertical part of the current drag, when it started in the price
  /// pane rows and not on the selected drawing (022 research D3).
  PricePan? _pan;

  /// The highest high of the candles when [_pan] started (limit L3).
  double _panMaxHigh = 0;

  /// The pointers down on the chart now.
  final Set<int> _pointersDown = {};

  /// Whether a second pointer joined since the first went down: no vertical
  /// move for the rest of that gesture (contract G6).
  bool _multiPointer = false;

  /// The "fit prices" button and its tooltip. Kept as one instance so the
  /// rebuild of every drag frame skips its subtree (SC-004).
  Widget? _fitButton;
  String? _fitTooltip;

  /// The `price-fit` button with [tooltip] (022 research D6).
  Widget _fitButtonWith(String tooltip) {
    if (_fitButton == null || _fitTooltip != tooltip) {
      _fitTooltip = tooltip;
      _fitButton = IconButton.filledTonal(
        key: const Key('price-fit'),
        icon: const Icon(Icons.vertical_align_center),
        tooltip: tooltip,
        onPressed: _fitPrices,
      );
    }
    return _fitButton!;
  }

  /// Fits the price range to the candles in view again (contract R4).
  void _fitPrices() => setState(() => _movedRange = null);

  /// The border drag running now (028 research D6): its pointer, the index
  /// into `PaneLayout.separators`, where it was pressed, and every shown
  /// pane's share at the press, in display order.
  ({
    int pointer,
    int border,
    double fromY,
    List<double> shares,
    List<bool> isPrice,
  })? _resize;

  /// The sub-pane shares while [_resize] runs; null otherwise.
  List<double>? _resizeShares;

  /// Whether the gesture of the pointers down now began on a border zone:
  /// the tap, scale and long-press handlers ignore it (contract B5).
  bool _onBorder = false;

  /// Whether a mouse hovers a border zone (contract B10).
  bool _hoverBorder = false;

  /// Where [_resize] was pressed (chart coordinates).
  Offset _resizeFrom = Offset.zero;

  /// Whether [_resize]'s pointer has left the touch slop: only then does the
  /// border follow it, so a tap changes no height (research D7).
  bool _resizeFollowing = false;

  /// When and where the last border tap lifted, for the double tap that
  /// resets the heights (contract B9); null when the next tap is a first one.
  ({Duration time, Offset at})? _lastBorderTap;

  /// The kinds of the sub-panes, in list order.
  List<ChartPane> get _kinds => [for (final p in widget.subPanes) p.pane];

  /// The sub-pane shares to paint with: the drag's, else the app-wide
  /// heights resolved for the shown kinds (research D3).
  List<double> _subShares() =>
      _resizeShares ??
      resolveSubShares(_kinds, widget.paneHeights ?? PaneHeights.empty);

  /// The separators whose lower half belongs to a legend that takes taps
  /// (research D12): the pane below them is such a sub-pane.
  Set<int> _legendBorders() {
    final panes = widget.subPanes;
    final priceAt = widget.pricePaneIndex.clamp(0, panes.length).toInt();
    final out = <int>{};
    // Separator i lies above display pane i + 1; sub-pane k is display pane
    // k (above the price pane) or k + 1 (below it).
    for (var k = 0; k < panes.length; k++) {
      final display = k < priceAt ? k : k + 1;
      final takesTaps = switch (panes[k]) {
        MvrvPane(:final legendTakesTaps) => legendTakesTaps,
        StablecoinPane(:final legendTakesTaps) => legendTakesTaps,
        HoldersPane(:final legendTakesTaps) => legendTakesTaps,
        _ => false,
      };
      if (display > 0 && takesTaps) {
        out.add(display - 1);
      }
    }
    return out;
  }

  /// The border under [p] (chart coordinates), or null.
  int? _borderAt(Offset p) {
    if (widget.subPanes.isEmpty || p.dx < 0 || p.dx > _size.width) {
      return null;
    }
    return _frame().layout.borderAt(p.dy, upperOnly: _legendBorders());
  }

  /// Starts a border drag for a first pointer going down on a border zone;
  /// returns whether it did.
  bool _startResize(PointerDownEvent event) {
    final border = _borderAt(event.localPosition);
    if (border == null) {
      return false;
    }
    final subs = _subShares();
    final priceAt = widget.pricePaneIndex.clamp(0, subs.length).toInt();
    final price = 1.0 - subs.fold(0.0, (a, b) => a + b);
    setState(() {
      _resize = (
        pointer: event.pointer,
        border: border,
        fromY: event.localPosition.dy,
        shares: [...subs.sublist(0, priceAt), price, ...subs.sublist(priceAt)],
        isPrice: [
          for (var i = 0; i <= subs.length; i++) i == priceAt,
        ],
      );
      _resizeShares = subs;
      _resizeFrom = event.localPosition;
      _resizeFollowing = false;
    });
    return true;
  }

  /// Follows the pointer of [_resize] once it has left the touch slop, by
  /// the whole distance from the press (contract B1, B2, B4; research D7).
  void _moveResize(PointerMoveEvent event) {
    final resize = _resize;
    if (resize == null || event.pointer != resize.pointer) {
      return;
    }
    if (!_resizeFollowing &&
        (event.localPosition - _resizeFrom).distance <= kTouchSlop) {
      return;
    }
    _resizeFollowing = true;
    final plotH = _frame().layout.plotHeight;
    final moved = resizeBorder(
      resize.shares,
      resize.isPrice,
      resize.border,
      (event.localPosition.dy - resize.fromY) / plotH,
    );
    setState(() => _resizeShares = [
          for (var i = 0; i < moved.length; i++)
            if (!resize.isPrice[i]) moved[i],
        ]);
  }

  /// Ends [_resize] when its pointer lifts or is cancelled, reporting the
  /// shares once when they changed (contract B3, research D5).
  void _endResize(PointerEvent event) {
    final resize = _resize;
    if (resize == null || event.pointer != resize.pointer) {
      return;
    }
    final shares = _resizeShares;
    final before = [
      for (var i = 0; i < resize.shares.length; i++)
        if (!resize.isPrice[i]) resize.shares[i],
    ];
    setState(() {
      _resize = null;
      _resizeShares = null;
    });
    if (!_resizeFollowing && event is PointerUpEvent) {
      // A border tap; the second of two close ones resets (contract B9).
      final last = _lastBorderTap;
      if (last != null &&
          event.timeStamp - last.time <= kDoubleTapTimeout &&
          (event.localPosition - last.at).distance <= kDoubleTapSlop) {
        _lastBorderTap = null;
        widget.onPaneHeightsChanged?.call(PaneHeights.empty);
      } else {
        _lastBorderTap = (time: event.timeStamp, at: event.localPosition);
      }
      return;
    }
    _lastBorderTap = null;
    if (shares != null && !listEquals(shares, before)) {
      widget.onPaneHeightsChanged?.call(
        (widget.paneHeights ?? PaneHeights.empty).withShown(_kinds, shares),
      );
    }
  }

  /// Shows the resize cursor while a mouse hovers a border zone (B10).
  void _hover(Offset p) {
    final over = _borderAt(p) != null;
    if (over != _hoverBorder) {
      setState(() => _hoverBorder = over);
    }
  }

  @override
  void initState() {
    super.initState();
    _view = ChartViewport.restore(widget.initialView, widget.candles);
  }

  @override
  void didUpdateWidget(CandleChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another tool, none, or a load drops an unfinished drawing.
    if (oldWidget.tool != widget.tool ||
        oldWidget.viewResetCount != widget.viewResetCount) {
      _pendingStart = null;
      _pointer = null;
    }
    if (oldWidget.viewResetCount != widget.viewResetCount) {
      _view = ChartViewport.restore(widget.initialView, widget.candles);
      _selected = null;
      // A load starts fitted (contract R2).
      _movedRange = null;
      _pan = null;
    } else if (!identical(oldWidget.candles, widget.candles)) {
      final followed =
          _view.follow(oldWidget.candles, widget.candles, _selected);
      _view = followed.view;
      _selected = followed.selected;
    }
    if (oldWidget.selectedDrawingId != widget.selectedDrawingId) {
      _move = null;
      _moved = null;
    }
  }

  int? _indexAt(double dx) => _view.indexAt(dx, _chartWidth, _count);

  /// The unfinished drawing of [tool] from [start] to [end].
  static Drawing _twoPoint(
          DrawingTool? tool, ChartPoint start, ChartPoint end) =>
      tool == DrawingTool.fib
          ? FibRetracement(first: start, second: end)
          : TrendLine(a: start, b: end);

  /// The unfinished drawing from its first point to the pointer.
  Drawing? _preview() {
    final start = _pendingStart;
    if (start == null) {
      return null;
    }
    final p = _pointer;
    final f = _frame();
    final drawing = _twoPoint(
      widget.tool,
      start,
      p == null ? start : ChartPoint(f.timeAt(p.dx), f.priceAt(p.dy)),
    );
    final style = widget.newDrawingStyle;
    return style == null ? drawing : drawing.withStyle(style);
  }

  /// The painter for the current view; [scheme] gives its colours. The
  /// preview is left out for [_frame], whose geometry does not depend on it.
  CandleChartPainter _painter(ColorScheme? scheme, {bool preview = true}) {
    final view = _view.clamp(_count);
    final moved = _moved;
    return CandleChartPainter(
      candles: widget.candles,
      overlays: widget.overlays,
      bands: widget.bands,
      subPanes: widget.subPanes,
      pricePaneIndex: widget.pricePaneIndex,
      visible: view.visible,
      offset: view.offset,
      selected: _selected,
      showTime: widget.showTime,
      textColor: scheme?.onSurfaceVariant ?? const Color(0xFF000000),
      gridColor: scheme?.outlineVariant ?? const Color(0xFF000000),
      drawings: moved == null
          ? widget.drawings
          : [
              for (final d in widget.drawings) d.id == moved.id ? moved : d,
            ],
      selectedDrawingId: widget.selectedDrawingId,
      preview: preview ? _preview() : null,
      interval: widget.interval,
      priceRange: _movedRange,
      moonPhases: widget.moonPhases,
      showDateLines: widget.showDateLines,
      subShares: _subShares(),
      activeBorder: _resize?.border,
      accentColor: scheme?.primary ?? const Color(0xFF2962FF),
    );
  }

  /// The geometry of what is painted now, for hit tests and placing.
  ChartFrame _frame() => _painter(null, preview: false).frame(_size);

  void _onTap(Offset p) {
    final f = _frame();
    switch (widget.tool) {
      case DrawingTool.hline:
        if (!f.inPricePane(p)) {
          return;
        }
        final line = HorizontalLine(price: snapPrice(f.priceAt(p.dy)));
        if (line.isValid) {
          widget.onPlace?.call(line);
        }
      case DrawingTool.trend || DrawingTool.fib:
        if (!f.inPricePane(p)) {
          return;
        }
        final point = ChartPoint(f.timeAt(p.dx), f.priceAt(p.dy));
        final start = _pendingStart;
        if (start == null) {
          setState(() {
            _pendingStart = point;
            _pointer = p;
          });
          return;
        }
        final drawing = _twoPoint(widget.tool, start, point);
        if (widget.tool == DrawingTool.fib && !drawing.isValid) {
          // A second point at the first one's moment: keep waiting (011
          // research D8).
          setState(() => _pointer = p);
          return;
        }
        setState(() {
          _pendingStart = null;
          _pointer = null;
        });
        if (drawing.isValid) {
          widget.onPlace?.call(drawing);
        }
      case DrawingTool.vline:
        // At the start of the candle slot under the tap (026 research D2).
        if (f.inPricePane(p)) {
          widget.onPlace?.call(VerticalLine(time: f.slotStartAt(p.dx)));
        }
      case DrawingTool.text:
        // The page asks for the text (011 research D6).
        if (f.inPricePane(p)) {
          widget.onPlaceNote?.call(ChartPoint(f.timeAt(p.dx), f.priceAt(p.dy)));
        }
      case null:
        widget.onSelect?.call(hitDrawing(widget.drawings, p, f)?.id);
    }
  }

  /// The drag of the selected drawing that starts at [_down], or null when
  /// the drag pans the chart.
  ({Drawing original, int? end, Offset from})? _dragOnSelected(
    ScaleStartDetails details,
  ) {
    final selected = widget.selectedDrawingId;
    final down = _down;
    if (widget.tool != null ||
        selected == null ||
        down == null ||
        details.pointerCount != 1) {
      return null;
    }
    final hit = hitDrawing(widget.drawings, down, _frame());
    if (hit == null || hit.id != selected) {
      return null;
    }
    final original = widget.drawings.firstWhere((d) => d.id == selected);
    return (original: original, end: hit.end, from: down);
  }

  /// [move]'s drawing taken from its start to [to] in [f].
  static Drawing _movedTo(
    ({Drawing original, int? end, Offset from}) move,
    Offset to,
    ChartFrame f,
  ) {
    final dp = f.priceAt(to.dy) - f.priceAt(move.from.dy);
    final dt = f.timeAt(to.dx).difference(f.timeAt(move.from.dx));
    return switch (move.original) {
      final HorizontalLine line => () {
          final moved = line.moveBy(Duration.zero, dp);
          return moved.copyWith(price: snapPrice(moved.price));
        }(),
      final TrendLine line => switch (move.end) {
          null => line.moveBy(dt, dp),
          final end =>
            line.withEnd(end, (end == 0 ? line.a : line.b).moveBy(dt, dp)),
        },
      final FibRetracement fib => switch (move.end) {
          null => fib.moveBy(dt, dp),
          final end => fib.withEnd(
              end, (end == 0 ? fib.first : fib.second).moveBy(dt, dp)),
        },
      final TextNote note => note.moveBy(dt, dp),
      // One candle slot at a time (026 research D2).
      final VerticalLine line => line.copyWith(
          time: f.slotStartAt(f.xOfTime(line.time) + to.dx - move.from.dx),
        ),
    };
  }

  /// Moves the end of the preview of an unfinished drawing to [p].
  void _followPointer(Offset p) {
    if (_pendingStart != null) {
      setState(() => _pointer = p);
    }
  }

  void _onScaleStart(ScaleStartDetails details) {
    if (_onBorder) {
      // The gesture resizes panes (028 contract B5).
      return;
    }
    _startVisible = _view.visible;
    _move = _dragOnSelected(details);
    _moved = null;
    _pan = _priceDrag(details);
  }

  /// The vertical part of a drag that starts at [_down]: only for one
  /// pointer in the price pane rows (its price axis included), never for a
  /// drawing move (contract G4, G5, G6).
  PricePan? _priceDrag(ScaleStartDetails details) {
    final down = _down;
    if (down == null ||
        _move != null ||
        _multiPointer ||
        details.pointerCount != 1 ||
        _count == 0) {
      return null;
    }
    final layout = _frame().layout;
    if (down.dy < layout.priceTop ||
        down.dy > layout.priceBottom ||
        down.dx < 0 ||
        down.dx > _size.width) {
      return null;
    }
    _panMaxHigh = widget.candles.map((c) => c.high).reduce(math.max);
    return PricePan(down);
  }

  /// Moves the price range with [_pan] for the pointer at [focal].
  void _movePrices(Offset focal) {
    final pan = _pan;
    if (pan == null || pan.cancelled) {
      return;
    }
    final f = _frame();
    // The shown range is needed only once, when the drag activates.
    final shown = pan.base ?? PriceRange(f.lo, f.hi);
    final moved = pan.update(focal, shown, f.layout.priceHeight, _panMaxHigh);
    if (moved != null) {
      _movedRange = moved;
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_onBorder) {
      return;
    }
    _pan = null;
    final move = _move;
    if (move == null) {
      _reportView();
      return;
    }
    final moved = _moved;
    setState(() {
      _move = null;
      _moved = null;
    });
    if (moved != null && moved != move.original && moved.isValid) {
      widget.onMove?.call(moved);
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_onBorder) {
      return;
    }
    final move = _move;
    if (move != null) {
      setState(
          () => _moved = _movedTo(move, details.localFocalPoint, _frame()));
      return;
    }
    setState(() {
      if (details.pointerCount > 1) {
        _pan?.cancel();
        _view = _view.zoom(_startVisible / details.scale, _count);
      } else {
        _movePrices(details.localFocalPoint);
      }
      final candleWidth = _chartWidth / _view.visible;
      _view = _view.pan(details.focalPointDelta.dx / candleWidth, _count);
    });
  }

  /// Reports the current view to [CandleChart.onViewChanged].
  void _reportView() =>
      widget.onViewChanged?.call(_view.remember(widget.candles));

  void _onPointerDown(PointerDownEvent event) {
    _down = event.localPosition;
    if (_pointersDown.isEmpty) {
      // A first pointer on a border zone resizes; the whole gesture is then
      // the resize's (028 contract B4, B5).
      _onBorder = _startResize(event);
    } else {
      // A second pointer: the vertical part of this gesture ends (G6).
      _multiPointer = true;
      _pan?.cancel();
    }
    _pointersDown.add(event.pointer);
  }

  void _onPointerGone(PointerEvent event) {
    _endResize(event);
    _pointersDown.remove(event.pointer);
    if (_pointersDown.isEmpty) {
      _multiPointer = false;
    }
  }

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
        final offset = _view.clamp(_count).offset;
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
          subShares: _subShares(),
        );
        return Listener(
          onPointerSignal: _onPointerSignal,
          onPointerDown: _onPointerDown,
          onPointerUp: _onPointerGone,
          onPointerCancel: _onPointerGone,
          onPointerHover: (e) {
            _followPointer(e.localPosition);
            _hover(e.localPosition);
          },
          onPointerMove: (e) {
            _followPointer(e.localPosition);
            _moveResize(e);
          },
          child: MouseRegion(
            cursor: _hoverBorder || _resize != null
                ? SystemMouseCursors.resizeRow
                : MouseCursor.defer,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                if (!_onBorder) {
                  _onTap(d.localPosition);
                }
              },
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              onLongPressStart: (d) {
                if (!_onBorder) {
                  setState(() => _selected = _indexAt(d.localPosition.dx));
                }
              },
              onLongPressMoveUpdate: (d) {
                if (!_onBorder) {
                  setState(() => _selected = _indexAt(d.localPosition.dx));
                }
              },
              onLongPressEnd: (_) => setState(() => _selected = null),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _painter(scheme)),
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
                        // Only with the crosshair (023 FR-008): the phase in
                        // the span of the candle under it.
                        moonPhase: widget.moonPhases && _selected != null
                            ? moonPhaseIn(
                                widget.candles[legendIndex].time,
                                _frame().slotEnd(legendIndex),
                              )
                            : null,
                      ),
                    ),
                  ),
                  for (var k = 0; k < panes.length; k++)
                    Positioned(
                      left: 8,
                      top: layout.subPaneTop(k) + 2,
                      right: CandleChartPainter.priceAxisWidth + 8,
                      // Only the MVRV, stablecoin and holder retries take
                      // taps; every other legend lets gestures through to
                      // the chart.
                      child: IgnorePointer(
                        ignoring: switch (panes[k]) {
                          MvrvPane(:final legendTakesTaps) => !legendTakesTaps,
                          StablecoinPane(:final legendTakesTaps) =>
                            !legendTakesTaps,
                          HoldersPane(:final legendTakesTaps) =>
                            !legendTakesTaps,
                          _ => true,
                        },
                        child: _SubPaneLegend(
                          pane: panes[k],
                          index: legendIndex,
                          candle: widget.candles[legendIndex],
                          crosshair: _selected != null,
                        ),
                      ),
                    ),
                  if (_movedRange != null)
                    // Fits the moved range again (022 research D6): bottom
                    // right of the price pane, left of the price axis.
                    Positioned(
                      right: CandleChartPainter.priceAxisWidth + 4,
                      bottom: constraints.maxHeight - layout.priceBottom + 4,
                      child: _fitButtonWith(AppStrings.of(context).fitPrices),
                    ),
                ],
              ),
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
    this.moonPhase,
  });

  final Candle candle;
  final int index;
  final List<ChartOverlay> overlays;
  final List<ChartBand> bands;
  final bool showTime;

  /// The moon phase in the span of the candle at the crosshair (023), or
  /// null for no moon phase text.
  final MoonPhaseEvent? moonPhase;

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
        if (moonPhase case final phase?)
          Text(
            strings.moonPhaseLegend(
              strings.moonPhaseName(phase.phase),
              formatUtcMoment(phase.time),
            ),
            key: const Key('moon-legend'),
            style: base,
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
    this.crosshair = false,
  });

  final SubPane pane;
  final int index;
  final Candle candle;

  /// Whether [index] is the candle under the crosshair (otherwise the
  /// newest); the stablecoin legend then names the latest published day
  /// (024 contract L2).
  final bool crosshair;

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
      MvrvPane(
        :final label,
        :final values,
        :final status,
        :final onRetry,
        :final latest
      ) =>
        [
          ...switch (status) {
            MvrvPaneStatus.ready => [
                Text(label, style: base),
                Text(
                  _text(_at(values), (v) => v.toStringAsFixed(2)),
                  key: const Key('mvrv-legend-value'),
                  style: base?.copyWith(color: const Color(MvrvConfig.color)),
                ),
                if (_at(values) == null &&
                    latest != null &&
                    _afterDay(candle.time, latest.day))
                  Text(
                    AppStrings.of(context).mvrvLatest(
                      latest.value.toStringAsFixed(2),
                      formatUtcDate(latest.day),
                    ),
                    key: const Key('mvrv-legend-latest'),
                    style: base,
                  ),
              ],
            MvrvPaneStatus.loading => [
                Text(label, style: base),
                Text(
                  AppStrings.of(context).mvrvLoading,
                  key: const Key('mvrv-legend-status'),
                  style: base,
                ),
              ],
            MvrvPaneStatus.unavailable => [
                Text(label, style: base),
                GestureDetector(
                  key: const Key('mvrv-retry'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onRetry,
                  child: Text(
                    AppStrings.of(context).mvrvUnavailable,
                    style: base?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            MvrvPaneStatus.unsupported => [
                Text(label, style: base),
                Text(
                  AppStrings.of(context).mvrvUnsupported,
                  key: const Key('mvrv-legend-status'),
                  style: base,
                ),
              ],
          },
          Text(
            AppStrings.of(context).onChainSource,
            key: const Key('mvrv-legend-source'),
            style: base,
          ),
        ],
      StablecoinPane(:final label, :final status, :final onRetry) => [
          Text(label, style: base),
          ...switch (status) {
            StablecoinPaneStatus.ready =>
              _stablecoinParts(context, base, pane as StablecoinPane),
            StablecoinPaneStatus.loading => [
                Text(
                  AppStrings.of(context).stablecoinLoading,
                  key: const Key('stablecoin-legend-status'),
                  style: base,
                ),
              ],
            StablecoinPaneStatus.unavailable => [
                GestureDetector(
                  key: const Key('stablecoin-retry'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onRetry,
                  child: Text(
                    AppStrings.of(context).stablecoinUnavailable,
                    style: base?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
          },
          Text(
            AppStrings.of(context).onChainSource,
            key: const Key('stablecoin-legend-source'),
            style: base,
          ),
        ],
      HoldersPane(:final label, :final status, :final onRetry) => [
          Text(label, style: base),
          ...switch (status) {
            HoldersPaneStatus.ready =>
              _holderParts(context, base, pane as HoldersPane),
            HoldersPaneStatus.loading => [
                Text(
                  AppStrings.of(context).holdersLoading,
                  key: const Key('holders-legend-status'),
                  style: base,
                ),
              ],
            HoldersPaneStatus.unavailable => [
                GestureDetector(
                  key: const Key('holders-retry'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onRetry,
                  child: Text(
                    AppStrings.of(context).holdersUnavailable,
                    style: base?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            HoldersPaneStatus.unsupported => [
                Text(
                  AppStrings.of(context).holdersUnsupported,
                  key: const Key('holders-legend-status'),
                  style: base,
                ),
              ],
          },
          Text(
            AppStrings.of(context).holdersSource,
            key: const Key('holders-legend-source'),
            style: base,
          ),
        ],
    };
    return Wrap(spacing: 10, runSpacing: 2, children: children);
  }

  double? _at(List<double?> values) =>
      index < values.length ? values[index] : null;

  /// The day and the amounts of both coins (024 contract L1, L2): the
  /// candle's own day under the crosshair when it has a flow, otherwise the
  /// latest day published for every coin; nothing without either.
  List<Widget> _stablecoinParts(
    BuildContext context,
    TextStyle? base,
    StablecoinPane pane,
  ) {
    final strings = AppStrings.of(context);
    final own = {
      for (final coin in Stablecoin.values)
        coin: switch (pane.values[coin]) {
          final list? when index < list.length => list[index],
          _ => null,
        },
    };
    final String dayText;
    final Map<Stablecoin, StablecoinFlow?> flows;
    final latest = pane.latest;
    if (crosshair && own.values.any((f) => f != null)) {
      final t = candle.time.toUtc();
      final date = formatUtcDate(DateTime.utc(t.year, t.month, t.day));
      dayText = switch (pane.dayNote) {
        StablecoinDayNote.daily => strings.stablecoinDay(date),
        StablecoinDayNote.intraday => strings.stablecoinDaily(date),
        StablecoinDayNote.weekly => strings.stablecoinWeek(date),
      };
      flows = own;
    } else if (latest != null) {
      dayText = strings.stablecoinLatest(formatUtcDate(latest.day));
      flows = latest.flows;
    } else {
      return const [];
    }
    return [
      Text(dayText, key: const Key('stablecoin-legend-day'), style: base),
      for (final coin in Stablecoin.values)
        Text(
          _stablecoinAmount(coin, flows[coin], pane.form),
          key: Key('stablecoin-legend-${coin.asset}'),
          style: base?.copyWith(color: Color(coin.color)),
        ),
    ];
  }

  /// The day and the value of every group (029 A1, A4, V4): the candle's
  /// own day under the crosshair when it has values, otherwise the newest
  /// published day; nothing without either.
  List<Widget> _holderParts(
    BuildContext context,
    TextStyle? base,
    HoldersPane pane,
  ) {
    final strings = AppStrings.of(context);
    final own = index < pane.values.length ? pane.values[index] : null;
    final latest = pane.latest;
    final String dayText;
    final List<double> values;
    if (crosshair && own != null) {
      final t = candle.time.toUtc();
      final date = formatUtcDate(DateTime.utc(t.year, t.month, t.day));
      dayText =
          pane.intraday ? strings.holdersDaily(date) : strings.holdersDay(date);
      values = own;
    } else if (latest != null) {
      dayText = strings.holdersLatest(formatUtcDate(latest.day));
      values = latest.values;
    } else {
      return const [];
    }
    final groups = pane.form.groups;
    return [
      Text(dayText, key: const Key('holders-legend-day'), style: base),
      for (var k = 0; k < groups.length && k < values.length; k++)
        Text(
          '${strings.holderGroupName(groups[k])} ${formatVolume(values[k])}',
          key: Key('holders-legend-${groups[k].name}'),
          style: base?.copyWith(color: Color(groups[k].color)),
        ),
    ];
  }

  /// `USDT +1.20B / -350.00M`, or the signed net in the net form; a dash
  /// without a flow. Symbols and amounts are not translated.
  static String _stablecoinAmount(
    Stablecoin coin,
    StablecoinFlow? flow,
    StablecoinForm form,
  ) {
    if (flow == null) {
      return '${coin.symbol} —';
    }
    return switch (form) {
      StablecoinForm.issuedRedeemed => '${coin.symbol} '
          '+${formatVolume(flow.issued)} / -${formatVolume(flow.redeemed)}',
      StablecoinForm.net => '${coin.symbol} ${formatSignedVolume(flow.net)}',
    };
  }

  /// Whether [time] falls on a UTC day after the UTC midnight [day].
  static bool _afterDay(DateTime time, DateTime day) {
    final t = time.toUtc();
    return DateTime.utc(t.year, t.month, t.day).isAfter(day);
  }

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
    this.drawings = const [],
    this.selectedDrawingId,
    this.preview,
    this.interval = const Duration(days: 1),
    this.priceRange,
    this.moonPhases = false,
    this.showDateLines = false,
    this.subShares,
    this.activeBorder,
    this.accentColor = const Color(0xFF2962FF),
  });

  /// Each sub-pane's share of the plot height (028), in [subPanes] order;
  /// null gives the default layout (`PaneLayout`).
  final List<double>? subShares;

  /// The index into `PaneLayout.separators` of the border being dragged,
  /// painted in [accentColor] and [activeBorderWidth] wide (028 research D8).
  final int? activeBorder;

  /// The colour of [activeBorder]: the theme's primary colour.
  final Color accentColor;

  /// The stroke width of the border being dragged.
  static const double activeBorderWidth = 2;

  /// Whether a dashed vertical line marks every period start in view, through
  /// every pane (025).
  final bool showDateLines;

  /// The dash and gap lengths and the stroke width of a date line (025
  /// research D3).
  static const double dateLineDash = 4;
  static const double dateLineGap = 4;
  static const double dateLineWidth = 1;

  /// The colour of the date lines: the text colour at 35 % opacity, faint but
  /// readable on the dark background (025 research D3).
  Color get dateLineColor => textColor.withValues(alpha: textColor.a * 0.35);

  /// The date lines for [size], used by [paint] and the tests: every start of
  /// the chart interval's period from the first candle's start to the right
  /// edge of the plot (both edges included), at its moment's x (025 research
  /// D2). Empty when [showDateLines] is off or there are no candles.
  List<({DateTime time, double x})> dateLines(Size size) {
    if (!showDateLines || candles.isEmpty) {
      return const [];
    }
    final f = frame(size);
    final first = candles.first.time;
    final left = f.timeAt(0);
    final starts = periodStarts(
      left.isBefore(first) ? first : left,
      f.timeAt(f.chartWidth).add(const Duration(milliseconds: 1)),
      datePeriodFor(interval),
    );
    return [for (final t in starts) (time: t, x: f.xOfTime(t))];
  }

  /// The vertical lines (026) for [size], used by [paint] and the tests: each
  /// one whose x lies within the plot or within its stroke width of it, at
  /// its moment's x, in drawing order (026 research D3).
  List<({VerticalLine line, double x})> verticalLines(Size size) {
    if (candles.isEmpty) {
      return const [];
    }
    final f = frame(size);
    final lines = <({VerticalLine line, double x})>[];
    for (final drawing in drawings) {
      if (drawing is! VerticalLine) {
        continue;
      }
      final x = f.xOfTime(drawing.time);
      final width = strokeOf(drawing, drawing.id == selectedDrawingId).width;
      if (x >= -width && x <= f.chartWidth + width) {
        lines.add((line: drawing, x: x));
      }
    }
    return lines;
  }

  /// The height of a vertical line's label on the time axis (026).
  static const double verticalLabelHeight = 16;

  /// The space between a vertical line's label text and its box.
  static const double verticalLabelPadding = 4;

  /// The text of [line]'s label: the time axis labels' own format, so it
  /// reads as the label of the candle it stands on (026 research D4).
  String _verticalLabelText(VerticalLine line) =>
      formatTime(line.time, withTime: showTime);

  /// The box of [line]'s label on the time axis for [size]: centred at the
  /// line, shifted to stay within the plot width (026 research D4).
  Rect verticalLabelRect(Size size, VerticalLine line) {
    final f = frame(size);
    final label = labelLayout(
      _verticalLabelText(line),
      labelTextOn(Color(line.style.color)),
    );
    final width = label.width + 2 * verticalLabelPadding;
    _releaseLabel(label);
    final left = (f.xOfTime(line.time) - width / 2)
        .clamp(0.0, math.max(0.0, f.chartWidth - width))
        .toDouble();
    return Rect.fromLTWH(
      left,
      f.layout.plotHeight + 3,
      width,
      verticalLabelHeight,
    );
  }

  /// The moved price range (022), passed to [frame]; null fits the range to
  /// the candles in view.
  final PriceRange? priceRange;

  /// Whether new and full moons are marked along the bottom of the price pane
  /// (023).
  final bool moonPhases;

  /// The radius of a moon phase mark, the same at every zoom (023 research
  /// D5).
  static const double moonMarkRadius = 5;

  /// The gap between a moon phase mark and the bottom of the price pane.
  static const double moonMarkInset = 3;

  /// The moon phase marks for [size], used by [paint] and the tests: every new
  /// and full moon from the first candle's start whose moment lies within
  /// [moonMarkRadius] of the plot area (023 research D4), at its moment's x on
  /// the bottom edge of the price pane. Empty when [moonPhases] is off or
  /// there are no candles.
  List<({MoonPhaseEvent event, Offset center})> moonMarks(Size size) {
    if (!moonPhases || candles.isEmpty) {
      return const [];
    }
    final f = frame(size);
    final first = candles.first.time;
    final from = f.timeAt(-moonMarkRadius);
    final events = moonPhaseEvents(
      from.isBefore(first) ? first : from,
      f.timeAt(f.chartWidth + moonMarkRadius),
    );
    final y = f.layout.priceBottom - moonMarkInset - moonMarkRadius;
    return [
      for (final event in events)
        (event: event, center: Offset(f.xOfTime(event.time), y)),
    ];
  }

  /// Drawings on the price pane; they never change its price range.
  final List<Drawing> drawings;

  /// The drawing drawn with handles.
  final String? selectedDrawingId;

  /// The unfinished trend line while it is placed.
  final Drawing? preview;

  /// The candle length, for moments after the newest candle.
  final Duration interval;

  static const double priceAxisWidth = 64;
  static const double timeAxisHeight = 22;
  static const Color bull = Color(0xFF26A69A);
  static const Color bear = Color(0xFFEF5350);

  /// Space reserved for the legend at the top of each sub-pane.
  static const double subPaneLegendSpace = 16;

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

  /// The geometry this painter uses for [size]; the chart's gestures use the
  /// same (research.md D3).
  ChartFrame frame(Size size) => ChartFrame(
        candles: candles,
        overlays: overlays,
        bands: bands,
        viewport: ChartViewport(visible: visible, offset: offset),
        size: size,
        layout: PaneLayout(
          plotHeight: math.max(1.0, size.height - timeAxisHeight),
          subPaneCount: subPanes.length,
          pricePaneIndex: pricePaneIndex,
          subShares: subShares,
        ),
        interval: interval,
        noteSize: noteBoxSize,
        priceRange: priceRange,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final count = candles.length;
    if (count == 0) {
      return;
    }
    final frame = this.frame(size);
    final layout = frame.layout;
    final chartW = frame.chartWidth;
    final plotH = layout.plotHeight;
    final chartH = layout.priceHeight;
    final mainTop = layout.priceTop;
    final mainBottom = layout.priceBottom;
    final candleW = frame.candleWidth;
    final first = frame.first;
    final last = frame.last;
    if (last < first) {
      return;
    }
    final lo = frame.lo;
    final hi = frame.hi;
    final yOf = frame.yOf;
    final xOf = frame.xOfIndex;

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
    final borders = layout.separators;
    for (var i = 0; i < borders.length; i++) {
      final y = borders[i];
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        i == activeBorder
            ? (Paint()
              ..color = accentColor
              ..strokeWidth = activeBorderWidth)
            : gridPaint,
      );
    }
    canvas.drawLine(Offset(0, plotH), Offset(size.width, plotH), gridPaint);

    // Date lines (025) behind everything else, through every pane: all dashes
    // of all lines in one call, before the per-pane clips.
    final dates = dateLines(size);
    if (dates.isNotEmpty) {
      const step = dateLineDash + dateLineGap;
      final perLine = (plotH / step).ceil();
      final points = Float32List(dates.length * perLine * 4);
      var n = 0;
      for (final line in dates) {
        final x = line.x.clamp(0.0, chartW);
        for (var y = 0.0; y < plotH; y += step) {
          points[n++] = x;
          points[n++] = y;
          points[n++] = x;
          points[n++] = math.min(y + dateLineDash, plotH);
        }
      }
      canvas.drawRawPoints(
        PointMode.lines,
        n == points.length ? points : Float32List.sublistView(points, 0, n),
        Paint()
          ..color = dateLineColor
          ..strokeWidth = dateLineWidth,
      );
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, mainTop, chartW, chartH));

    // Bands go first so candles stay on top of the fill.
    final bandFrom = math.max(0, first - 1);
    final bandTo = math.min(count - 1, last + 1);
    for (final band in bands) {
      _paintBand(canvas, band, bandFrom, bandTo, xOf, yOf);
    }

    // Moon phase marks (023) under the candles: a disc for a new moon, a ring
    // for a full moon.
    final marks = moonMarks(size);
    if (marks.isNotEmpty) {
      final newMoonPaint = Paint()..color = textColor;
      final fullMoonPaint = Paint()
        ..color = textColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final mark in marks) {
        canvas.drawCircle(
          mark.center,
          moonMarkRadius,
          mark.event.phase == MoonPhase.newMoon ? newMoonPaint : fullMoonPaint,
        );
      }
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

    // Drawings over the candles; they never change the price range.
    for (final drawing in drawings) {
      _paintDrawing(canvas, frame, drawing, drawing.id == selectedDrawingId);
    }
    if (preview case final preview?) {
      _paintDrawing(canvas, frame, preview, true);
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

    for (var k = 0; k < subPanes.length; k++) {
      final top = layout.subPaneTop(k);
      final subH = layout.subPaneHeight(k);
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
        case MvrvPane():
          _paintMvrv(canvas, frame, pane);
        case StablecoinPane():
          _paintStablecoins(canvas, frame, pane);
        case HoldersPane():
          _paintHolders(canvas, frame, pane);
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

    // Vertical lines (026) through every pane, above the panes' contents:
    // one pass under a clip of the whole plot (026 research D3).
    final verticals = verticalLines(size);
    if (verticals.isNotEmpty) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, chartW, plotH));
      for (final (:line, :x) in verticals) {
        final selected = line.id == selectedDrawingId;
        final (:color, :width, dashed: _) = strokeOf(line, selected);
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, plotH),
          Paint()
            ..color = color
            ..strokeWidth = width,
        );
        if (selected) {
          _paintHandle(canvas, Offset(x, (mainTop + mainBottom) / 2), color);
        }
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

    // Moments of vertical lines on the time axis, over its labels, in each
    // line's colour (026 research D4).
    for (final (:line, :x) in verticals) {
      if (x < 0 || x > chartW) {
        continue;
      }
      final fill = Color(line.style.color);
      final rect = verticalLabelRect(size, line);
      canvas.drawRect(rect, Paint()..color = fill);
      final label = labelLayout(_verticalLabelText(line), labelTextOn(fill));
      label.paint(
        canvas,
        Offset(
          rect.left + verticalLabelPadding,
          rect.top + (rect.height - label.height) / 2,
        ),
      );
      _releaseLabel(label);
    }

    // Prices of horizontal lines on the axis, over the grid labels.
    for (final drawing in drawings) {
      if (drawing is! HorizontalLine) {
        continue;
      }
      final y = yOf(drawing.price);
      if (y < mainTop || y > mainBottom) {
        continue;
      }
      // In the line's own colour with readable text (013 research D11).
      final fill = Color(drawing.style.color);
      canvas.drawRect(
        Rect.fromLTWH(chartW, y - 8, priceAxisWidth, 16),
        Paint()..color = fill,
      );
      _drawText(
        canvas,
        formatPrice(drawing.price),
        Offset(chartW + 4, y - 6),
        labelTextOn(fill),
      );
      if (drawing.alert case final alert?) {
        _paintAlertMark(canvas, chartW - 6, y, alert);
      }
    }
  }

  /// Colour of the axis mark of a waiting alert (013: lines keep their own
  /// colour and are dashed instead).
  static const Color alertColor = Color(0xFFFFB300);

  /// Whether [drawing]'s alert is waiting (the line is drawn dashed).
  static bool _alertWaiting(Drawing drawing) =>
      drawing.alert?.state == AlertState.waiting;

  /// Colour, width and dash of [drawing] as painted (013 research D3): its
  /// own colour always; a line's or a Fibonacci retracement's width by its
  /// size step, 0.8 thicker when [selected]; a note's box border 1, 2 when
  /// [selected]; dashed while a line's alert is waiting.
  static ({Color color, double width, bool dashed}) strokeOf(
    Drawing drawing,
    bool selected,
  ) {
    final style = drawing.style;
    final width = switch (drawing) {
      TextNote() => selected ? 2.0 : 1.0,
      _ => _lineWidth(style) + (selected ? 0.8 : 0.0),
    };
    return (
      color: Color(style.color),
      width: width,
      dashed: _alertWaiting(drawing),
    );
  }

  /// The line width of [style]'s size step.
  static double _lineWidth(DrawingStyle style) =>
      lineWidths[style.size.clamp(0, lineWidths.length - 1)];

  /// The width of a Fibonacci retracement's dashed joining line: 1 at the
  /// default width, in step with it (013 research D3).
  static double fibJoiningWidth(FibRetracement fib) =>
      _lineWidth(fib.style) / lineWidths.first;

  /// Black or white, whichever reads better on [fill] (013 research D11); the
  /// rule lives in [textColorOn], shared with the coin badge (017).
  static Color labelTextOn(Color fill) => textColorOn(fill);

  /// Paints [drawing] in the price pane (the canvas is clipped to it), with
  /// handles when [selected]; a waiting alert makes it dashed.
  void _paintDrawing(
    Canvas canvas,
    ChartFrame f,
    Drawing drawing,
    bool selected,
  ) {
    final (:color, :width, :dashed) = strokeOf(drawing, selected);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    void line(Offset from, Offset to) => dashed
        ? _dashedLine(canvas, from, to, paint)
        : canvas.drawLine(from, to, paint);
    switch (drawing) {
      case HorizontalLine(:final price):
        final y = f.yOf(price);
        if (y < f.layout.priceTop - 2 || y > f.layout.priceBottom + 2) {
          return;
        }
        line(Offset(0, y), Offset(f.chartWidth, y));
        if (selected) {
          _paintHandle(canvas, Offset(f.chartWidth / 2, y), color);
        }
      case TrendLine(:final a, :final b):
        final pa = Offset(f.xOfTime(a.time), f.yOf(a.price));
        final pb = Offset(f.xOfTime(b.time), f.yOf(b.price));
        line(pa, pb);
        if (selected) {
          _paintHandle(canvas, pa, color);
          _paintHandle(canvas, pb, color);
        }
      case FibRetracement(:final first, :final second, :final levels):
        _paintFib(
          canvas,
          f,
          first,
          second,
          levels,
          color,
          selected,
          width: width,
          joinWidth: fibJoiningWidth(drawing),
        );
      case TextNote():
        _paintNote(canvas, f, drawing, color, selected);
      case VerticalLine():
        // Painted in a pass of its own across every pane (026 research D3).
        break;
    }
  }

  /// Space between a note's box and its text.
  static const double notePadding = 4;

  /// The widest a note's box gets; longer lines wrap.
  static const double noteMaxWidth = 180;

  /// The text of [note] laid out as it is painted: in its colour at its text
  /// size (013 research D4).
  static TextPainter _noteLabel(TextNote note) => labelLayout(
        note.text,
        Color(note.style.color),
        fontSize:
            noteFontSizes[note.style.size.clamp(0, noteFontSizes.length - 1)],
        maxWidth: noteMaxWidth - 2 * notePadding,
      );

  /// The size of [note]'s box as painted (011 research D4); passed to
  /// [ChartFrame.noteSize] so gestures hit the painted box.
  static Size noteBoxSize(TextNote note) {
    final label = _noteLabel(note);
    final size = Size(
      label.width + 2 * notePadding,
      label.height + 2 * notePadding,
    );
    _releaseLabel(label);
    return size;
  }

  /// A text note (011 research D4): a box at [ChartFrame.noteRect] with the
  /// text, a dot at the anchor; a thicker border and a handle when
  /// [selected].
  static void _paintNote(
    Canvas canvas,
    ChartFrame f,
    TextNote note,
    Color color,
    bool selected,
  ) {
    final rect = f.noteRect(note);
    final box = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas
      ..drawRRect(box, Paint()..color = color.withValues(alpha: 0.18))
      ..drawRRect(
        box,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeOf(note, selected).width,
      );
    final label = _noteLabel(note);
    label.paint(canvas, rect.topLeft + const Offset(notePadding, notePadding));
    _releaseLabel(label);
    final anchor = Offset(f.xOfTime(note.at.time), f.yOf(note.at.price));
    if (selected) {
      _paintHandle(canvas, anchor, color);
    } else {
      canvas.drawCircle(anchor, 3, Paint()..color = color);
    }
  }

  /// A Fibonacci retracement (011 research D3): each level between the two
  /// moments with a `<ratio> (<price>)` label kept inside the plot area, a
  /// dashed line joining the points, handles on them when [selected].
  static void _paintFib(
    Canvas canvas,
    ChartFrame f,
    ChartPoint first,
    ChartPoint second,
    List<({double ratio, double price})> levels,
    Color color,
    bool selected, {
    required double width,
    required double joinWidth,
  }) {
    final pf = Offset(f.xOfTime(first.time), f.yOf(first.price));
    final ps = Offset(f.xOfTime(second.time), f.yOf(second.price));
    final left = math.min(pf.dx, ps.dx);
    final right = math.max(pf.dx, ps.dx);
    for (final level in levels) {
      final y = f.yOf(level.price);
      if (y < f.layout.priceTop - 2 || y > f.layout.priceBottom + 2) {
        continue;
      }
      final major = level.ratio == 0 || level.ratio == 0.5 || level.ratio == 1;
      canvas.drawLine(
        Offset(left, y),
        Offset(right, y),
        Paint()
          ..color = major ? color : color.withValues(alpha: 0.7)
          ..strokeWidth = width * (major ? 1.0 : 0.7),
      );
      final label = labelLayout(
        '${formatRatio(level.ratio)} (${formatPrice(level.price)})',
        color,
      );
      final maxX = math.max(2.0, f.chartWidth - label.width - 2);
      label.paint(
        canvas,
        Offset((left + 2).clamp(2.0, maxX), y - label.height - 1),
      );
      _releaseLabel(label);
    }
    _dashedLine(
      canvas,
      pf,
      ps,
      Paint()
        ..color = color.withValues(alpha: 0.6)
        ..strokeWidth = joinWidth,
    );
    if (selected) {
      _paintHandle(canvas, pf, color);
      _paintHandle(canvas, ps, color);
    }
  }

  /// Whether drawing labels are laid out once and reused across frames
  /// (011 research D5); the paint test turns it off to measure the cost
  /// without it.
  @visibleForTesting
  static bool labelCacheEnabled = true;

  static final Map<(String, Color, double, double), TextPainter> _labels = {};

  /// At most this many label layouts are kept; the cache is emptied when
  /// full.
  static const int _labelCacheSize = 2048;

  /// [text] laid out in [color] at [fontSize], wrapped at [maxWidth]; the
  /// same layout for painting and for measuring (011 research D4, D5).
  /// Paint it, then pass it to [_releaseLabel].
  static TextPainter labelLayout(
    String text,
    Color color, {
    double fontSize = 10,
    double maxWidth = double.infinity,
  }) {
    final key = (text, color, fontSize, maxWidth);
    if (labelCacheEnabled) {
      if (_labels[key] case final cached?) {
        return cached;
      }
    }
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    if (labelCacheEnabled) {
      if (_labels.length >= _labelCacheSize) {
        for (final old in _labels.values) {
          old.dispose();
        }
        _labels.clear();
      }
      _labels[key] = painter;
    }
    return painter;
  }

  /// Frees [label] when it is not kept in the cache.
  static void _releaseLabel(TextPainter label) {
    if (!labelCacheEnabled) {
      label.dispose();
    }
  }

  /// A dashed line from [from] to [to]: 6 px dashes with 4 px gaps.
  static void _dashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    final delta = to - from;
    final length = delta.distance;
    if (length == 0) {
      return;
    }
    final unit = delta / length;
    for (var s = 0.0; s < length; s += 10) {
      final e = math.min(s + 6, length);
      canvas.drawLine(from + unit * s, from + unit * e, paint);
    }
  }

  /// A round handle at [centre] of a selected drawing.
  static void _paintHandle(Canvas canvas, Offset centre, Color color) {
    canvas
      ..drawCircle(centre, 5, Paint()..color = color)
      ..drawCircle(centre, 3, Paint()..color = const Color(0xFFFFFFFF));
  }

  /// The alert mark next to a price label at [y]: filled while waiting,
  /// hollow when triggered or off.
  static void _paintAlertMark(Canvas canvas, double x, double y, Alert alert) {
    final waiting = alert.state == AlertState.waiting;
    canvas.drawCircle(
      Offset(x, y),
      3.5,
      Paint()
        ..color = waiting ? alertColor : const Color(0xFFFFFFFF)
        ..style = waiting ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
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
      case MvrvPane(:final values):
        return mvrvAxisRange([
          for (var i = f.first; i <= f.last && i < values.length; i++)
            values[i],
        ]);
      case StablecoinPane(:final values, :final form):
        return stablecoinAxisRange(values, form, f.first, f.last);
      case HoldersPane(:final values):
        // Without visible values the pane stays empty; any range will do.
        return holderAxisRange(values, f.first, f.last) ?? (0, 1);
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
      // The extremes and zero; an extreme at zero is labelled once.
      MvrvPane() => [
          for (final v in {
            _unpadded(lo, hi).$2,
            0.0,
            _unpadded(lo, hi).$1,
          })
            if (v == 0 || v.abs() >= 0.005) (v, v.toStringAsFixed(2)),
        ],
      // The stacked extremes and zero, in the short volume form; an
      // extreme at zero is labelled once.
      StablecoinPane() => [
          for (final v in {
            _unpadded(lo, hi).$2,
            0.0,
            _unpadded(lo, hi).$1,
          })
            if (v == 0 || v.abs() >= 1) (v, formatSignedVolume(v)),
        ],
      // The top and bottom of the visible lines, in coins; none without
      // visible values.
      HoldersPane(:final values) =>
        holderAxisRange(values, f.first, f.last) == null
            ? const []
            : [
                for (final v in [_unpadded(lo, hi).$2, _unpadded(lo, hi).$1])
                  (v, formatVolume(v)),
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

  /// Zones where they fall inside the pane (below 0; above 7 for Bitcoin),
  /// the zero line, then the Z-Score line with breaks at missing days.
  void _paintMvrv(Canvas canvas, _PaneFrame f, MvrvPane pane) {
    final yOf = _yMapper(f, pane);
    final lowerY = yOf(MvrvConfig.lowerZone).clamp(f.innerTop, f.bottom);
    if (lowerY < f.bottom) {
      canvas.drawRect(
        Rect.fromLTRB(0, lowerY, f.chartW, f.bottom),
        Paint()..color = bull.withValues(alpha: 0.10),
      );
    }
    if (pane.upperZone) {
      final upperY = yOf(MvrvConfig.upperZone).clamp(f.innerTop, f.bottom);
      if (upperY > f.innerTop) {
        canvas.drawRect(
          Rect.fromLTRB(0, f.innerTop, f.chartW, upperY),
          Paint()..color = bear.withValues(alpha: 0.10),
        );
      }
    }
    _drawZeroLine(canvas, f, yOf(0));
    _strokeSeries(
      canvas,
      f,
      pane.values,
      const Color(MvrvConfig.color),
      yOf,
      strokeWidth: 1.5,
    );
  }

  /// The zero line, then the stacked bars of every visible candle, one path
  /// per coin so a frame stays cheap with 1 000 candles (024 research D7,
  /// SC-003).
  void _paintStablecoins(Canvas canvas, _PaneFrame f, StablecoinPane pane) {
    final yOf = _yMapper(f, pane);
    _drawZeroLine(canvas, f, yOf(0));
    final paths = {for (final coin in Stablecoin.values) coin: Path()};
    for (var i = f.first; i <= f.last; i++) {
      final x = f.xOf(i);
      for (final bar in stablecoinBars(pane.values, pane.form, i)) {
        final a = yOf(bar.from);
        final b = yOf(bar.to);
        paths[bar.coin]!.addRect(Rect.fromLTRB(
          x - f.barW / 2,
          math.min(a, b),
          x + f.barW / 2,
          math.max(math.max(a, b), math.min(a, b) + 0.5),
        ));
      }
    }
    for (final MapEntry(key: coin, value: path) in paths.entries) {
      canvas.drawPath(path, Paint()..color = Color(coin.color));
    }
  }

  /// One line per group of the form in the group's colour, broken at
  /// candles without values (029 research D6, A3).
  void _paintHolders(Canvas canvas, _PaneFrame f, HoldersPane pane) {
    if (pane.status != HoldersPaneStatus.ready) {
      return;
    }
    final yOf = _yMapper(f, pane);
    final groups = pane.form.groups;
    for (var k = 0; k < groups.length; k++) {
      _strokeSeries(
        canvas,
        f,
        [
          for (final day in pane.values)
            day != null && k < day.length ? day[k] : null,
        ],
        Color(groups[k].color),
        yOf,
        strokeWidth: 1.5,
      );
    }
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
        oldDelegate.gridColor != gridColor ||
        oldDelegate.drawings != drawings ||
        oldDelegate.selectedDrawingId != selectedDrawingId ||
        oldDelegate.preview != preview ||
        oldDelegate.interval != interval ||
        oldDelegate.priceRange != priceRange ||
        oldDelegate.moonPhases != moonPhases ||
        oldDelegate.showDateLines != showDateLines ||
        !listEquals(oldDelegate.subShares, subShares) ||
        oldDelegate.activeBorder != activeBorder ||
        oldDelegate.accentColor != accentColor;
  }
}

/// Vertical layout of the price pane and the sub-panes inside the plot area
/// (everything above the time axis). Sub-panes keep their list order; the
/// price pane is inserted after the first [pricePaneIndex] of them.
class PaneLayout {
  /// [subShares] gives each sub-pane's share of [plotHeight] (028); null, or
  /// a list of another length, gives every sub-pane [defaultSubShare], the
  /// layout from before 028. The price pane takes the rest.
  PaneLayout({
    required this.plotHeight,
    required this.subPaneCount,
    required int pricePaneIndex,
    List<double>? subShares,
  })  : pricePaneIndex = pricePaneIndex.clamp(0, subPaneCount).toInt(),
        subShares = subShares != null && subShares.length == subPaneCount
            ? List.unmodifiable(subShares)
            : List.filled(subPaneCount, defaultSubShare(subPaneCount));

  /// Half the height of the area around a separator where a press resizes
  /// the panes next to it (028 research D6).
  static const double borderZone = 12;

  final double plotHeight;
  final int subPaneCount;
  final int pricePaneIndex;

  /// The share of [plotHeight] of each sub-pane, in list order.
  final List<double> subShares;

  late final double priceHeight =
      plotHeight * (1 - subShares.fold(0.0, (a, b) => a + b));

  /// Height of sub-pane [k] (index into the sub-pane list).
  double subPaneHeight(int k) => plotHeight * subShares[k];

  /// Tops of the sub-panes in list order.
  late final List<double> _subTops = () {
    final tops = <double>[];
    var y = 0.0;
    for (var k = 0; k < subPaneCount; k++) {
      if (k == pricePaneIndex) {
        y += priceHeight;
      }
      tops.add(y);
      y += subPaneHeight(k);
    }
    return tops;
  }();

  late final double priceTop = () {
    var y = 0.0;
    for (var k = 0; k < pricePaneIndex; k++) {
      y += subPaneHeight(k);
    }
    return y;
  }();

  double get priceBottom => priceTop + priceHeight;

  /// Top edge of sub-pane [k] (index into the sub-pane list).
  double subPaneTop(int k) => _subTops[k];

  /// The index into [separators] of the separator whose zone ([borderZone]
  /// above and below it) holds [y], or null. For an index in [upperOnly],
  /// only the zone above counts (research D12: the pane below shows a legend
  /// that takes taps).
  int? borderAt(double y, {Set<int> upperOnly = const {}}) {
    final borders = separators;
    for (var i = 0; i < borders.length; i++) {
      final b = borders[i];
      final below = upperOnly.contains(i) ? 0.0 : borderZone;
      if (y >= b - borderZone && y <= b + below) {
        return i;
      }
    }
    return null;
  }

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
