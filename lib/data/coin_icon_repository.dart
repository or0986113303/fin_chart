/// Coin icons from the web3icons set on the jsDelivr CDN (017 research D1).
library;

import 'package:http/http.dart' as http;

import 'market_repository.dart';

/// A source of coin icons.
abstract class CoinIconRepository {
  /// The SVG text of [coin]'s icon (upper-case ticker), or null when the
  /// service has none (HTTP 404) or the file is not an icon module; throws
  /// [MarketDataException] for network and other status errors.
  Future<String?> fetchIcon(String coin);
}

/// web3icons "background" token icons (the coin's mark on its brand colour,
/// a square the avatar clips to a circle) from the jsDelivr CDN at a pinned
/// version (research D1). The thin wrapper around the real service, covered by
/// the integration group `icons`.
class JsDelivrCoinIconRepository implements CoinIconRepository {
  JsDelivrCoinIconRepository({
    http.Client? client,
    this.baseUrl = defaultBaseUrl,
  }) : _client = client ?? http.Client();

  /// The pinned web3icons version; a later one is a deliberate update.
  static const String version = '4.0.61';

  /// The folder of the token icon modules.
  static const String defaultBaseUrl =
      'https://cdn.jsdelivr.net/npm/@web3icons/core@$version'
      '/dist/svgs/tokens/background';

  final http.Client _client;
  final String baseUrl;

  /// The module address of [coin]'s icon.
  Uri iconUri(String coin) =>
      Uri.parse('$baseUrl/${Uri.encodeComponent(coin)}.svg.js');

  @override
  Future<String?> fetchIcon(String coin) async {
    final http.Response res;
    try {
      res = await _client.get(iconUri(coin));
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode == 404) {
      return null;
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    return svgFromModule(res.body);
  }
}

final RegExp _svgStart =
    RegExp(r'^\s*(<\?xml[^>]*\?>\s*)?(<!--[\s\S]*?-->\s*)*<svg[\s/>]');
final RegExp _svgEnd = RegExp(r'(</svg>|/>)\s*$');

/// Whether [text] is an SVG document: an `<svg` root element, optionally
/// after an XML declaration and comments, closed at the end.
bool isSvg(String text) => _svgStart.hasMatch(text) && _svgEnd.hasMatch(text);

final RegExp _moduleHead = RegExp(r'^var ([A-Za-z_$][\w$]*)\s*=\s*');
final RegExp _hex = RegExp(r'^[0-9A-Fa-f]+$');

/// The SVG held by a web3icons ES module (research D1):
/// `var <NAME> = '<literal>'`, then `export { <NAME> as default }` and at most
/// a `//` comment line. The single-quoted literal is returned with its
/// JavaScript escapes decoded; any other shape, an unknown escape or an
/// unterminated literal gives null, so nothing but the string is ever used.
String? svgFromModule(String js) {
  final head = _moduleHead.firstMatch(js);
  if (head == null) {
    return null;
  }
  final name = head.group(1)!;
  var i = head.end;
  if (i >= js.length || js[i] != "'") {
    return null;
  }
  i++;
  final out = StringBuffer();
  while (true) {
    if (i >= js.length) {
      return null;
    }
    final c = js[i];
    if (c == "'") {
      i++;
      break;
    }
    if (c == '\n' || c == '\r') {
      return null;
    }
    if (c != r'\') {
      out.write(c);
      i++;
      continue;
    }
    if (i + 1 >= js.length) {
      return null;
    }
    final escape = js[i + 1];
    final simple = switch (escape) {
      'n' => '\n',
      'r' => '\r',
      't' => '\t',
      "'" => "'",
      '"' => '"',
      r'\' => r'\',
      '/' => '/',
      _ => null,
    };
    if (simple != null) {
      out.write(simple);
      i += 2;
      continue;
    }
    final ({int code, int end})? coded = switch (escape) {
      'x' => _hexAt(js, i + 2, i + 4),
      'u' when i + 2 < js.length && js[i + 2] == '{' => _bracedAt(js, i + 3),
      'u' => _hexAt(js, i + 2, i + 6),
      _ => null,
    };
    if (coded == null) {
      return null;
    }
    out.writeCharCode(coded.code);
    i = coded.end;
  }
  final tail = RegExp(
    r'^;?\s+export\s*\{\s*' +
        RegExp.escape(name) +
        r'\s+as\s+default\s*\};?\s*(//[^\n]*\s*)?$',
  );
  return tail.hasMatch(js.substring(i)) ? out.toString() : null;
}

/// The hex digits of [js] from [start] to [end], or null.
({int code, int end})? _hexAt(String js, int start, int end) {
  if (end > js.length) {
    return null;
  }
  final digits = js.substring(start, end);
  if (!_hex.hasMatch(digits)) {
    return null;
  }
  return (code: int.parse(digits, radix: 16), end: end);
}

/// The `\u{...}` code point whose digits start at [start], or null.
({int code, int end})? _bracedAt(String js, int start) {
  final close = js.indexOf('}', start);
  if (close < 0 || close - start < 1 || close - start > 6) {
    return null;
  }
  final digits = js.substring(start, close);
  if (!_hex.hasMatch(digits)) {
    return null;
  }
  final code = int.parse(digits, radix: 16);
  if (code > 0x10FFFF) {
    return null;
  }
  return (code: code, end: close + 1);
}
