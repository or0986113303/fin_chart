import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../indicators/volume_delta.dart';
import '../l10n/app_strings.dart';
import '../models/bollinger_config.dart';
import '../models/holder_supply.dart';
import '../models/holder_supply_config.dart';
import '../models/indicator_config.dart';
import '../models/indicator_setup.dart';
import '../models/macd_config.dart';
import '../models/pane_order.dart';
import '../models/rsi_config.dart';
import '../models/stablecoin_config.dart';
import '../models/volume_config.dart';
import '../state/app_state.dart';
import '../state/mvrv_feed.dart';

/// Indicator panel of one symbol: moving averages and Bollinger Bands on the
/// price chart, plus the volume, delta, CVD, RSI and MACD sub-charts.
class IndicatorSheet extends StatefulWidget {
  const IndicatorSheet({
    super.key,
    required this.state,
    required this.symbol,
    this.onReset,
    this.mvrv,
  });

  final AppState state;

  /// Decides whether the MVRV Z switch is offered for [symbol]; null means
  /// no on-chain source (the switch stays as it is).
  final MvrvFeed? mvrv;

  /// The symbol whose setup is shown and changed.
  final String symbol;

  /// Called after a confirmed reset of [symbol], before the sheet closes.
  final VoidCallback? onReset;

  /// The setup of [symbol].
  IndicatorSetup get setup => state.setupFor(symbol);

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
      TextEditingController(text: '${widget.setup.macd.fast}');
  late final TextEditingController _macdSlow =
      TextEditingController(text: '${widget.setup.macd.slow}');
  late final TextEditingController _macdSignal =
      TextEditingController(text: '${widget.setup.macd.signal}');
  bool _macdInvalid = false;

  late final TextEditingController _volumeMa =
      TextEditingController(text: '${widget.setup.volume.maPeriod}');
  bool _volumeInvalid = false;

  late final TextEditingController _rsiPeriod =
      TextEditingController(text: '${widget.setup.rsi.period}');
  bool _rsiInvalid = false;

  late final TextEditingController _bbPeriod =
      TextEditingController(text: '${widget.setup.bollinger.period}');
  late final TextEditingController _bbMultiplier = TextEditingController(
    text: BollingerConfig.formatMultiplier(widget.setup.bollinger.multiplier),
  );
  bool _bbInvalid = false;

