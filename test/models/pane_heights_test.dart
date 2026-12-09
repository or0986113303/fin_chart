import 'package:fin_chart/models/pane_heights.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:flutter_test/flutter_test.dart';

/// Today's rule before 028: the sub-panes together take this share.
double _legacyTotal(int n) => n <= 0
    ? 0
    : (0.1 + 0.2 * n) < 0.5
        ? 0.1 + 0.2 * n
        : 0.5;

double _sum(List<double> xs) => xs.fold(0.0, (a, b) => a + b);

const _subKinds = [
  ChartPane.volume,
  ChartPane.delta,
  ChartPane.rsi,
  ChartPane.macd,
  ChartPane.mvrv,
  ChartPane.stablecoins,
];

void main() {
  group('limits', () {
    test('are the owner answer (FR-002)', () {
      expect(PaneHeights.priceMin, 0.30);
      expect(PaneHeights.priceMax, 0.90);
      expect(PaneHeights.subMin, 0.08);
      expect(PaneHeights.subMax, 0.50);
    });
  });

  group('PaneHeights', () {
    test('empty has no shares and is valid', () {
      expect(PaneHeights.empty.shares, isEmpty);
      expect(PaneHeights.empty.isValid, isTrue);
    });

    test('shares cannot be changed from outside', () {
      final h = PaneHeights({ChartPane.rsi: 0.2});
      expect(() => h.shares[ChartPane.rsi] = 0.3, throwsUnsupportedError);
    });

    test('isValid: within the sub-pane limits, finite, no price key', () {
      expect(PaneHeights({ChartPane.rsi: 0.08}).isValid, isTrue);
      expect(PaneHeights({ChartPane.rsi: 0.5}).isValid, isTrue);
      expect(PaneHeights({ChartPane.rsi: 0.079}).isValid, isFalse);
      expect(PaneHeights({ChartPane.rsi: 0.501}).isValid, isFalse);
      expect(PaneHeights({ChartPane.rsi: double.nan}).isValid, isFalse);
      expect(PaneHeights({ChartPane.rsi: double.infinity}).isValid, isFalse);
      expect(PaneHeights({ChartPane.price: 0.5}).isValid, isFalse);
    });

    test('withShown sets the shown kinds and keeps the others', () {
      final h = PaneHeights({ChartPane.rsi: 0.2, ChartPane.mvrv: 0.1});
      final next = h.withShown(
        [ChartPane.volume, ChartPane.rsi],
        [0.15, 0.25],
      );
      expect(next.shares, {
        ChartPane.volume: 0.15,
        ChartPane.rsi: 0.25,
        ChartPane.mvrv: 0.1,
      });
      // The original is unchanged.
      expect(h.shares, {ChartPane.rsi: 0.2, ChartPane.mvrv: 0.1});
    });

    test('value equality', () {
      expect(
        PaneHeights({ChartPane.rsi: 0.2, ChartPane.macd: 0.1}),
        PaneHeights({ChartPane.macd: 0.1, ChartPane.rsi: 0.2}),
      );
      expect(
        PaneHeights({ChartPane.rsi: 0.2}).hashCode,
        PaneHeights({ChartPane.rsi: 0.2}).hashCode,
      );
      expect(
        PaneHeights({ChartPane.rsi: 0.2}),
        isNot(PaneHeights({ChartPane.rsi: 0.21})),
      );
      expect(PaneHeights(const {}), PaneHeights.empty);
    });
  });

  group('JSON (P3)', () {
    test('round trip', () {
      final h = PaneHeights({ChartPane.rsi: 0.22, ChartPane.volume: 0.12});
      expect(h.toJson(), {
        'v': 1,
        'shares': {'rsi': 0.22, 'volume': 0.12},
      });
      expect(PaneHeights.fromJson(h.toJson()), h);
      expect(
          PaneHeights.fromJson(PaneHeights.empty.toJson()), PaneHeights.empty);
    });

    test('a share at the upper limit is read', () {
      expect(
        PaneHeights.fromJson({
          'v': 1,
          'shares': {'rsi': 0.5},
        }),
        PaneHeights({ChartPane.rsi: 0.5}),
      );
    });

    test('unreadable as a whole -> null', () {
      expect(PaneHeights.fromJson(null), isNull);
      expect(PaneHeights.fromJson('x'), isNull);
      expect(PaneHeights.fromJson(<String, Object?>{}), isNull);
      expect(
        PaneHeights.fromJson({
          'v': 2,
          'shares': <String, Object?>{},
        }),
        isNull,
      );
      expect(PaneHeights.fromJson({'v': 1, 'shares': 'rsi'}), isNull);
      expect(PaneHeights.fromJson({'v': 1}), isNull);
    });

    test('bad entries are dropped, the others kept', () {
      expect(
        PaneHeights.fromJson({
          'v': 1,
          'shares': {
            'rsi': 0.2,
            'unknown': 0.2,
            'price': 0.5,
            'macd': 'x',
            'volume': 0.9,
            'delta': 0.01,
            'mvrv': 0.1,
          },
        }),
        PaneHeights({ChartPane.rsi: 0.2, ChartPane.mvrv: 0.1}),
      );
    });
  });

  group('default shares (S1, FR-010)', () {
    test('subPaneShare is the rule before 028', () {
      for (var n = 0; n <= 6; n++) {
        expect(subPaneShare(n), closeTo(_legacyTotal(n), 1e-12), reason: '$n');
      }
    });

    test('defaultSubShare is an equal part of it', () {
      expect(defaultSubShare(0), 0);
      for (var n = 1; n <= 6; n++) {
        expect(defaultSubShare(n), closeTo(_legacyTotal(n) / n, 1e-12),
            reason: '$n');
      }
    });

    test('nothing stored resolves to the defaults', () {
      for (var n = 0; n <= 6; n++) {
        final kinds = _subKinds.take(n).toList();
        final shares = resolveSubShares(kinds, PaneHeights.empty);
        expect(shares, hasLength(n));
        for (final s in shares) {
          expect(s, closeTo(defaultSubShare(n), 1e-12));
        }
      }
    });
  });

  group('resolveSubShares (S2-S4, FR-011)', () {
    test('stored kinds use their share, others the default (S2)', () {
      final h = PaneHeights({ChartPane.rsi: 0.2});
      expect(
        resolveSubShares([ChartPane.volume, ChartPane.rsi], h),
        [closeTo(0.25, 1e-12), closeTo(0.2, 1e-12)],
      );
    });

    test('independent of the order (S4)', () {
      final h = PaneHeights({ChartPane.rsi: 0.2, ChartPane.volume: 0.1});
      final a = resolveSubShares([ChartPane.volume, ChartPane.rsi], h);
      final b = resolveSubShares([ChartPane.rsi, ChartPane.volume], h);
      expect(a, [b[1], b[0]]);
    });

    test('stored values outside the limits are clamped', () {
      final h = PaneHeights({ChartPane.rsi: 0.9, ChartPane.macd: 0.01});
      final shares = resolveSubShares([ChartPane.rsi, ChartPane.macd], h);
      expect(shares[0], closeTo(PaneHeights.subMax, 1e-12));
      expect(shares[1], closeTo(PaneHeights.subMin, 1e-12));
    });

    test('a sum above 70 % is scaled to exactly 70 % (S3)', () {
      final h = PaneHeights({
        ChartPane.rsi: 0.4,
        ChartPane.macd: 0.4,
        ChartPane.volume: 0.2,
      });
      final kinds = [ChartPane.volume, ChartPane.rsi, ChartPane.macd];
      final shares = resolveSubShares(kinds, h);
      expect(_sum(shares), closeTo(0.70, 1e-12));
      // The parts above the lower limit keep their proportions.
      expect(
        (shares[1] - PaneHeights.subMin) / (shares[0] - PaneHeights.subMin),
        closeTo((0.4 - 0.08) / (0.2 - 0.08), 1e-9),
      );
      // The stored value is unchanged.
      expect(h.shares[ChartPane.rsi], 0.4);
    });

    test('scaling never takes a share below 8 %', () {
      final h = PaneHeights({
        ChartPane.rsi: 0.5,
        ChartPane.macd: 0.5,
        ChartPane.volume: 0.08,
      });
      final shares = resolveSubShares(
          [ChartPane.volume, ChartPane.rsi, ChartPane.macd], h);
      expect(_sum(shares), closeTo(0.70, 1e-12));
      expect(shares[0], closeTo(0.08, 1e-12));
      for (final s in shares) {
        expect(s, greaterThanOrEqualTo(PaneHeights.subMin - 1e-12));
      }
    });

    test('six enlarged sub-panes fit, none under 8 %', () {
      final h = PaneHeights({for (final k in _subKinds) k: 0.5});
      final shares = resolveSubShares(_subKinds, h);
      expect(_sum(shares), closeTo(0.70, 1e-12));
      for (final s in shares) {
        expect(s, greaterThanOrEqualTo(PaneHeights.subMin - 1e-12));
        expect(s, closeTo(0.70 / 6, 1e-12));
      }
    });

    test('one sub-pane at 8 % is raised to 10 % (price at most 90 %)', () {
      final h = PaneHeights({ChartPane.rsi: 0.08});
      expect(resolveSubShares([ChartPane.rsi], h), [closeTo(0.10, 1e-12)]);
      // Two at 8 % already leave the price pane at 84 %.
      expect(
        resolveSubShares(
          [ChartPane.rsi, ChartPane.macd],
          PaneHeights({ChartPane.rsi: 0.08, ChartPane.macd: 0.08}),
        ),
        [closeTo(0.08, 1e-12), closeTo(0.08, 1e-12)],
      );
    });

    test('a price key in a value is ignored', () {
      final h = PaneHeights({ChartPane.price: 0.5});
      expect(resolveSubShares([ChartPane.rsi], h), [closeTo(0.3, 1e-12)]);
    });
  });

  group('resizeBorder (B1, B2, L1-L3)', () {
    // Price on top, then two sub-panes: 50 %, 25 %, 25 %.
    const shares = [0.5, 0.25, 0.25];
    const isPrice = [true, false, false];

    test('moves only the two neighbours (B1, L3)', () {
      // Price / first sub-pane border moved up by 10 %.
      expect(resizeBorder(shares, isPrice, 0, -0.1),
          [closeTo(0.4, 1e-12), closeTo(0.35, 1e-12), 0.25]);
      // The border between the two sub-panes moved down by 5 %.
      expect(resizeBorder(shares, isPrice, 1, 0.05),
          [0.5, closeTo(0.30, 1e-12), closeTo(0.20, 1e-12)]);
    });

    test('a sub-pane above the price pane', () {
      // Sub-pane on top, price, sub-pane.
      final out = resizeBorder([0.25, 0.5, 0.25], [false, true, false], 0, 0.1);
      expect(out, [closeTo(0.35, 1e-12), closeTo(0.4, 1e-12), 0.25]);
    });

    test('stops at the price lower limit (B2)', () {
      final out = resizeBorder(shares, isPrice, 0, -0.5);
      expect(out[0], closeTo(PaneHeights.priceMin, 1e-12));
      expect(out[1], closeTo(0.45, 1e-12));
    });

    test('stops at the sub-pane upper limit before the price limit', () {
      final out = resizeBorder([0.7, 0.15, 0.15], isPrice, 0, -0.6);
      // The sub-pane may grow to 50 % only; the price pane is then 35 %.
      expect(out[1], closeTo(PaneHeights.subMax, 1e-12));
      expect(out[0], closeTo(0.35, 1e-12));
    });

    test('stops at the sub-pane lower limit', () {
      final out = resizeBorder(shares, isPrice, 1, 0.5);
      expect(out[2], closeTo(PaneHeights.subMin, 1e-12));
      expect(out[1], closeTo(0.42, 1e-12));
      final up = resizeBorder(shares, isPrice, 1, -0.5);
      expect(up[1], closeTo(PaneHeights.subMin, 1e-12));
    });

    test('stops at the price upper limit', () {
      final out = resizeBorder([0.8, 0.2], [true, false], 0, 0.5);
      // The sub-pane would allow 8 %, but the price pane stops at 90 %.
      expect(out[0], closeTo(PaneHeights.priceMax, 1e-12));
      expect(out[1], closeTo(0.10, 1e-12));
    });

    test('back from a limit moves at once', () {
      final atLimit = resizeBorder(shares, isPrice, 0, -0.5);
      final back = resizeBorder(shares, isPrice, 0, -0.19);
      expect(back[0], closeTo(0.31, 1e-12));
      expect(atLimit[0], lessThan(back[0]));
    });

    test('the sum stays one (L2)', () {
      for (final delta in [-1.0, -0.3, -0.01, 0.0, 0.01, 0.3, 1.0]) {
        for (var border = 0; border < 2; border++) {
          final out = resizeBorder(shares, isPrice, border, delta);
          expect(_sum(out), closeTo(1, 1e-12), reason: '$border $delta');
          for (var i = 0; i < out.length; i++) {
            final lo = isPrice[i] ? PaneHeights.priceMin : PaneHeights.subMin;
            final hi = isPrice[i] ? PaneHeights.priceMax : PaneHeights.subMax;
            expect(out[i], inInclusiveRange(lo - 1e-12, hi + 1e-12));
          }
        }
      }
    });

    test('a border index outside the panes changes nothing', () {
      expect(resizeBorder(shares, isPrice, 2, 0.1), shares);
      expect(resizeBorder(shares, isPrice, -1, 0.1), shares);
    });

    test('a non-finite delta changes nothing', () {
      expect(resizeBorder(shares, isPrice, 0, double.nan), shares);
    });
  });
}
