// Group `icons` (017 research.md D10): the real icon service through the
// app's JsDelivrCoinIconRepository, svgFromModule() and the default renderer
// check, on the device and in the browser (where the request also proves the
// cross-origin access), with a negative control proving the module check can
// fail on a real answer.
import 'dart:convert';

import 'package:fin_chart/data/coin_icon_repository.dart';
import 'package:fin_chart/state/coin_icon_feed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'integration_case.dart';
import 'service_checks.dart';

const Timeout _serviceTimeout = Timeout(Duration(minutes: 2));

void iconGroups() {
  group('icons', () {
    final repo = JsDelivrCoinIconRepository();

    integrationTest('the BTC icon downloads as an SVG that renders', () async {
      final svg = await fromService(() => repo.fetchIcon('BTC'));
      expect(svg, isNotNull, reason: 'the service has no BTC icon module');
      expect(isSvg(svg!), isTrue);
      expect(
        utf8.encode(svg).length,
        lessThanOrEqualTo(CoinIconFeed.maxBytes),
      );
      expect(await CoinIconFeed.renders(svg), isTrue);
    }, timeout: _serviceTimeout);

    integrationTest('an unknown ticker has no icon', () async {
      expect(await fromService(() => repo.fetchIcon('NOSUCHCOIN017')), isNull);
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: a real module with another export is no icon',
        () async {
      final res = await http.get(repo.iconUri('BTC'));
      expect(res.statusCode, 200,
          reason: 'network: icon module answered ${res.statusCode}');
      expect(svgFromModule(res.body), isNotNull);
      expect(
        svgFromModule(res.body.replaceFirst('as default', 'as icon')),
        isNull,
      );
    }, timeout: _serviceTimeout);
  });
}
