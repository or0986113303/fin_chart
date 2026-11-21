import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../indicators/volume_delta.dart';
import '../l10n/app_strings.dart';
import '../models/bollinger_config.dart';
import '../models/indicator_config.dart';
import '../models/macd_config.dart';
import '../models/pane_order.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';
import '../state/app_state.dart';

/// Indicator panel: moving averages and Bollinger Bands on the price chart,
/// plus the volume, delta, CVD, RSI and MACD sub-charts.
class IndicatorSheet extends StatefulWidget {
  const IndicatorSheet({super.key, required this.state});

  final AppState state;

  @override
  State<IndicatorSheet> createState() => _IndicatorSheetState();
}

/// Why adding a moving average was rejected.
enum _MaError { invalidPeriod, duplicate }

/// Validation errors are stored as values and turned into text in `build`,
/// so they always appear in the current language.
class _IndicatorSheetState extends State<IndicatorSheet> {
  final TextEditingController _period = TextEditingController();
  MaType _type = MaType.sma;
  int _color = IndicatorConfig.palette.first;
  _MaError? _maError;

  late final TextEditingController _macdFast =
      TextEditingController(text: '${widget.state.macd.fast}');
  late final TextEditingController _macdSlow =
      TextEditingController(text: '${widget.state.macd.slow}');
  late final TextEditingController _macdSignal =
      TextEditingController(text: '${widget.state.macd.signal}');
  bool _macdInvalid = false;

  late final TextEditingController _volumeMa =
      TextEditingController(text: '${widget.state.volume.maPeriod}');
  bool _volumeInvalid = false;

  late final TextEditingController _rsiPeriod =
      TextEditingController(text: '${widget.state.rsi.period}');
  bool _rsiInvalid = false;

  late final TextEditingController _bbPeriod =
      TextEditingController(text: '${widget.state.bollinger.period}');
  late final TextEditingController _bbMultiplier = TextEditingController(
    text: BollingerConfig.formatMultiplier(widget.state.bollinger.multiplier),
  );
  bool _bbInvalid = false;

  @override
  void dispose() {
    _period.dispose();
    _bbPeriod.dispose();
    _bbMultiplier.dispose();
    _volumeMa.dispose();
    _rsiPeriod.dispose();
    _macdFast.dispose();
    _macdSlow.dispose();
    _macdSignal.dispose();
    super.dispose();
  }

  Future<void> _applyMacd() async {
    final fast = int.tryParse(_macdFast.text.trim());
    final slow = int.tryParse(_macdSlow.text.trim());
    final signal = int.tryParse(_macdSignal.text.trim());
    final ok = fast != null &&
        slow != null &&
        signal != null &&
        await widget.state.setMacd(
          widget.state.macd.copyWith(fast: fast, slow: slow, signal: signal),
        );
    if (!mounted) {
      return;
    }
    setState(() => _macdInvalid = !ok);
  }

  Future<void> _applyVolume() async {
    final period = int.tryParse(_volumeMa.text.trim());
    final ok = period != null &&
        await widget.state.setVolume(
          widget.state.volume.copyWith(maPeriod: period),
        );
    if (!mounted) {
      return;
    }
    setState(() => _volumeInvalid = !ok);
  }

  Future<void> _applyBollinger() async {
    final period = int.tryParse(_bbPeriod.text.trim());
    final multiplier = double.tryParse(_bbMultiplier.text.trim());
    final ok = period != null &&
        multiplier != null &&
        await widget.state.setBollinger(
          widget.state.bollinger.copyWith(
            period: period,
            multiplier: multiplier,
          ),
        );
    if (!mounted) {
      return;
    }
    setState(() => _bbInvalid = !ok);
  }

  Future<void> _applyRsi() async {
    final period = int.tryParse(_rsiPeriod.text.trim());
    final ok = period != null &&
        await widget.state.setRsi(widget.state.rsi.copyWith(period: period));
    if (!mounted) {
      return;
    }
    setState(() => _rsiInvalid = !ok);
  }

