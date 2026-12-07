import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/models/moon_phase.dart';
import 'package:flutter_test/flutter_test.dart';

/// The recorded U.S. Naval Observatory table of new and full moons,
/// 2009-2040 (023 research D3).
List<MoonPhaseEvent> _recorded() {
  final json = jsonDecode(
    File('test/models/fixtures/moon_phases_2009_2040.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return [
    for (final e in json['events'] as List<dynamic>)
      MoonPhaseEvent(
        phase: (e as Map<String, dynamic>)['phase'] == 'new'
            ? MoonPhase.newMoon
            : MoonPhase.fullMoon,
        time: DateTime.parse(e['utc'] as String),
      ),
  ];
}

void main() {
  group('C1: against the recorded table', () {
    test('every new and full moon of 2009-2040 within 10 minutes', () {
      final recorded = _recorded();
      final computed = moonPhaseEvents(DateTime.utc(2009), DateTime.utc(2041));
      expect(recorded, hasLength(791));
      expect(computed, hasLength(recorded.length));
      var worst = Duration.zero;
      DateTime? worstAt;
      for (var i = 0; i < recorded.length; i++) {
        expect(computed[i].phase, recorded[i].phase,
            reason: 'event $i at ${recorded[i].time}');
        final diff = computed[i].time.difference(recorded[i].time).abs();
        if (diff > worst) {
          worst = diff;
          worstAt = recorded[i].time;
        }
      }
      expect(
        worst,
        lessThanOrEqualTo(const Duration(minutes: 10)),
        reason: 'largest difference $worst at $worstAt',
      );
    });

    test('Meeus example 49.a: the new moon of February 1977', () {
      // JDE 2443192.65118 = 1977-02-18 03:37:42 TD; ΔT is the clamped value
      // of 2005 for that year.
      final utc = moonPhaseMoment(-283);
      final tt = utc.add(
        Duration(milliseconds: (deltaTSeconds(2005) * 1000).round()),
      );
      expect(
        tt.difference(DateTime.utc(1977, 2, 18, 3, 37, 42)).abs(),
        lessThanOrEqualTo(const Duration(seconds: 1)),
      );
    });
  });

  group('C2: order, alternation and spacing', () {
    test('over 1990-2060', () {
      final events = moonPhaseEvents(DateTime.utc(1990), DateTime.utc(2060));
      expect(events.length, greaterThan(1700));
      for (var i = 1; i < events.length; i++) {
        final a = events[i - 1];
        final b = events[i];
        expect(b.time.isAfter(a.time), isTrue, reason: '$a then $b');
        expect(b.phase, isNot(a.phase), reason: '$a then $b');
        final half = b.time.difference(a.time).inMinutes / 1440;
        expect(half, inInclusiveRange(13.5, 16.0), reason: '$a then $b');
        if (i >= 2) {
          final whole = b.time.difference(events[i - 2].time).inMinutes / 1440;
          expect(whole, inInclusiveRange(29.2, 29.9), reason: '$a then $b');
        }
      }
    });

    test('times are UTC', () {
      for (final e in moonPhaseEvents(DateTime.utc(2026), DateTime.utc(2027))) {
        expect(e.time.isUtc, isTrue);
      }
    });
  });

  group('C3: span bounds', () {
    final events = moonPhaseEvents(DateTime.utc(2026), DateTime.utc(2027));
    final first = events.first;

    test('an event exactly at from is included, at to is not', () {
      expect(moonPhaseEvents(first.time, DateTime.utc(2027)).first, first);
      final upTo = moonPhaseEvents(DateTime.utc(2025, 12), first.time);
      expect(upTo, isNot(contains(first)));
    });

    test('to at or before from gives none', () {
      expect(moonPhaseEvents(DateTime.utc(2027), DateTime.utc(2027)), isEmpty);
      expect(moonPhaseEvents(DateTime.utc(2027), DateTime.utc(2026)), isEmpty);
    });

    test('adjacent spans add up', () {
      final b = events[5].time;
      expect(
        [
          ...moonPhaseEvents(DateTime.utc(2026), b),
          ...moonPhaseEvents(b, DateTime.utc(2027)),
        ],
        events,
      );
    });

    test('a span of a few hours around an event', () {
      final around = moonPhaseEvents(
        first.time.subtract(const Duration(hours: 1)),
        first.time.add(const Duration(hours: 1)),
      );
      expect(around, [first]);
    });

    test('local DateTime bounds mean the same moments', () {
      expect(
        moonPhaseEvents(DateTime.utc(2026).toLocal(), DateTime.utc(2027)),
        events,
      );
    });
  });

  group('C4: moonPhaseIn', () {
    final e =
        moonPhaseEvents(DateTime.utc(2026, 3), DateTime.utc(2026, 4)).first;

    test('the event of the span, with the same bounds', () {
      expect(
        moonPhaseIn(e.time, e.time.add(const Duration(days: 1))),
        e,
      );
      expect(
        moonPhaseIn(e.time.subtract(const Duration(days: 1)), e.time),
        isNull,
      );
    });

    test('null for a span without an event', () {
      expect(
        moonPhaseIn(
          e.time.add(const Duration(days: 1)),
          e.time.add(const Duration(days: 5)),
        ),
        isNull,
      );
    });
  });

  group('C5 and model', () {
    test('deltaTSeconds follows the polynomial and is clamped', () {
      // 62.92 + 0.32217 × 10 + 0.005589 × 100.
      expect(deltaTSeconds(2010), closeTo(66.7006, 1e-9));
      expect(deltaTSeconds(2000), deltaTSeconds(2005));
      expect(deltaTSeconds(2026), closeTo(75.075, 0.01));
      expect(deltaTSeconds(1990), deltaTSeconds(2005));
      expect(deltaTSeconds(2080), deltaTSeconds(2050));
    });

    test('MoonPhaseEvent equality', () {
      final t = DateTime.utc(2026, 1, 3, 10, 2);
      expect(
        MoonPhaseEvent(phase: MoonPhase.fullMoon, time: t),
        MoonPhaseEvent(phase: MoonPhase.fullMoon, time: t),
      );
      expect(
        MoonPhaseEvent(phase: MoonPhase.fullMoon, time: t).hashCode,
        MoonPhaseEvent(phase: MoonPhase.fullMoon, time: t).hashCode,
      );
      expect(
        MoonPhaseEvent(phase: MoonPhase.fullMoon, time: t),
        isNot(MoonPhaseEvent(phase: MoonPhase.newMoon, time: t)),
      );
    });

    test('pure: the same answer twice, no I/O needed', () {
      expect(
        moonPhaseEvents(DateTime.utc(2030), DateTime.utc(2031)),
        moonPhaseEvents(DateTime.utc(2030), DateTime.utc(2031)),
      );
    });
  });
}
