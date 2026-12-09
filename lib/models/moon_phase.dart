import 'dart:math' as math;

/// The moon phases the chart marks (023): only the new and the full moon.
enum MoonPhase { newMoon, fullMoon }

/// One new or full moon and its moment in UTC. Computed, never stored.
class MoonPhaseEvent {
  MoonPhaseEvent({required this.phase, required DateTime time})
      : time = time.toUtc();

  final MoonPhase phase;

  /// UTC, millisecond resolution.
  final DateTime time;

  @override
  bool operator ==(Object other) =>
      other is MoonPhaseEvent && other.phase == phase && other.time == time;

  @override
  int get hashCode => Object.hash(phase, time);

  @override
  String toString() =>
      'MoonPhaseEvent(${phase.name}, ${time.toIso8601String()})';
}

/// Every new and full moon with `from ≤ time < to`, in time order; empty when
/// [to] is not after [from].
List<MoonPhaseEvent> moonPhaseEvents(DateTime from, DateTime to) {
  if (!to.isAfter(from)) {
    return const [];
  }
  // Lunation number of `from`, rounded down to a half and one half earlier,
  // so the first event at or after `from` is never skipped.
  final estimate = (_julianDay(from) - _epoch) / _synodicMonth;
  var halves = (estimate * 2).floor() - 1;
  final events = <MoonPhaseEvent>[];
  while (true) {
    final k = halves / 2;
    final time = moonPhaseMoment(k);
    halves++;
    if (time.isBefore(from)) {
      continue;
    }
    if (!time.isBefore(to)) {
      return events;
    }
    events.add(
      MoonPhaseEvent(
        phase: (halves - 1).isOdd ? MoonPhase.fullMoon : MoonPhase.newMoon,
        time: time,
      ),
    );
  }
}

/// The first event with `start ≤ time < end`, or null.
MoonPhaseEvent? moonPhaseIn(DateTime start, DateTime end) {
  final events = moonPhaseEvents(start, end);
  return events.isEmpty ? null : events.first;
}

/// ΔT = Terrestrial Time − UTC in seconds for the decimal [year]: the
/// polynomial of Espenak and Meeus for 2005-2050, `year` clamped to that range
/// (023 research D2).
double deltaTSeconds(double year) {
  final t = year.clamp(2005.0, 2050.0) - 2000;
  return 62.92 + 0.32217 * t + 0.005589 * t * t;
}

/// The UTC moment of lunation [k]: an integer for a new moon, an integer plus
/// 0.5 for a full moon (k = 0 is the new moon of 2000-01-06).
///
/// Jean Meeus, *Astronomical Algorithms*, 2nd edition (1998), chapter 49
/// "Phases of the Moon": the mean phase (49.1) with the periodic terms of the
/// new or full moon and the additional corrections A1-A14, giving a Julian
/// Ephemeris Day in Terrestrial Time, minus [deltaTSeconds].
DateTime moonPhaseMoment(double k) {
  final t = k / 1236.85;
  final t2 = t * t;
  final t3 = t2 * t;
  final t4 = t3 * t;
  var jde = _epoch +
      _synodicMonth * k +
      0.00015437 * t2 -
      0.000000150 * t3 +
      0.00000000073 * t4;

  final e = 1 - 0.002516 * t - 0.0000074 * t2;
  final m = _rad(2.5534 + 29.10535670 * k - 0.0000014 * t2 - 0.00000011 * t3);
  final mp = _rad(
    201.5643 +
        385.81693528 * k +
        0.0107582 * t2 +
        0.00001238 * t3 -
        0.000000058 * t4,
  );
  final f = _rad(
    160.7108 +
        390.67050284 * k -
        0.0016118 * t2 -
        0.00000227 * t3 +
        0.000000011 * t4,
  );
  final omega =
      _rad(124.7746 - 1.56375588 * k + 0.0020672 * t2 + 0.00000215 * t3);

  final full = (k * 2).round().isOdd;
  final s = math.sin;
  // The terms that differ between the new and the full moon.
  final varying = full
      ? -0.40614 * s(mp) +
          0.17302 * e * s(m) +
          0.01614 * s(2 * mp) +
          0.01043 * s(2 * f) +
          0.00734 * e * s(mp - m) -
          0.00515 * e * s(mp + m) +
          0.00209 * e * e * s(2 * m)
      : -0.40720 * s(mp) +
          0.17241 * e * s(m) +
          0.01608 * s(2 * mp) +
          0.01039 * s(2 * f) +
          0.00739 * e * s(mp - m) -
          0.00514 * e * s(mp + m) +
          0.00208 * e * e * s(2 * m);
  // The terms both phases share.
  final shared = -0.00111 * s(mp - 2 * f) -
      0.00057 * s(mp + 2 * f) +
      0.00056 * e * s(2 * mp + m) -
      0.00042 * s(3 * mp) +
      0.00042 * e * s(m + 2 * f) +
      0.00038 * e * s(m - 2 * f) -
      0.00024 * e * s(2 * mp - m) -
      0.00017 * s(omega) -
      0.00007 * s(mp + 2 * m) +
      0.00004 * s(2 * mp - 2 * f) +
      0.00004 * s(3 * m) +
      0.00003 * s(mp + m - 2 * f) +
      0.00003 * s(2 * mp + 2 * f) -
      0.00003 * s(mp + m + 2 * f) +
      0.00003 * s(mp - m + 2 * f) -
      0.00002 * s(mp - m - 2 * f) -
      0.00002 * s(3 * mp + m) +
      0.00002 * s(4 * mp);

  // Additional corrections for all phases (planetary arguments A1-A14).
  final planetary = 0.000325 * s(_rad(299.77 + 0.107408 * k - 0.009173 * t2)) +
      0.000165 * s(_rad(251.88 + 0.016321 * k)) +
      0.000164 * s(_rad(251.83 + 26.651886 * k)) +
      0.000126 * s(_rad(349.42 + 36.412478 * k)) +
      0.000110 * s(_rad(84.66 + 18.206239 * k)) +
      0.000062 * s(_rad(141.74 + 53.303771 * k)) +
      0.000060 * s(_rad(207.14 + 2.453732 * k)) +
      0.000056 * s(_rad(154.84 + 7.306860 * k)) +
      0.000047 * s(_rad(34.52 + 27.261239 * k)) +
      0.000042 * s(_rad(207.19 + 0.121824 * k)) +
      0.000040 * s(_rad(291.34 + 1.844379 * k)) +
      0.000037 * s(_rad(161.72 + 24.198154 * k)) +
      0.000035 * s(_rad(239.56 + 25.513099 * k)) +
      0.000023 * s(_rad(331.55 + 3.592518 * k));

  jde += varying + shared + planetary;
  final year = 2000 + (jde - _j2000) / 365.25;
  final utc = jde - deltaTSeconds(year) / 86400;
  return DateTime.fromMillisecondsSinceEpoch(
    ((utc - _unixEpoch) * 86400000).round(),
    isUtc: true,
  );
}

/// The mean new moon of k = 0 (JDE), Meeus 49.1.
const double _epoch = 2451550.09766;

/// The mean synodic month in days, Meeus 49.1.
const double _synodicMonth = 29.530588861;

/// The Julian Day of 2000-01-01 12:00 TT.
const double _j2000 = 2451545.0;

/// The Julian Day of 1970-01-01 00:00 UTC.
const double _unixEpoch = 2440587.5;

double _julianDay(DateTime time) =>
    _unixEpoch + time.millisecondsSinceEpoch / 86400000;

double _rad(double degrees) => degrees * math.pi / 180;