  @override
  void initState() {
    super.initState();
    // Decides whether the MVRV Z switch is offered; never awaited (research
    // D3: once per run, a failure again after an hour).
    widget.mvrv?.ensureCatalog().ignore();
  }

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
          widget.symbol,
          widget.setup.macd.copyWith(fast: fast, slow: slow, signal: signal),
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
          widget.symbol,
          widget.setup.volume.copyWith(maPeriod: period),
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
          widget.symbol,
          widget.setup.bollinger.copyWith(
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
        await widget.state.setRsi(
          widget.symbol,
          widget.setup.rsi.copyWith(period: period),
        );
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
    ValueChanged<bool>? onChanged, {
    String? reason,
  }) {
    final heading = Text(title, style: Theme.of(context).textTheme.titleMedium);
    return Row(
      children: [
        Expanded(
          child: reason == null
              ? heading
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading, _hint(reason)],
                ),
        ),
        // A null onChanged shows the switch disabled.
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

  /// The holder switch and, while on, its form buttons (029 P1-P3): off and
  /// disabled for a coin other than BTC and ETH; on ETH the balance form is
  /// disabled with a note, and the holding time is shown selected.
  List<Widget> _holderRows(AppStrings strings) {
    final config = widget.setup.holders;
    final coin = HolderCoin.fromAsset(mvrvAssetOf(widget.symbol));
    void set(HolderSupplyConfig next) =>
        widget.state.setHolders(widget.symbol, next).ignore();
    return [
      _subChartHeader(
        strings.holdersTitle,
        const Key('holders-switch'),
        coin != null && config.enabled,
        coin == null ? null : (value) => set(config.copyWith(enabled: value)),
        reason: coin == null ? strings.holdersUnsupported : strings.holdersHint,
      ),
      if (coin != null && config.enabled) ...[
        const SizedBox(height: 8),
        SegmentedButton<HolderForm>(
          key: const Key('holders-form'),
          segments: [
            ButtonSegment(
              value: HolderForm.holdingTime,
              label: Text(
                strings.holdersFormTime,
                key: const Key('holders-form-time'),
              ),
            ),
            ButtonSegment(
              value: HolderForm.holdingAmount,
              enabled: coin.supports(HolderForm.holdingAmount),
              label: Text(
                strings.holdersFormAmount,
                key: const Key('holders-form-amount'),
              ),
            ),
          ],
          selected: {
            coin.supports(config.form) ? config.form : HolderForm.holdingTime,
          },
          onSelectionChanged: (selection) =>
              set(config.copyWith(form: selection.single)),
        ),
        if (!coin.supports(HolderForm.holdingAmount)) ...[
          const SizedBox(height: 4),
          _hint(strings.holdersBtcOnly),
        ],
      ],
    ];
  }

  /// Whether [pane] is currently drawn on the chart.
  bool _paneShown(ChartPane pane) {
    final setup = widget.setup;
    return switch (pane) {
      ChartPane.price => true,
      ChartPane.volume => setup.volume.enabled,
      ChartPane.delta => setup.delta.enabled || setup.cvd.enabled,
      ChartPane.rsi => setup.rsi.enabled,
      ChartPane.macd => setup.macd.enabled,
      ChartPane.mvrv => setup.mvrv.enabled,
      ChartPane.stablecoins => setup.stablecoins.enabled,
      ChartPane.holders => setup.holders.enabled,
    };
  }

  /// One row per pane in the current order, with move up / down buttons.
  List<Widget> _paneOrderRows(AppStrings strings) {
    final order = widget.setup.paneOrder;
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
              onPressed: i == 0
                  ? null
                  : () => widget.state.movePaneBy(widget.symbol, order[i], -1),
            ),
            IconButton(
              key: ValueKey('pane-down-${order[i].name}'),
              tooltip: strings.moveDown,
              icon: const Icon(Icons.arrow_downward),
              onPressed: i == order.length - 1
                  ? null
                  : () => widget.state.movePaneBy(widget.symbol, order[i], 1),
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
      widget.symbol,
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

  /// Asks for confirmation; true only when the confirm button was tapped.
  Future<bool> _confirm({
    required String title,
    required String message,
    required String keyPrefix,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final strings = AppStrings.of(context);
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              key: Key('cancel-$keyPrefix'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.cancel),
            ),
            TextButton(
              key: Key('confirm-$keyPrefix'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.confirm),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  /// Resets the symbol after confirmation, then closes the sheet.
  Future<void> _reset(AppStrings strings) async {
    final confirmed = await _confirm(
      title: strings.resetChart,
      message: strings.resetChartMessage(widget.symbol),
      keyPrefix: 'reset',
    );
    if (!confirmed || !mounted) {
      return;
    }
    await widget.state.resetSymbol(widget.symbol);
    if (!mounted) {
      return;
    }
    widget.onReset?.call();
    Navigator.of(context).pop();
  }

  /// Makes the symbol's setup the default after confirmation; the sheet
  /// stays open.
  Future<void> _makeDefault(AppStrings strings) async {
    final confirmed = await _confirm(
      title: strings.makeDefault,
      message: strings.makeDefaultMessage(widget.symbol),
      keyPrefix: 'make-default',
    );
    if (!confirmed || !mounted) {
      return;
    }
    await widget.state.makeDefault(widget.symbol);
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
          // The feed too: the catalog may arrive while the sheet is open.
          listenable: Listenable.merge([widget.state, widget.mvrv]),
          builder: (context, _) {
            final indicators = widget.setup.indicators;
            final mvrvUnsupported =
                widget.mvrv?.support(widget.symbol) == MvrvSupport.unsupported;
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
                        onPressed: () => widget.state
                            .removeIndicator(widget.symbol, indicator.id),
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
                  widget.setup.bollinger.enabled,
                  (value) => widget.state.setBollinger(
                    widget.symbol,
                    widget.setup.bollinger.copyWith(enabled: value),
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
                // Moon phase marks (023): one app-wide switch, not part of
                // this symbol's setup.
                _subChartHeader(
                  strings.moonPhasesTitle,
                  const Key('moon-switch'),
                  widget.state.moonPhases,
                  (value) => widget.state.setMoonPhases(value),
                  reason: strings.moonPhasesHint,
                ),
                // Date lines (025): the second app-wide switch, right after
                // the moon phases.
                _subChartHeader(
                  strings.dateLinesTitle,
                  const Key('date-lines-switch'),
                  widget.state.dateLines,
                  (value) => widget.state.setDateLines(value),
                  reason: strings.dateLinesHint,
                ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.volumeTitle,
                  const Key('volume-switch'),
                  widget.setup.volume.enabled,
                  (value) => widget.state.setVolume(
                    widget.symbol,
                    widget.setup.volume.copyWith(enabled: value),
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
                  widget.setup.delta.enabled,
                  (value) => widget.state.setDelta(
                    widget.symbol,
                    widget.setup.delta.copyWith(enabled: value),
                  ),
                ),
                _switchRow(
                  strings.cvdLine,
                  strings.cvdLineHint,
                  const Key('cvd-switch'),
                  widget.setup.cvd.enabled,
                  (value) => widget.state.setCvd(
                    widget.symbol,
                    widget.setup.cvd.copyWith(enabled: value),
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
                  selected: {widget.setup.cvd.reset},
                  onSelectionChanged: (selection) => widget.state.setCvd(
                    widget.symbol,
                    widget.setup.cvd.copyWith(reset: selection.single),
                  ),
                ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.rsiTitle,
                  const Key('rsi-switch'),
                  widget.setup.rsi.enabled,
                  (value) => widget.state.setRsi(
                    widget.symbol,
                    widget.setup.rsi.copyWith(enabled: value),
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
                  widget.setup.macd.enabled,
                  (value) => widget.state.setMacd(
                    widget.symbol,
                    widget.setup.macd.copyWith(enabled: value),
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
                _subChartHeader(
                  widget.setup.mvrv.label,
                  const Key('mvrv-switch'),
                  widget.setup.mvrv.enabled,
                  mvrvUnsupported
                      ? null
                      : (value) => widget.state.setMvrv(
                            widget.symbol,
                            widget.setup.mvrv.copyWith(enabled: value),
                          ),
                  reason: mvrvUnsupported ? strings.mvrvUnsupported : null,
                ),
                const Divider(height: 32),
                _subChartHeader(
                  strings.stablecoinTitle,
                  const Key('stablecoin-switch'),
                  widget.setup.stablecoins.enabled,
                  (value) => widget.state.setStablecoins(
                    widget.symbol,
                    widget.setup.stablecoins.copyWith(enabled: value),
                  ),
                  reason: strings.stablecoinHint,
                ),
                if (widget.setup.stablecoins.enabled) ...[
                  const SizedBox(height: 8),
                  SegmentedButton<StablecoinForm>(
                    key: const Key('stablecoin-form'),
                    segments: [
                      ButtonSegment(
                        value: StablecoinForm.issuedRedeemed,
                        label: Text(
                          strings.stablecoinFormIssuedRedeemed,
                          key: const Key('stablecoin-form-issued-redeemed'),
                        ),
                      ),
                      ButtonSegment(
                        value: StablecoinForm.net,
                        label: Text(
                          strings.stablecoinFormNet,
                          key: const Key('stablecoin-form-net'),
                        ),
                      ),
                    ],
                    selected: {widget.setup.stablecoins.form},
                    onSelectionChanged: (selection) =>
                        widget.state.setStablecoins(
                      widget.symbol,
                      widget.setup.stablecoins.copyWith(form: selection.single),
                    ),
                  ),
                ],
                const Divider(height: 32),
                ..._holderRows(strings),
                const Divider(height: 32),
                Text(
                  strings.paneOrderTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _hint(strings.paneOrderHint),
                const SizedBox(height: 4),
                ..._paneOrderRows(strings),
                const Divider(height: 32),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      key: const Key('reset-symbol'),
                      onPressed: () => _reset(strings),
                      child: Text(strings.resetChart),
                    ),
                    TextButton(
                      key: const Key('make-default'),
                      onPressed: () => _makeDefault(strings),
                      child: Text(strings.makeDefault),
                    ),
                  ],
                ),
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
