# Time and celestial positions

[中文](time-and-positions.md) | [English](time-and-positions.en.md) · [Documentation](README.en.md)

## Runnable example

[positions.dart](https://github.com/RedSC1/dart-ephemeris-lite/blob/main/example/positions.dart)

```sh
dart run example/positions.dart
```

<!-- example: example/positions.dart -->
```dart
import 'package:ephemeris_lite/ephemeris_lite.dart';

void main() {
  final time = JulianTime.fromTT(2451545.0);
  final geometric = planetHeliocentricState(
    Planet.mars,
    time.jdTT,
    accuracy: Accuracy.mid,
  );
  print('Heliocentric J2000 [AU]: ${geometric.position}');
  print('Analytic velocity [AU/day]: ${geometric.velocity}');
  final apparent = apparentBodyState(
    SkyBody.mars,
    time.jdTT,
    options: const ApparentOptions(
      frame: SkyFrame.trueOfDate,
      accuracy: Accuracy.accurate,
    ),
  );
  print('Apparent longitude [deg]: ${apparent.longitudeDeg}');
  print('Longitude rate [deg/day]: ${apparent.longitudeSpeedDegPerDay}');
}
```

## Choose a time scale first

Fixed-offset lunar calendar days normally start at local midnight in UTC plus
the offset. The first local midnight at or after nominal UTC JD
`utcBoundaryEndJd` switches permanently to UT1 plus the same offset.
A very late cutoff can extend the last UTC day across several UT1 days.
The affected lunar month can have fewer than 29 civil dates; use the returned month length.
The default (2792177.992973713) is precomputed from the built-in model's
first future one-hour crossing. Use positive infinity to keep UTC.
Choosing once per midnight prevents the date from moving backwards. In event
tables, `assignedCivilDayNumber` follows the calendar; `localCivilDayNumber`
still follows the clock. General time conversions, mean-solar boundaries and
historical assignments are unchanged.

Represent a fixed-offset civil time with `ZonedTime`, then convert to `JulianTime`. Geometric/apparent positions and general sky-event searches use `jdTT`. Instant-to-calendar conversion and horizontal coordinates accept `jdUT1`; fixed clock boundaries use UTC plus the clock offset internally, while mean-solar-meridian boundaries use UT1 plus the longitude offset. Historical calendar assignments are unchanged. Do not interchange bare numbers.

An existing `ZonedTime` can be displayed directly in another fixed offset with
`clock.toZonedTime(480)` or `clock.toUtc()`. Both preserve the physical instant;
fixed offsets do not apply daylight-saving rules.

`JulianTime.fromTT` and `fromUT1` use the built-in Delta-T model. `fromUTC`
first derives TT from the historical TAI-UTC value and then estimates UT1 with
Delta T. `fromValues` accepts external TT, UT1 and Delta T in seconds and checks
consistency. `JulianTime` exposes `jdTT`, `jdUT1`, `jdUTC`, and
`deltaTSeconds`.

The runtime includes historical UTC frequency adjustments for 1960–1971 and
IERS leap-second steps from 1972 onward. Earlier dates use `UTC≈UT1`. The table
is current through IERS Bulletin C 72 (July 2026), expires on 2027-06-28, and
retains the last known `TAI-UTC=37s` until updated. Daily EOP products such as
`finals2000A` are not bundled, so the result is not sub-millisecond DUT1.

The 1962–2025 annual Delta-T knots are derived from the January 1 values of
the IERS 20 C04 daily UT1-UTC series. The package stores only those annual
knots, not the complete C04 file, so values within each year remain compact
interpolation estimates.

Before 1953, the historical Delta-T model includes the DE441 lunar tidal
acceleration correction (−25.936″/century²), with a smooth 1950–1953 join
to the annual knots. The annual model before 2026 is unchanged. The future
model uses a 200-year Hermite bridge from the 2026-12-17 IERS Bulletin A
forecast to the anchored 1500-year and 18.613-year periodic model. Date
frames now use the Vondrák 2011 model's own mean obliquity with IAU 2000B
nutation and a consistent CIO/equation-of-origins sidereal time (GAST = ERA − EO).
See [native core synchronization](native-core-sync.md).

`DateTime` is imported by timestamp, not by reinterpreting civil fields. Civil dates use the hybrid Julian/Gregorian calendar with the 1582-10-15 cutover and astronomical year numbering (0 = 1 BCE). Use `ZonedTime` to validate dates; low-level `julianDay` permits day-overflow normalization.

## Geometric versus apparent positions

| Result | Center/frame | Units |
| --- | --- | --- |
| `earthState`, `planetHeliocentricState` | Heliocentric, mean J2000 ecliptic/equinox | AU, AU/day |
| `moonState` | Geocentric, same frame | km, km/day |
| `moonHeliocentricState`, `embState` | Heliocentric, same frame | AU, AU/day |
| `apparentBodyPosition`, `apparentBodyState` | Geocentric, selected ecliptic/equatorial frame | Degrees, AU; rates in degrees/day and AU/day |

Geometric velocities are analytic series derivatives; apparent velocities are finite differences of the full correction chain. Direction interfaces return dimensionless vectors and daily derivatives, not linear velocities.

`SkyFrame.j2000` means mean J2000 ecliptic/equinox, not ICRS. `meanOfDate` and `trueOfDate` select mean and true date frames. Apparent positions default to light time, aberration and solar deflection, without multi-body deflection or Shapiro delay.

## Accuracy and range

Position accuracy defaults to `Accuracy.accurate`; the three tiers use offline-prepared coefficient prefixes. Full means all coefficients published in this package, not the complete original VSOP2013/ELP tables. There is no global mutable accuracy setting.

The ordinary models target roughly −6000 through 10000, but errors vary by body and epoch; computable range is not a uniform accuracy guarantee. Pluto represents its system barycenter and is recommended for 1600–2200, with a coarse outer model and blending outside that interval. Future ΔT includes an experimental fit.

Solar-term and lunar-phase tiers additionally change models and solvers; see [events and solar time](qi-shuo-solar-time.en.md).
