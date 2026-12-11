import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/holder_supply.dart';
import 'holder_supply_repository.dart';
import 'market_repository.dart';

/// Daily holder supply from BGeometrics' keyless API (029 research D1):
/// BTC by holding time (`hodl-waves-supply`), BTC by balance (six
/// `coins-addr-*` series, research D3) and ETH by holding time
/// (`eth-active-1y` × `eth-supply`, research D2). Requests run one after
/// another; the source allows 10 an hour and 15 a day per address.
class BGeometricsRepository implements HolderSupplyRepository {
  BGeometricsRepository({
    http.Client? client,
    this.baseUrl = 'https://api.bitcoin-data.com/v1',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  static const String hodlWavesPath = 'hodl-waves-supply';
  static const String ethActivePath = 'eth-active-1y';
  static const String ethSupplyPath = 'eth-supply';

  /// The balance series in the order `combineBalanceBands()` takes them.
  static const List<String> balancePaths = [
    'coins-addr-1-BTC',
    'coins-addr-10-1-BTC',
    'coins-addr-100-10-BTC',
    'coins-addr-1K-100-BTC',
    'coins-addr-10K-1K-BTC',
    'coins-addr-10K-BTC',
  ];

  /// The number of requests one load of [coin] in [form] makes.
  static int requestsOf(HolderCoin coin, HolderForm form) =>
      switch ((coin, form)) {
        (HolderCoin.btc, HolderForm.holdingTime) => 1,
        (HolderCoin.btc, HolderForm.holdingAmount) => balancePaths.length,
        (HolderCoin.eth, HolderForm.holdingTime) => 2,
        (HolderCoin.eth, HolderForm.holdingAmount) => 0,
      };

  @override
  int requestCount(HolderCoin coin, HolderForm form) => requestsOf(coin, form);

  @override
  Future<List<HolderDay>> fetchDays(
    HolderCoin coin,
    HolderForm form, {
    DateTime? from,
  }) async {
    if (!coin.supports(form)) {
      throw ArgumentError('${coin.name} has no ${form.name} series');
    }
    switch (form) {
      case HolderForm.holdingTime when coin == HolderCoin.btc:
        return parseHodlWaves(await _get(hodlWavesPath, from));
      case HolderForm.holdingTime:
        final active = parseSingleSeries(await _get(ethActivePath, from));
        final supply = parseSingleSeries(await _get(ethSupplyPath, from));
        return combineEthHoldingTime(active, supply);
      case HolderForm.holdingAmount:
        final series = <Map<DateTime, double>>[];
        for (final path in balancePaths) {
          series.add(parseSingleSeries(await _get(path, from)));
        }
        return combineBalanceBands(series);
    }
  }

  /// The request of [path], from [from] when given.
  Uri uriOf(String path, DateTime? from) {
    final uri = Uri.parse('$baseUrl/$path');
    return from == null
        ? uri
        : uri.replace(queryParameters: {'startday': _date(from)});
  }

  Future<String> _get(String path, DateTime? from) async {
    final http.Response res;
    try {
      res = await _client.get(uriOf(path, from));
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode == 429) {
      throw MarketDataException.status(
        429,
        rateLimitDetail(res.headers, res.body),
      );
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    return res.body;
  }
}

/// `yyyy-MM-dd` of [day]'s UTC date.
String _date(DateTime day) {
  final utc = day.toUtc();
  return '${utc.year.toString().padLeft(4, '0')}-'
      '${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')}';
}

/// The detail of a 429 answer: "quota exhausted", the remaining counts and
/// the reset times (Unix seconds) of the `X-RateLimit-*` headers, then the
/// body (research D9). [headers] are keyed in lower case, as `package:http`
/// gives them.
String rateLimitDetail(Map<String, String> headers, String body) {
  String header(String name) => headers['x-ratelimit-$name'] ?? '?';
  return 'quota exhausted; remaining ${header('remaining-hour')} this hour '
      '(reset ${header('reset-hour')}), ${header('remaining-day')} today '
      '(reset ${header('reset-day')}); $body';
}

/// The BTC bands under one year, in the answer's order (research D2).
const List<String> hodlYoungBands = [
  'age_0d_1d',
  'age_1d_1w',
  'age_1w_1m',
  'age_1m_3m',
  'age_3m_6m',
  'age_6m_1y',
];

/// The BTC bands of one year and more, in the answer's order (research D2).
const List<String> hodlOldBands = [
  'age_1y_2y',
  'age_2y_3y',
  'age_3y_4y',
  'age_4y_5y',
  'age_5y_7y',
  'age_7y_10y',
  'age_10y',
];

/// The fields of a BGeometrics row that never hold the value.
const Set<String> _nonValueFields = {'d', 'unixTs', 'delayed', 'message'};

final RegExp _dayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// The rows of a BGeometrics answer; a `MarketDataException` when [body] is
/// not a JSON list.
List<Map<String, dynamic>> _rowsOf(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException catch (e) {
    throw MarketDataException.network('unreadable response: ${e.message}');
  }
  if (json is! List<dynamic>) {
    throw const MarketDataException.network('unreadable response: no list');
  }
  return [
    for (final row in json)
      if (row is Map<String, dynamic>) row,
  ];
}

/// UTC midnight of a `d` value (`yyyy-MM-dd`), or null.
DateTime? _dayOf(Object? d) {
  final match = d is String ? _dayPattern.firstMatch(d) : null;
  if (match == null) {
    return null;
  }
  final day = DateTime.utc(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
  // Leaves out dates such as 2026-02-30, which DateTime rolls over.
  return _date(day) == d ? day : null;
}

/// A finite, non-negative number or decimal string, or null.
double? _amount(Object? value) {
  final number = switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value),
    _ => null,
  };
  return number != null && number.isFinite && number >= 0 ? number : null;
}

