# Data Model: Automated Integration Tests

No app data changes: no new `SharedPreferences` key, no model, no stored format. The entities are test-run concepts.

## IntegrationGroup (new, `integration_test/src/manifest.dart`, const)

| Field | Type | Rule |
| --- | --- | --- |
| `name` | `String` | unique, kebab-case (`notifier-device`, `notifier-web`, `market`, `onchain`, `app`) |
| `platforms` | `Set<TestPlatform>` | `{device}`, `{web}` or both |
| `covers` | `List<String>` | the wrappers it covers, each named exactly as in the "Wrapper" table below without backticks (for example `connectWebSocket()`, `BinanceRepository HTTP`); the union over all groups equals that table's first column, and each row's "Covered by" group lists the row (SC-002). A list because one group can cover several wrappers (`market`) |

`TestPlatform { device, web }`. `integrationGroups` is the const list; each entry file runs the groups whose
`platforms` contain its platform and prints `[n/a] <name>: only on <platform>` for the others (research D2).

## Group result (summary line, written by the script)

| Result | Line | When |
| --- | --- | --- |
| passed | `[pass] <platform> <test>` | the test passed |
| failed | `[FAIL] <platform> <test>: <reason>` | an expectation failed, a timeout, or the test could not do its work; reasons for unreachable services start with `network:` |
| not applicable | `[n/a] <platform> <group>: only on <other platform>` | from the manifest, never counted as passed |

The run's exit code: 0 only when every applicable test passed on every platform that was asked for.

## Wrapper (documented in plan.md, Constitution II)

| Wrapper | File | Covered by |
| --- | --- | --- |
| `PluginAlertNotifier` (Android) | `lib/data/alert_notifier_plugin.dart` | group `notifier-device` |
| `PluginAlertNotifier` (web) | `lib/data/alert_notifier_plugin.dart` | group `notifier-web` |
| `connectWebSocket()` | `lib/data/live_connection.dart` | group `market` (live candles and prices) |
| `BinanceRepository` HTTP | `lib/data/binance_repository.dart` | group `market` |
| `CoinMetricsRepository` HTTP | `lib/data/coin_metrics_repository.dart` | group `onchain` |
| `JsDelivrCoinIconRepository` HTTP | `lib/data/coin_icon_repository.dart` | group `icons` (added by 017) |
| `platformAlertNotifier()` selectors | `lib/data/alert_notifier_io.dart`, `alert_notifier_web.dart` | group `app` (both platforms) |
| `BybitRepository` HTTP | `lib/data/bybit_repository.dart` | group `bybit` (added by 018) |
| `BybitRepository` WebSocket | `lib/data/bybit_repository.dart`, `bybit_stream.dart` | group `bybit` (added by 018) |
| `LiveSocket.send` | `lib/data/live_connection.dart` (`connectWebSocket()`) | group `bybit` (subscriptions and pings; added by 018) |
| `HyperliquidRepository` HTTP | `lib/data/hyperliquid_repository.dart` | group `hyperliquid` (added by 018) |
| `HyperliquidRepository` WebSocket | `lib/data/hyperliquid_repository.dart`, `hyperliquid_stream.dart` | group `hyperliquid` (added by 018) |
| `CoinbaseRepository` HTTP | `lib/data/coinbase_repository.dart` | group `coinbase` (added by 018) |
| `CoinbaseRepository` WebSocket | `lib/data/coinbase_repository.dart`, `coinbase_stream.dart` | group `coinbase` (added by 018) |
| `BGeometricsRepository` HTTP | `lib/data/bgeometrics_repository.dart` | group `holders` (web only, one request per run; added by 029) |

## PluginAlertNotifier (changed, `lib/data/alert_notifier_plugin.dart`)

Constructor gains `String channelId = PluginAlertNotifier.defaultChannelId` (the static `channelId` becomes
`defaultChannelId`, value `price_alerts`), so the negative control of research D5 can show on another channel. No
behaviour change for the app; the doc comment names the integration groups instead of "verified by hand".