  /// Title row with an on/off switch for one sub-chart.
  Widget _subChartHeader(
    String title,
    Key switchKey,
    bool enabled,
    ValueChanged<bool> onChanged,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        Switch(key: switchKey, value: enabled, onChanged: onChanged),
      ],
    );
  }

  /// Secondary explanatory text.
  Widget _hint(String text) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  /// Whether [pane] is currently drawn on the chart.
  bool _paneShown(ChartPane pane) {
    final state = widget.state;
    return switch (pane) {
      ChartPane.price => true,
      ChartPane.volume => state.volume.enabled,
      ChartPane.delta => state.delta.enabled || state.cvd.enabled,
      ChartPane.rsi => state.rsi.enabled,
      ChartPane.macd => state.macd.enabled,
    };
  }

  /// One row per pane in the current order, with move up / down buttons.
  List<Widget> _paneOrderRows(AppStrings strings) {
    final order = widget.state.paneOrder;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return [
      for (var i = 0; i < order.length; i++)
        Row(
          key: ValueKey('pane-row-${order[i].name}'),
          children: [
            Expanded(
              child: Text(
                _paneShown(order[i])
                    ? strings.paneName(order[i])
                    : strings.paneOff(strings.paneName(order[i])),
                style: _paneShown(order[i]) ? null : TextStyle(color: muted),
              ),
            ),
            IconButton(
              key: ValueKey('pane-up-${order[i].name}'),
              tooltip: strings.moveUp,
              icon: const Icon(Icons.arrow_upward),
              onPressed:
                  i == 0 ? null : () => widget.state.movePaneBy(order[i], -1),
            ),
            IconButton(
              key: ValueKey('pane-down-${order[i].name}'),
              tooltip: strings.moveDown,
              icon: const Icon(Icons.arrow_downward),
              onPressed: i == order.length - 1
                  ? null
                  : () => widget.state.movePaneBy(order[i], 1),
            ),
          ],
        ),
    ];
  }

  /// A labelled switch with one line of explanation, inside a section.
  Widget _switchRow(
    String title,
    String hint,
    Key switchKey,
    bool enabled,
    ValueChanged<bool> onChanged,
  ) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title),
              Text(
                hint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Switch(key: switchKey, value: enabled, onChanged: onChanged),
      ],
    );
  }

  /// A single period field with an apply button.
  Widget _periodRow({
    required String label,
    required String applyLabel,
    required TextEditingController controller,
    required Key fieldKey,
    required Key applyKey,
    required String? error,
    required VoidCallback onApply,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: label, errorText: error),
            onSubmitted: (_) => onApply(),
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton(
            key: applyKey,
            onPressed: onApply,
            child: Text(applyLabel),
          ),
        ),
      ],
    );
  }

  Widget _macdField(String label, TextEditingController controller, Key key) {
    return Expanded(
      child: TextField(
        key: key,
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label),
        onSubmitted: (_) => _applyMacd(),
      ),
    );
  }

  Future<void> _add() async {
    final period = int.tryParse(_period.text.trim());
    if (period == null ||
        period < IndicatorConfig.minPeriod ||
        period > IndicatorConfig.maxPeriod) {
      setState(() => _maError = _MaError.invalidPeriod);
      return;
    }
    final added = await widget.state.addIndicator(
      IndicatorConfig(type: _type, period: period, colorValue: _color),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _maError = added ? null : _MaError.duplicate;
      if (added) {
        _period.clear();
      }
    });
  }

  String? _maErrorText(AppStrings strings) => switch (_maError) {
        null => null,
        _MaError.invalidPeriod => strings.maPeriodError(
            IndicatorConfig.minPeriod,
            IndicatorConfig.maxPeriod,
          ),
        _MaError.duplicate => strings.maDuplicate,
      };

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final bbError = _bbInvalid
        ? strings.bollingerError(
            BollingerConfig.minPeriod,
            BollingerConfig.maxPeriod,
            BollingerConfig.formatMultiplier(BollingerConfig.minMultiplier),
            BollingerConfig.formatMultiplier(BollingerConfig.maxMultiplier),
          )
        : null;
    final macdError = _macdInvalid
        ? strings.macdError(MacdConfig.minPeriod, MacdConfig.maxPeriod)
        : null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (context, _) {
            final indicators = widget.state.indicators;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.maSectionTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (indicators.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(strings.noIndicators),
                  ),
                for (final indicator in indicators)
                  Row(
                    children: [
                      _ColorDot(color: Color(indicator.colorValue)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(indicator.label)),
                      IconButton(
                        key: ValueKey('remove-indicator-${indicator.id}'),
                        tooltip: strings.remove,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            widget.state.removeIndicator(indicator.id),
                      ),
                    ],
                  ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('period-field'),
                        controller: _period,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          labelText: strings.maPeriodLabel,
                          errorText: _maErrorText(strings),
                        ),
                        onSubmitted: (_) => _add(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    DropdownButton<MaType>(
                      value: _type,
                      items: const [
                        DropdownMenuItem(value: MaType.sma, child: Text('MA')),
                        DropdownMenuItem(value: MaType.ema, child: Text('EMA')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _type = value);
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final color in IndicatorConfig.palette)
                      GestureDetector(
                        onTap: () => setState(() => _color = color),
                        child: _ColorDot(
                          color: Color(color),
                          selected: color == _color,
                          size: 28,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('add-indicator'),
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                    label: Text(strings.addMovingAverage),
                  ),
                ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.bollingerTitle,
                  const Key('bollinger-switch'),
                  widget.state.bollinger.enabled,
                  (value) => widget.state.setBollinger(
                    widget.state.bollinger.copyWith(enabled: value),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('bollinger-period-field'),
                        controller: _bbPeriod,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(labelText: strings.period),
                        onSubmitted: (_) => _applyBollinger(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const Key('bollinger-multiplier-field'),
                        controller: _bbMultiplier,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        decoration: InputDecoration(
                          labelText: strings.bollingerMultiplier,
                        ),
                        onSubmitted: (_) => _applyBollinger(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: OutlinedButton(
                        key: const Key('bollinger-apply'),
                        onPressed: _applyBollinger,
                        child: Text(strings.apply),
                      ),
                    ),
                  ],
                ),
                if (bbError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      bbError,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.volumeTitle,
                  const Key('volume-switch'),
                  widget.state.volume.enabled,
                  (value) => widget.state.setVolume(
                    widget.state.volume.copyWith(enabled: value),
                  ),
                ),
                _periodRow(
                  label: strings.volumeMaPeriod,
                  applyLabel: strings.apply,
                  controller: _volumeMa,
                  fieldKey: const Key('volume-ma-field'),
                  applyKey: const Key('volume-apply'),
                  error: _volumeInvalid
                      ? strings.periodRangeError(
                          VolumeConfig.minPeriod,
                          VolumeConfig.maxPeriod,
                        )
                      : null,
                  onApply: _applyVolume,
                ),
                const Divider(height: 32),
                Text(
                  strings.deltaSectionTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _switchRow(
                  strings.deltaHistogram,
                  strings.deltaHistogramHint,
                  const Key('delta-switch'),
                  widget.state.delta.enabled,
                  (value) => widget.state.setDelta(
                    widget.state.delta.copyWith(enabled: value),
                  ),
                ),
                _switchRow(
                  strings.cvdLine,
                  strings.cvdLineHint,
                  const Key('cvd-switch'),
                  widget.state.cvd.enabled,
                  (value) => widget.state.setCvd(
                    widget.state.cvd.copyWith(enabled: value),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<CvdReset>(
                  key: const Key('cvd-reset'),
                  segments: [
                    ButtonSegment(
                      value: CvdReset.none,
                      label: Text(
                        strings.cvdResetNone,
                        key: const Key('cvd-reset-none'),
                      ),
                    ),
                    ButtonSegment(
                      value: CvdReset.daily,
                      label: Text(
                        strings.cvdResetDaily,
                        key: const Key('cvd-reset-daily'),
                      ),
                    ),
                    ButtonSegment(
                      value: CvdReset.weekly,
                      label: Text(
                        strings.cvdResetWeekly,
                        key: const Key('cvd-reset-weekly'),
                      ),
                    ),
                  ],
                  selected: {widget.state.cvd.reset},
                  onSelectionChanged: (selection) => widget.state.setCvd(
                    widget.state.cvd.copyWith(reset: selection.single),
                  ),
                ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.rsiTitle,
                  const Key('rsi-switch'),
                  widget.state.rsi.enabled,
                  (value) => widget.state.setRsi(
                    widget.state.rsi.copyWith(enabled: value),
                  ),
                ),
                _periodRow(
                  label: strings.rsiPeriod,
                  applyLabel: strings.apply,
                  controller: _rsiPeriod,
                  fieldKey: const Key('rsi-period-field'),
                  applyKey: const Key('rsi-apply'),
                  error: _rsiInvalid
                      ? strings.periodRangeError(
                          RsiConfig.minPeriod,
                          RsiConfig.maxPeriod,
                        )
                      : null,
                  onApply: _applyRsi,
                ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.macdTitle,
                  const Key('macd-switch'),
                  widget.state.macd.enabled,
                  (value) => widget.state.setMacd(
                    widget.state.macd.copyWith(enabled: value),
                  ),
                ),
                Row(
                  children: [
                    _macdField(
                      strings.macdFast,
                      _macdFast,
                      const Key('macd-fast'),
                    ),
                    const SizedBox(width: 12),
                    _macdField(
                      strings.macdSlow,
                      _macdSlow,
                      const Key('macd-slow'),
                    ),
                    const SizedBox(width: 12),
                    _macdField(
                      strings.macdSignal,
                      _macdSignal,
                      const Key('macd-signal'),
                    ),
                  ],
                ),
                if (macdError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      macdError,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton(
                    key: const Key('macd-apply'),
                    onPressed: _applyMacd,
                    child: Text(strings.applyMacd),
                  ),
                ),
                const Divider(height: 32),
                Text(
                  strings.paneOrderTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _hint(strings.paneOrderHint),
                const SizedBox(height: 4),
                ..._paneOrderRows(strings),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, this.selected = false, this.size = 16});

  final Color color;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 3,
        ),
      ),
    );
  }
}
