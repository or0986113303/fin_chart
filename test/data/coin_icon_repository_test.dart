import 'dart:io';

import 'package:fin_chart/data/coin_icon_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/state/coin_icon_feed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The BTC icon module as jsDelivr served it for web3icons 4.0.61 (T001).
String _btcModule() =>
    File('test/data/fixtures/web3icons_btc.svg.js').readAsStringSync();

/// A module in the web3icons shape around [literal] (already quoted).
String _module(String name, String literal, {String tail = ''}) =>
    'var $name =\n  $literal\n\nexport { $name as default }\n$tail';

void main() {
  group('svgFromModule', () {
    test('takes the SVG out of the recorded BTC module', () {
      final svg = svgFromModule(_btcModule());
      expect(svg, isNotNull);
      expect(svg, startsWith('<svg xmlns="http://www.w3.org/2000/svg"'));
      expect(svg, contains('fill="#F7931A"'));
      expect(svg, endsWith('</svg>\n'));
      // The background variant: the white mark on the orange square.
      expect(svg, contains('\n    <g clip-path="url(#BTC__a)">'));
      expect(svg, contains('<path fill="#fff"'));
      expect(isSvg(svg!), isTrue);
    });

    test('the recorded BTC icon renders with flutter_svg (clip path)',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(await CoinIconFeed.renders(svgFromModule(_btcModule())!), isTrue);
    });

    test('decodes the JavaScript escapes', () {
      expect(
        svgFromModule(
          _module('A', r"""'<svg>\n\r\t\'\"\\\/\x41B\u{1F600}</svg>'"""),
        ),
        '<svg>\n\r\t\'"\\/AB\u{1F600}</svg>',
      );
    });

    test('accepts a source map comment and a semicolon', () {
      expect(
        svgFromModule(
          "var B = '<svg/>';\nexport { B as default };\n"
          '//# sourceMappingURL=B.svg.js.map\n',
        ),
        '<svg/>',
      );
      expect(
        svgFromModule(_module('_0X0', "'<svg/>'",
            tail: '//# sourceMappingURL=0X0.svg.js.map')),
        '<svg/>',
      );
    });

    test('rejects every other shape', () {
      for (final js in [
        '',
        '<svg/>',
        "var A = '<svg/>'",
        "var A = '<svg/>'\nexport { B as default }",
        "var A = '<svg/>'\nexport { A as default }\nalert(1)",
        "fetch('x')\nvar A = '<svg/>'\nexport { A as default }",
        "var A = '<svg/>' + x\nexport { A as default }",
        'var A = "<svg/>"\nexport { A as default }',
        "var A = '<svg/>\nexport { A as default }",
        "var A = '<svg>\n</svg>'\nexport { A as default }",
        _module('A', r"'<svg>\q</svg>'"),
        _module('A', r"'<svg>\x4</svg>'"),
        _module('A', r"'<svg>\u{110000}</svg>'"),
        _module('A', r"'<svg>\'"),
      ]) {
        expect(svgFromModule(js), isNull, reason: js);
      }
    });
  });

  group('isSvg', () {
    test('an svg root, optionally after a declaration and comments', () {
      expect(isSvg('<svg xmlns="x"></svg>'), isTrue);
      expect(isSvg('  <svg>\n</svg>\n'), isTrue);
      expect(isSvg('<?xml version="1.0"?>\n<!-- logo -->\n<svg/>'), isTrue);
    });

    test('anything else is not', () {
      for (final text in [
        '',
        '<html></html>',
        '<svgx></svgx>',
        'svg',
        '<!-- <svg> -->',
        '<div><svg/></div>',
        '<svg',
      ]) {
        expect(isSvg(text), isFalse, reason: text);
      }
    });
  });

  group('JsDelivrCoinIconRepository', () {
    test('asks the pinned module address of the coin', () async {
      final asked = <Uri>[];
      final repository = JsDelivrCoinIconRepository(
        client: MockClient((request) async {
          asked.add(request.url);
          return http.Response(_btcModule(), 200);
        }),
      );
      final svg = await repository.fetchIcon('BTC');
      expect(asked, [
        Uri.parse(
          'https://cdn.jsdelivr.net/npm/@web3icons/core@4.0.61'
          '/dist/svgs/tokens/background/BTC.svg.js',
        ),
      ]);
      expect(svg, svgFromModule(_btcModule()));
    });

    test('404 means the service has no icon', () async {
      final repository = JsDelivrCoinIconRepository(
        client: MockClient((_) async => http.Response('Not found', 404)),
      );
      expect(await repository.fetchIcon('NOSUCHCOIN'), isNull);
    });

    test('a 200 that is not an icon module is no icon', () async {
      final repository = JsDelivrCoinIconRepository(
        client: MockClient((_) async => http.Response('<html></html>', 200)),
      );
      expect(await repository.fetchIcon('BTC'), isNull);
    });

    test('other statuses throw a status MarketDataException', () async {
      final repository = JsDelivrCoinIconRepository(
        client: MockClient((_) async => http.Response('busy', 503)),
      );
      await expectLater(
        repository.fetchIcon('BTC'),
        throwsA(
          isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.status)
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });

    test('a connection failure throws a network MarketDataException', () async {
      final repository = JsDelivrCoinIconRepository(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      await expectLater(
        repository.fetchIcon('BTC'),
        throwsA(
          isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.network)
              .having((e) => e.detail, 'detail', 'offline'),
        ),
      );
    });

    test('the coin is encoded in the address', () {
      expect(
        JsDelivrCoinIconRepository().iconUri('A/B').path,
        endsWith('/A%2FB.svg.js'),
      );
    });
  });
}
