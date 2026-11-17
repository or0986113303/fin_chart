import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/indicator_config.dart';
import '../state/app_state.dart';

/// 指標管理面板：列出目前均線，可刪除或新增任意週期的 MA / EMA。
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

  @override
  void dispose() {
    _period.dispose();
    super.dispose();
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