/// The sum of [bands] of [row] in their order, or null when one is missing
/// or unreadable.
double? _sum(Map<String, dynamic> row, List<String> bands) {
  var sum = 0.0;
  for (final band in bands) {
    final value = _amount(row[band]);
    if (value == null) {
      return null;
    }
    sum += value;
  }
  return sum;
}

/// Parses a `hodl-waves-supply` answer into holding-time days (V1): more
/// than one year = the sum of [hodlOldBands], less = the sum of
/// [hodlYoungBands]; rows without a readable day or with a missing or
/// unreadable band are left out. Ascending by day.
List<HolderDay> parseHodlWaves(String body) {
  final days = <HolderDay>[];
  for (final row in _rowsOf(body)) {
    final day = _dayOf(row['d']);
    final old = _sum(row, hodlOldBands);
    final young = _sum(row, hodlYoungBands);
    if (day != null && old != null && young != null) {
      days.add(HolderDay(day, [old, young]));
    }
  }
  return days..sort((a, b) => a.day.compareTo(b.day));
}

/// Parses an answer of one value per day (`coins-addr-*`, `eth-*`): the one
/// field that is not `d`, `unixTs`, `delayed` or `message`, a number or a
/// decimal string. Rows without a readable day, with no such field or more
/// than one, or with a negative or unreadable value are left out.
Map<DateTime, double> parseSingleSeries(String body) {
  final out = <DateTime, double>{};
  for (final row in _rowsOf(body)) {
    final day = _dayOf(row['d']);
    final fields = row.keys.where((k) => !_nonValueFields.contains(k));
    final value = fields.length == 1 ? _amount(row[fields.single]) : null;
    if (day != null && value != null) {
      out[day] = value;
    }
  }
  return out;
}

/// The five BTC balance groups from the six series of
/// `BGeometricsRepository.balancePaths` (V2): the first four as they are,
/// the last two summed; only days all six have. Ascending by day.
List<HolderDay> combineBalanceBands(List<Map<DateTime, double>> six) {
  if (six.length != BGeometricsRepository.balancePaths.length) {
    throw ArgumentError.value(six.length, 'six', 'needs six series');
  }
  final days = <HolderDay>[];
  for (final day in six.first.keys) {
    final values = [for (final series in six) series[day]];
    if (values.any((v) => v == null)) {
      continue;
    }
    days.add(HolderDay(day, [
      values[0]!,
      values[1]!,
      values[2]!,
      values[3]!,
      values[4]! + values[5]!,
    ]));
  }
  return days..sort((a, b) => a.day.compareTo(b.day));
}

/// ETH holding-time days (V3): more than one year = [active] (the share of
/// the supply last active more than a year ago) × [supply], less = the rest;
/// only days both have with a share within 0..1. Ascending by day.
List<HolderDay> combineEthHoldingTime(
  Map<DateTime, double> active,
  Map<DateTime, double> supply,
) {
  final days = <HolderDay>[];
  for (final MapEntry(key: day, value: share) in active.entries) {
    final total = supply[day];
    if (total == null || share > 1) {
      continue;
    }
    final old = share * total;
    days.add(HolderDay(day, [old, total - old]));
  }
  return days..sort((a, b) => a.day.compareTo(b.day));
}
