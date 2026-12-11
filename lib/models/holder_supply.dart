import 'indicator_config.dart';

/// How the holder sub-pane splits a coin's supply (029 data-model.md
/// "HolderForm"): by holding time or by wallet balance.
enum HolderForm {
  holdingTime,
  holdingAmount;

  /// The groups of this form, in display order.
  List<HolderGroup> get groups => switch (this) {
        holdingTime => const [
            HolderGroup.moreThanYear,
            HolderGroup.lessThanYear
          ],
        holdingAmount => const [
            HolderGroup.under1,
            HolderGroup.from1To10,
            HolderGroup.from10To100,
            HolderGroup.from100To1k,
            HolderGroup.atLeast1k,
          ],
      };
}

/// One group of holders; names come from `AppStrings`. The balance bands are
/// BTC's (research D3); ETH has no balance form (research D4).
enum HolderGroup {
  moreThanYear(0),
  lessThanYear(1),
  under1(0),
  from1To10(1),
  from10To100(2),
  from100To1k(3),
  atLeast1k(5);

  const HolderGroup(this._paletteIndex);

  final int _paletteIndex;

  /// The ARGB colour of the group's line and legend entry, distinct within a
  /// form.
  int get color => IndicatorConfig.palette[_paletteIndex];
}

/// The coins the holder sub-pane supports (research D8).
enum HolderCoin {
  btc,
  eth;

  /// The coin of a listing's lower-case coin (`mvrvAssetOf()`), or null.
  static HolderCoin? fromAsset(String? asset) =>
      asset == null ? null : HolderCoin.values.asNameMap()[asset];

  /// Whether the source publishes [form] for this coin: ETH has no balance
  /// bands from a keyless source (research D4, owner's answer).
  bool supports(HolderForm form) =>
      this == btc || form == HolderForm.holdingTime;
}

/// The values of one coin's groups on one UTC day, in group order
/// (data-model.md "HolderDay").
class HolderDay {
  const HolderDay(this.day, this.values);

  /// UTC midnight.
  final DateTime day;

  /// One value in coins per group of the form.
  final List<double> values;

  bool get isValid =>
      day.isUtc &&
      day.hour == 0 &&
      day.minute == 0 &&
      day.second == 0 &&
      day.millisecond == 0 &&
      day.microsecond == 0 &&
      values.isNotEmpty &&
      values.every((v) => v.isFinite && v >= 0);

  @override
  bool operator ==(Object other) =>
      other is HolderDay &&
      other.day == day &&
      other.values.length == values.length &&
      [for (var i = 0; i < values.length; i++) other.values[i] == values[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(day, Object.hashAll(values));

  @override
  String toString() => 'HolderDay($day, $values)';
}

/// The daily values of one coin and form (data-model.md "HolderSeries"):
/// ascending, one per day, only valid days with one value per group.
class HolderSeries {
  HolderSeries({
    required this.coin,
    required this.form,
    required List<HolderDay> days,
  }) : days = List.unmodifiable(_normalized(days, form.groups.length));

  final HolderCoin coin;
  final HolderForm form;
  final List<HolderDay> days;

  /// Valid days of [count] values, ascending; on a repeated day the last one
  /// given wins.
  static List<HolderDay> _normalized(List<HolderDay> days, int count) {
    final byDay = <DateTime, HolderDay>{
      for (final d in days)
        if (d.isValid && d.values.length == count) d.day: d,
    };
    return byDay.values.toList()..sort((a, b) => a.day.compareTo(b.day));
  }

  /// The newest day, or null without days.
  HolderDay? get latest => days.isEmpty ? null : days.last;

  /// This series with [newer] added, [newer] winning on the same day
  /// (incremental loads, research D5).
  HolderSeries merge(List<HolderDay> newer) =>
      HolderSeries(coin: coin, form: form, days: [...days, ...newer]);

  static const int _version = 1;

  Map<String, Object?> toJson() => {
        'v': _version,
        'coin': coin.name,
        'form': form.name,
        'days': [
          for (final d in days) [_date(d.day), ...d.values],
        ],
      };

  static String _date(DateTime day) => '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  /// Null for another version, coin or form, or when `days` is not a list;
  /// rows with a bad date, the wrong number of values or a bad value are
  /// left out.
  static HolderSeries? fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['v'] != _version) {
      return null;
    }
    final coin = HolderCoin.values.asNameMap()[json['coin']];
    final form = HolderForm.values.asNameMap()[json['form']];
    final rows = json['days'];
    if (coin == null || form == null || rows is! List) {
      return null;
    }
    final days = <HolderDay>[];
    for (final row in rows) {
      if (row is! List || row.isEmpty || row.first is! String) {
        continue;
      }
      final parsed = DateTime.tryParse('${row.first}T00:00:00Z');
      final values = [
        for (final v in row.skip(1))
          if (v is num) v.toDouble(),
      ];
      if (parsed != null && values.length == row.length - 1) {
        days.add(HolderDay(parsed, values));
      }
    }
    return HolderSeries(coin: coin, form: form, days: days);
  }

  @override
  bool operator ==(Object other) =>
      other is HolderSeries &&
      other.coin == coin &&
      other.form == form &&
      other.days.length == days.length &&
      [for (var i = 0; i < days.length; i++) other.days[i] == days[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(coin, form, Object.hashAll(days));
}
