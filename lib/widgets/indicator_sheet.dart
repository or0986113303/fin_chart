import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/bollinger_config.dart';
import '../models/indicator_config.dart';
import '../models/macd_config.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';
import '../state/app_state.dart';

/// Indicator panel: moving averages and Bollinger Bands on the price chart,
/// plus the volume, RSI and MACD sub-charts.
class IndicatorSheet extends StatefulWidget {
  const IndicatorSheet({super.key, required this.state});

  final AppState state;

  @override
  State<IndicatorSheet> createState() => _IndicatorSheetState();
}

class _IndicatorSheetState extends State<IndicatorSheet> {
  final TextEditingController _period = TextEditingController();
  MaType _type = MaType.sma;
  int _color = IndicatorConfig.palette.first;
  String? _error;

  late final TextEditingController _macdFast =
      TextEditingController(text: '${widget.state.macd.fast}');
  late final TextEditingController _macdSlow =
      TextEditingController(text: '${widget.state.macd.slow}');
  late final TextEditingController _macdSignal =
      TextEditingController(text: '${widget.state.macd.signal}');
  String? _macdError;

  late final TextEditingController _volumeMa =
      TextEditingController(text: '${widget.state.volume.maPeriod}');
  String? _volumeError;

  late final TextEditingController _rsiPeriod =
      TextEditingController(text: '${widget.state.rsi.period}');
  String? _rsiError;

  late final TextEditingController _bbPeriod =
      TextEditingController(text: '${widget.state.bollinger.period}');
  late final TextEditingController _bbMultiplier = TextEditingController(
    text: BollingerConfig.formatMultiplier(widget.state.bollinger.multiplier),
  );
  String? _bbError;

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
    setState(() {
      _macdError = ok
          ? null
          : '週期需為 ${MacdConfig.minPeriod}–${MacdConfig.maxPeriod}，'
              '且快線小於慢線';
    });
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
    setState(() {
      _volumeError = ok
          ? null
          : '週期需為 ${VolumeConfig.minPeriod}–${VolumeConfig.maxPeriod}';
    });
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
    setState(() {
      _bbError = ok
          ? null
          : '週期需為 ${BollingerConfig.minPeriod}–${BollingerConfig.maxPeriod}，'
              '倍數需為 ${BollingerConfig.formatMultiplier(BollingerConfig.minMultiplier)}–'
              '${BollingerConfig.formatMultiplier(BollingerConfig.maxMultiplier)}';
    });
  }

  Future<void> _applyRsi() async {
    final period = int.tryParse(_rsiPeriod.text.trim());
    final ok = period != null &&
        await widget.state.setRsi(widget.state.rsi.copyWith(period: period));
    if (!mounted) {
      return;
    }
    setState(() {
      _rsiError =
          ok ? null : '週期需為 ${RsiConfig.minPeriod}–${RsiConfig.maxPeriod}';
    });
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

  /// A single period field with an apply button.
  Widget _periodRow({
    required String label,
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
            child: const Text('套用'),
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
      setState(() {
        _error = '週期需為 ${IndicatorConfig.minPeriod}–'
            '${IndicatorConfig.maxPeriod} 的整數';
      });
      return;
    }
    final added = await widget.state.addIndicator(
      IndicatorConfig(type: _type, period: period, colorValue: _color),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _error = added ? null : '相同的均線已存在';
      if (added) {
        _period.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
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
                Text('均線指標', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (indicators.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('尚未加入任何指標'),
                  ),
                for (final indicator in indicators)
                  Row(
                    children: [
                      _ColorDot(color: Color(indicator.colorValue)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(indicator.label)),
                      IconButton(
                        key: ValueKey('remove-indicator-${indicator.id}'),
                        tooltip: '移除',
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
                          labelText: '週期（例如 50、100、200）',
                          errorText: _error,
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
                    label: const Text('新增均線'),
                  ),
                ),
                const Divider(height: 32),
                _subChartHeader(
                  '布林通道（主圖）',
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
                        decoration: const InputDecoration(labelText: '週期'),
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
                        decoration: const InputDecoration(
                          labelText: '標準差倍數',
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
                        child: const Text('套用'),
                      ),
                    ),
                  ],
                ),
                if (_bbError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _bbError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const Divider(height: 32),
                _subChartHeader(
                  '成交量（副圖）',
                  const Key('volume-switch'),
                  widget.state.volume.enabled,
                  (value) => widget.state.setVolume(
                    widget.state.volume.copyWith(enabled: value),
                  ),
                ),
                _periodRow(
                  label: '成交量均線週期',
                  controller: _volumeMa,
                  fieldKey: const Key('volume-ma-field'),
                  applyKey: const Key('volume-apply'),
                  error: _volumeError,
                  onApply: _applyVolume,
                ),
                const Divider(height: 32),
                _subChartHeader(
                  'RSI（副圖）',
                  const Key('rsi-switch'),
                  widget.state.rsi.enabled,
                  (value) => widget.state.setRsi(
                    widget.state.rsi.copyWith(enabled: value),
                  ),
                ),
                _periodRow(
                  label: 'RSI 週期',
                  controller: _rsiPeriod,
                  fieldKey: const Key('rsi-period-field'),
                  applyKey: const Key('rsi-apply'),
                  error: _rsiError,
                  onApply: _applyRsi,
                ),
                const Divider(height: 32),
                _subChartHeader(
                  'MACD（副圖）',
                  const Key('macd-switch'),
                  widget.state.macd.enabled,
                  (value) => widget.state.setMacd(
                    widget.state.macd.copyWith(enabled: value),
                  ),
                ),
                Row(
                  children: [
                    _macdField('快線', _macdFast, const Key('macd-fast')),
                    const SizedBox(width: 12),
                    _macdField('慢線', _macdSlow, const Key('macd-slow')),
                    const SizedBox(width: 12),
                    _macdField('訊號', _macdSignal, const Key('macd-signal')),
                  ],
                ),
                if (_macdError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _macdError!,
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
                    child: const Text('套用 MACD 參數'),
                  ),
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
