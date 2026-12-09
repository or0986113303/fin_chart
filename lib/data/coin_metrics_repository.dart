import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/mvrv_day.dart';
import '../models/stablecoin.dart';
import 'market_repository.dart';
import 'onchain_repository.dart';

/// On-chain values from the Coin Metrics Community API (no key; 012 research
/// D1): daily market value and MVRV ratio, from which the realized value
/// follows; daily coins created and supply of the stablecoins (024 research
/// D1), from which the redemption follows.
class CoinMetricsRepository implements OnChainRepository {
  CoinMetricsRepository({
    http.Client? client,
    this.baseUrl = 'https://community-api.coinmetrics.io/v4',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  /// The most pages one history request follows (daily data fits in one).
  static const int maxPages = 10;

  @override
  Future<Set<String>> fetchMvrvAssets() async {
    final uri = Uri.parse('$baseUrl/catalog-v2/asset-metrics').replace(
      queryParameters: {'metrics': 'CapMVRVCur', 'page_size': '1000'},
    );
    return _read(await _get(uri), parseMvrvAssets);
  }

  @override
  Future<List<MvrvDay>> fetchMvrvDays(String asset) async {
    final days = <MvrvDay>[];
    for (final body
        in await _pages(_history(asset, 'CapMrktCurUSD,CapMVRVCur'))) {
      days.addAll(_read(body, parseMvrvDays));
    }
    days.sort((a, b) => a.day.compareTo(b.day));
    return days;
  }

  @override
  Future<StablecoinSeries> fetchStablecoinDays() async {
    final rows = <Stablecoin, List<StablecoinSupplyRow>>{};
    final assets = [for (final coin in Stablecoin.values) coin.asset].join(',');
    for (final body in await _pages(_history(assets, 'IssTotNtv,SplyCur'))) {
      for (final MapEntry(key: coin, value: list)
          in _read(body, parseStablecoinDays).entries) {
        (rows[coin] ??= []).addAll(list);
      }
    }
    return stablecoinFlows(rows);
  }

  /// The daily history request of [assets] with [metrics].
  Uri _history(String assets, String metrics) =>
      Uri.parse('$baseUrl/timeseries/asset-metrics').replace(
        queryParameters: {
          'assets': assets,
          'metrics': metrics,
          'frequency': '1d',
          'page_size': '10000',
          'start_time': '2009-01-01',
        },
      );

  /// The bodies of [first] and of the pages it links to, at most
  /// [maxPages].
  Future<List<String>> _pages(Uri first) async {
    final bodies = <String>[];
    Uri? uri = first;
    for (var page = 0; uri != null && page < maxPages; page++) {
      final body = await _get(uri);
      bodies.add(body);
      uri = _nextPage(body);
    }
    return bodies;
  }

  /// The `next_page_url` of [body], followed only on this service.
  Uri? _nextPage(String body) {
    final next = _read(body, (b) {
      final json = jsonDecode(b);
      return json is Map<String, dynamic> ? json['next_page_url'] : null;
    });
    if (next is! String || !next.startsWith('$baseUrl/')) {
      return null;
    }
    return Uri.tryParse(next);
  }

  /// [parse] of [body]; an unreadable body is reported as a network error.
  static T _read<T>(String body, T Function(String body) parse) {
    try {
      return parse(body);
    } on FormatException catch (e) {
      throw MarketDataException.network('unreadable response: ${e.message}');
    }
  }

  Future<String> _get(Uri uri) async {
    final http.Response res;
    try {
      res = await _client.get(uri);
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    return res.body;
  }
}

/// The `data` list of a Coin Metrics answer; a [FormatException] when [body]
/// is not such an answer.
List<dynamic> _dataOf(String body) {
  final json = jsonDecode(body);
  if (json is! Map<String, dynamic> || json['data'] is! List<dynamic>) {
    throw const FormatException('no data list');
  }
  return json['data'] as List<dynamic>;
}

/// Parses a `catalog-v2/asset-metrics` answer: the assets whose
/// `CapMVRVCur` has a daily (`1d`) frequency.
Set<String> parseMvrvAssets(String body) {
  final out = <String>{};
  for (final entry in _dataOf(body)) {
    if (entry is! Map<String, dynamic>) {
      continue;
    }
    final asset = entry['asset'];
    final metrics = entry['metrics'];
    if (asset is! String || metrics is! List<dynamic>) {
      continue;
    }
    final daily = metrics.any((m) =>
        m is Map<String, dynamic> &&
        m['metric'] == 'CapMVRVCur' &&
        m['frequencies'] is List<dynamic> &&
        (m['frequencies'] as List<dynamic>)
            .any((f) => f is Map<String, dynamic> && f['frequency'] == '1d'));
    if (daily) {
      out.add(asset.toLowerCase());
    }
  }
  return out;
}

final RegExp _dayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})T');

/// UTC midnight of a Coin Metrics `time` value, or null.
DateTime? _dayOf(Object? time) {
  final match = time is String ? _dayPattern.firstMatch(time) : null;
  if (match == null) {
    return null;
  }
  return DateTime.utc(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}

/// Parses a `timeseries/asset-metrics` answer into days in ascending order;
/// rows without a readable day, market value or MVRV (finite, above zero)
/// are skipped.
List<MvrvDay> parseMvrvDays(String body) {
  final out = <MvrvDay>[];
  for (final row in _dataOf(body)) {
    if (row is! Map<String, dynamic>) {
      continue;
    }
    final day = _dayOf(row['time']);
    final marketValue = _number(row['CapMrktCurUSD'], MvrvDay.isValidValue);
    final mvrv = _number(row['CapMVRVCur'], MvrvDay.isValidValue);
    if (day == null || marketValue == null || mvrv == null) {
      continue;
    }
    out.add(MvrvDay(day: day, marketValue: marketValue, mvrv: mvrv));
  }
  out.sort((a, b) => a.day.compareTo(b.day));
  return out;
}

/// Parses a `timeseries/asset-metrics` answer of the stablecoins (024
/// contract S2) into rows per coin in ascending order; rows of other assets,
/// and rows without a readable day or with a missing, non-finite or
/// negative `IssTotNtv` / `SplyCur`, are skipped.
Map<Stablecoin, List<StablecoinSupplyRow>> parseStablecoinDays(String body) {
  final out = <Stablecoin, List<StablecoinSupplyRow>>{};
  for (final row in _dataOf(body)) {
    if (row is! Map<String, dynamic>) {
      continue;
    }
    final asset = row['asset'];
    final coin = asset is String ? Stablecoin.fromAsset(asset) : null;
    final day = _dayOf(row['time']);
    final issued = _number(row['IssTotNtv'], StablecoinSupplyRow.isValidValue);
    final supply = _number(row['SplyCur'], StablecoinSupplyRow.isValidValue);
    if (coin == null || day == null || issued == null || supply == null) {
      continue;
    }
    (out[coin] ??= [])
        .add(StablecoinSupplyRow(day: day, issued: issued, supply: supply));
  }
  for (final rows in out.values) {
    rows.sort((a, b) => a.day.compareTo(b.day));
  }
  return out;
}

/// A decimal string (or number) that passes [isValid], or null.
double? _number(Object? value, bool Function(double value) isValid) {
  final v = switch (value) {
    final String s => double.tryParse(s),
    final num n => n.toDouble(),
    _ => null,
  };
  return v != null && isValid(v) ? v : null;
}
