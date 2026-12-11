// The integration test groups, their platforms and what they cover
// (014 data-model.md "IntegrationGroup", research.md D2). The entries run the
// groups of their platform and report the others as not applicable, so a
// missing group is never mistaken for a passed one.

import 'package:flutter/foundation.dart';

/// Where an integration test runs.
enum TestPlatform { device, web }

/// One group of integration tests.
class IntegrationGroup {
  const IntegrationGroup(this.name, this.platforms, this.covers);

  /// Unique, kebab-case; used in the summary lines.
  final String name;

  /// The platforms the group runs on; never empty.
  final Set<TestPlatform> platforms;

  /// The wrappers it covers, named as in data-model.md "Wrapper".
  final List<String> covers;
}

/// Every integration test group.
const List<IntegrationGroup> integrationGroups = [
  IntegrationGroup(
    'notifier-device',
    {TestPlatform.device},
    ['PluginAlertNotifier (Android)'],
  ),
  IntegrationGroup(
    'notifier-web',
    {TestPlatform.web},
    ['PluginAlertNotifier (web)'],
  ),
  IntegrationGroup(
    'market',
    {TestPlatform.device, TestPlatform.web},
    ['BinanceRepository HTTP', 'connectWebSocket()'],
  ),
  IntegrationGroup(
    'onchain',
    {TestPlatform.device, TestPlatform.web},
    ['CoinMetricsRepository HTTP'],
  ),
  IntegrationGroup(
    'icons',
    {TestPlatform.device, TestPlatform.web},
    ['JsDelivrCoinIconRepository HTTP'],
  ),
  IntegrationGroup(
    'app',
    {TestPlatform.device, TestPlatform.web},
    ['platformAlertNotifier() selectors'],
  ),
  // 018: the three new sources.
  IntegrationGroup(
    'bybit',
    {TestPlatform.device, TestPlatform.web},
    ['BybitRepository HTTP', 'BybitRepository WebSocket', 'LiveSocket.send'],
  ),
  IntegrationGroup(
    'hyperliquid',
    {TestPlatform.device, TestPlatform.web},
    ['HyperliquidRepository HTTP', 'HyperliquidRepository WebSocket'],
  ),
  IntegrationGroup(
    'coinbase',
    {TestPlatform.device, TestPlatform.web},
    ['CoinbaseRepository HTTP', 'CoinbaseRepository WebSocket'],
  ),
  // 029: web only, one request per run (the source allows 15 a day).
  IntegrationGroup(
    'holders',
    {TestPlatform.web},
    ['BGeometricsRepository HTTP'],
  ),
];

/// The `[n/a]` line of every group that does not run on [platform]
/// (data-model.md "Group result").
List<String> notApplicableLines(TestPlatform platform) => [
      for (final group in integrationGroups)
        if (!group.platforms.contains(platform))
          '[n/a] ${platform.name} ${group.name}: only on '
              '${group.platforms.map((p) => p.name).join(', ')}',
    ];

/// Prints [notApplicableLines]; on the device the test process's output is
/// the integration run's report channel (the web run reports through the
/// driver instead, see report.dart).
void printNotApplicable(TestPlatform platform) {
  notApplicableLines(platform).forEach(debugPrint);
}
