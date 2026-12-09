import 'package:fin_chart/models/holder_supply.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _d(int day) => DateTime.utc(2026, 11, day);

void main() {
  group('HolderCoin', () {
    test('fromAsset knows btc and eth only (research D8)', () {
      expect(HolderCoin.fromAsset('btc'), HolderCoin.btc);
      expect(HolderCoin.fromAsset('eth'), HolderCoin.eth);
      expect(HolderCoin.fromAsset('wbtc'), isNull);
      expect(HolderCoin.fromAsset('steth'), isNull);
      expect(HolderCoin.fromAsset('sol'), isNull);
      expect(HolderCoin.fromAsset(null), isNull);
    });

    test('ETH supports the holding-time form only (research D4)', () {
      expect(HolderCoin.btc.supports(HolderForm.holdingTime), isTrue);
      expect(HolderCoin.btc.supports(HolderForm.holdingAmount), isTrue);
      expect(HolderCoin.eth.supports(HolderForm.holdingTime), isTrue);
      expect(HolderCoin.eth.supports(HolderForm.holdingAmount), isFalse);
    });
  });

  group('HolderForm groups', () {
    test('two holding-time groups, five amount groups, in display order', () {
      expect(HolderForm.holdingTime.groups,
          [HolderGroup.moreThanYear, HolderGroup.lessThanYear]);
      expect(HolderForm.holdingAmount.groups, [
        HolderGroup.under1,
        HolderGroup.from1To10,
        HolderGroup.from10To100,
        HolderGroup.from100To1k,
        HolderGroup.atLeast1k,
      ]);
    });

    test('every group of a form has its own colour', () {
      for (final form in HolderForm.values) {
        final colours = {for (final g in form.groups) g.color};
        expect(colours, hasLength(form.groups.length), reason: '$form');
      }
    });
  });

  group('HolderDay', () {
    test('valid: a UTC midnight and finite values at least zero', () {
      expect(HolderDay(_d(1), const [1, 2]).isValid, isTrue);
      expect(HolderDay(_d(1), const [0, 0]).isValid, isTrue);
      expect(
          HolderDay(DateTime.utc(2026, 11, 1, 5), const [1]).isValid, isFalse);
      expect(HolderDay(DateTime(2026, 11, 1), const [1]).isValid, isFalse);
      expect(HolderDay(_d(1), const [-1, 2]).isValid, isFalse);
      expect(HolderDay(_d(1), const [double.nan]).isValid, isFalse);
      expect(HolderDay(_d(1), const []).isValid, isFalse);
    });

    test('value equality', () {
      expect(HolderDay(_d(1), const [1, 2]), HolderDay(_d(1), const [1, 2]));
      expect(HolderDay(_d(1), const [1, 2]),
          isNot(HolderDay(_d(1), const [1, 3])));
    });
  });

  group('HolderSeries', () {
    HolderSeries time(List<HolderDay> days) => HolderSeries(
          coin: HolderCoin.btc,
          form: HolderForm.holdingTime,
          days: days,
        );

    test('days are sorted, unique and valid for the form', () {
      final s = time([
        HolderDay(_d(3), const [3, 3]),
        HolderDay(_d(1), const [1, 1]),
        HolderDay(_d(1), const [9, 9]),
        HolderDay(_d(2), const [2]),
        HolderDay(_d(4), const [-4, 4]),
      ]);
      expect(s.days, [
        HolderDay(_d(1), const [9, 9]),
        HolderDay(_d(3), const [3, 3]),
      ]);
      expect(s.latest, HolderDay(_d(3), const [3, 3]));
      expect(time(const []).latest, isNull);
    });

    test('merge: the newer days win on the same day', () {
      final s = time([
        HolderDay(_d(1), const [1, 1]),
        HolderDay(_d(2), const [2, 2]),
      ]).merge([
        HolderDay(_d(2), const [20, 20]),
        HolderDay(_d(3), const [3, 3]),
      ]);
      expect(s.days.map((d) => d.values.first), [1, 20, 3]);
      expect(s.coin, HolderCoin.btc);
      expect(s.form, HolderForm.holdingTime);
    });

    test('JSON round trip', () {
      final s = time([
        HolderDay(_d(1), const [14180396.8, 5742351.9]),
        HolderDay(_d(2), const [14181000, 5741700]),
      ]);
      final json = s.toJson();
      expect(json['v'], 1);
      expect(json['coin'], 'btc');
      expect(json['form'], 'holdingTime');
      expect(
          (json['days']! as List).first, ['2026-11-01', 14180396.8, 5742351.9]);
      expect(HolderSeries.fromJson(json), s);
    });

    test('unreadable as a whole -> null', () {
      final good = time([
        HolderDay(_d(1), const [1, 1])
      ]).toJson();
      expect(HolderSeries.fromJson(null), isNull);
      expect(HolderSeries.fromJson('x'), isNull);
      expect(HolderSeries.fromJson({...good, 'v': 2}), isNull);
      expect(HolderSeries.fromJson({...good, 'coin': 'sol'}), isNull);
      expect(HolderSeries.fromJson({...good, 'form': 'other'}), isNull);
      expect(HolderSeries.fromJson({...good, 'days': 'x'}), isNull);
    });

    test('bad rows are left out, the others kept', () {
      final json = {
        'v': 1,
        'coin': 'btc',
        'form': 'holdingTime',
        'days': [
          ['2026-11-01', 1, 1],
          ['not a date', 1, 1],
          ['2026-11-02', 1],
          ['2026-11-03', -1, 1],
          ['2026-11-04', 'x', 1],
          'row',
          ['2026-11-05', 5, 5],
        ],
      };
      expect(
          HolderSeries.fromJson(json)!.days.map((d) => d.day), [_d(1), _d(5)]);
    });
  });
}
