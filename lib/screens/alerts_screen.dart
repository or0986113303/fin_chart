import 'package:material_ui/material_ui.dart';

import '../data/alert_notifier.dart';
import '../l10n/app_strings.dart';
import '../models/alert.dart';
import '../models/drawing.dart';
import '../routing/app_routes.dart';
import '../state/alert_monitor.dart';
import '../state/app_state.dart';
import '../util/format.dart';

/// Every alert of every symbol (route `/alerts`, research.md D10): symbol,
/// line type, level now, once / every time and state; a switch and a menu
/// per row, and a banner while notifications are not allowed.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key, required this.state, required this.monitor});

  final AppState state;
  final AlertMonitor monitor;

  Future<void> _turnOn(String symbol, String id, AlertRepeat repeat) async {
    await state.setAlert(symbol, id, repeat);
    await monitor.ensurePermission();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([state, monitor]),
      builder: (context, _) {
        final strings = AppStrings.of(context);
        final entries = state.alertDrawings;
        final permission = monitor.notificationPermission;
        return Scaffold(
          appBar: AppBar(title: Text(strings.alerts)),
          body: Column(
            children: [
              if (permission == NotificationPermission.denied ||
                  permission == NotificationPermission.notAsked)
                _NotificationsBanner(
                  canAsk: permission == NotificationPermission.notAsked,
                  onAllow: () => monitor.requestPermission().ignore(),
                ),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            strings.noAlertsHint,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView(
                        children: [
                          for (final entry in entries)
                            _row(context, strings, entry.symbol, entry.drawing),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    AppStrings strings,
    String symbol,
    LineDrawing drawing,
  ) {
    final alert = drawing.alert!;
    final id = drawing.id;
    final level = alertLevel(drawing, monitor.now);
    final keyPart = '$symbol-$id';
    return ListTile(
      key: Key('alert-row-$keyPart'),
      title: Text(strings.titleOf(symbol)),
      subtitle: Wrap(
        spacing: 8,
        children: [
          Text(switch (drawing) {
            HorizontalLine() => strings.horizontalLine,
            TrendLine() => strings.trendLine,
          }),
          Text(level == null ? '—' : formatPrice(level)),
          Text(switch (alert.repeat) {
            AlertRepeat.once => strings.alertOnce,
            AlertRepeat.everyTime => strings.alertEveryTime,
          }),
          Text(switch (alert.state) {
            AlertState.waiting => strings.alertStateWaiting,
            AlertState.triggered => strings.alertStateTriggered,
            AlertState.off => strings.alertStateOff,
          }),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(
            key: Key('alert-switch-$keyPart'),
            value: alert.state == AlertState.waiting,
            onChanged: (on) => on
                ? _turnOn(symbol, id, alert.repeat).ignore()
                : state.setAlert(symbol, id, null).ignore(),
          ),
          PopupMenuButton<_RowAction>(
            key: Key('alert-menu-$keyPart'),
            onSelected: (action) {
              switch (action) {
                case _RowAction.once:
                  _turnOn(symbol, id, AlertRepeat.once).ignore();
                case _RowAction.everyTime:
                  _turnOn(symbol, id, AlertRepeat.everyTime).ignore();
                case _RowAction.chart:
                  Navigator.of(context).pushNamed(ChartRoute(symbol).location);
                case _RowAction.delete:
                  state.deleteAlert(symbol, id).ignore();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const Key('alert-menu-once'),
                value: _RowAction.once,
                child: Text(strings.alertOnce),
              ),
              PopupMenuItem(
                key: const Key('alert-menu-every'),
                value: _RowAction.everyTime,
                child: Text(strings.alertEveryTime),
              ),
              PopupMenuItem(
                key: const Key('alert-menu-chart'),
                value: _RowAction.chart,
                child: Text(strings.openChart),
              ),
              PopupMenuItem(
                key: const Key('alert-menu-delete'),
                value: _RowAction.delete,
                child: Text(strings.deleteAlert),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _RowAction { once, everyTime, chart, delete }

/// Says that notifications are off; offers to ask when the platform can.
class _NotificationsBanner extends StatelessWidget {
  const _NotificationsBanner({required this.canAsk, required this.onAllow});

  final bool canAsk;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('notifications-off'),
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.notifications_off_outlined),
          const SizedBox(width: 12),
          Expanded(child: Text(strings.notificationsOff)),
          if (canAsk)
            TextButton(
              key: const Key('notifications-allow'),
              onPressed: onAllow,
              child: Text(strings.allowNotifications),
            ),
        ],
      ),
    );
  }
}
