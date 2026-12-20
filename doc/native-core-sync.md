# Native core synchronization (unreleased)

The Dart port matches the JS lite changes and Taiyin C++ v1.4.0's fixed
Vondrák 2011 / IAU 2000B orientation: model-consistent mean obliquity,
ERA − EO sidereal time, DE441 historical tidal corrections and a smooth
1950–1953 Delta-T join. Existing modern and future Delta-T controls, fixed
J2000 coefficient axes, coefficient budgets and all precision tiers remain
unchanged. The fast-event frame projection was regenerated at its original
degree and validated against the revised frame. Both eclipse types use
1737.4 km; solar hybrid classification uses actual contact tangent points.

New native C++ fixtures cover remote epochs, mean and apparent sidereal time,
Delta-T, the 2013 hybrid and mean-radius solar/lunar contacts. Dart VM and
dart2js parity fixtures were regenerated from JS; independent DE441 controls
retain their original tolerances. The PMO 2026 first-contact comparison is
explicitly model-dependent (2.29 s difference, whereas the C++ mean-radius
oracle agrees within 0.011 s). The former PMO path-width discrepancy is
resolved below.

## Local experiments and lunar track validation

On 68 global solar eclipses the existing five-node interpolation took a
median 162 ms versus 204 ms for nine Chebyshev nodes over ±12 hours, using
three alternating runs on the same Dart VM. Maximum variant contact shift
was 0.0103 s and event types/contact presence matched. The nine-point
alternative therefore was not enabled.

For 68 modern lunar eclipses, replacing the pair evaluator before greatest
eclipse refinement with the nine-node track (keeping the cubic contact solver)
reduced median time from 123 to 98 ms, with no classification/contact change
and a maximum shift of 0.081 ms. The corresponding JS experiment also improved
320 distributed ancient/modern/future eclipse cases, but reached a 44.9 ms
maximum shift at remote epochs. The subsequent exhaustive comparison of all
197,896 supported full-moon seeds (lunations −98948 through 98947) tested
155,327 no-eclipse candidates and 38,848 eclipses, with 3,721 months rejected
by the unchanged filter. Both Dart and JS counted 11,302 total, 13,334 partial
and 14,212 penumbral eclipses. There were no missed/extra eclipses,
classification or contact-presence changes, or errors. Maximum Dart shift
was 77.8 ms in the remote maximum at lunation 94535. The summed Dart AOT
pair/solver interval time across the parallel comparison fell from 889 s
to 645 s (27.4%, excluding the common seed; not isolated wall time). The
nine-node track is now enabled only for lunar eclipses. The cubic contact
solver and solar eclipse code remain unchanged.

The native nine-point diurnal lunar bracket predictor is now adapted for
lite's semi-analytic source. It checks the original 144-step daily grid
brackets using actual altitudes and retains the existing root solver.
High-latitude, grazing, day-boundary and unusual atmosphere cases, or
unverified brackets, retain the ordinary scan. Solar and other-body
rise/set and all transit solvers are unchanged.

The complete public daily API (including both transits) was compared in
3,450 windows over approximately −5900 to +9900, covering all three
accuracy tiers and varied horizons, limbs, atmospheres and latitudes.
Dart and JS each admitted 1,962 windows and retained the ordinary scan in
1,488. All output times, event counts and altitude states matched exactly,
with no errors. An additional 339 targeted grazing, tangent, polar and
multiple-rise windows all retained the ordinary scan and matched exactly.

| Complete 3,450-window comparison | Original | Nine-point |
| --- | ---: | ---: |
| Dart altitude evaluations | 1,296,503 | 796,232 |
| Dart AOT summed evaluation time | 296.34 s | 179.53 s |
| JS altitude evaluations | 1,296,498 | 796,221 |
| JS summed evaluation time | 267.58 s | 163.39 s |

The sums are per-window measured intervals from parallel comparisons,
not isolated wall-clock benchmarks. The accepted subset used about one
third of the original evaluation time. The validation samples the
supported interval rather than enumerating every day and observer.

## Solar eclipse path width

The solar width now intersects the swept visible umbral/antumbral path
with the geodetic center-line normal at greatest eclipse, rather than
measuring the instantaneous shadow. The current Sun/Moon interpolation,
eclipse classification, maximum and contact times are unchanged.
The width calculation uses WGS84 observer geometry, the geometric solar
horizon and Taiyin's spherical geodetic route-distance convention.

The 2026-08-12 width changed from 282.267 km to 299.347 km, compared with
299.342 km from C++ v1.4.0 and the unchanged 300.3 km PMO control (5 km
tolerance). That independent control is no longer skipped.

Of 51 native semi-analytic, mean-radius comparisons, 40 produced a
finite native route width (11 extremely low-altitude cases returned NaN).
RMS difference fell from 106.47 km to 2.83 km; for the 13 finite native
results below 15° solar altitude, from 181.50 km to 4.69 km. The largest
remaining native route difference (12.30 km) was investigated using
direct native disk margins on either side of the new edges. Future
edge coordinates were aligned for the different Delta-T conventions.
An independent dense time-grid and spatial-bisection comparison of 230
central eclipses, including 30 below 15° and remote dates, differed by
at most 0.54 m. JS and Dart AOT agreed within 0.11 m in the 51-case
public comparison; non-width results were unchanged on each runtime.

Median local times for 51 complete public queries, over five alternating
runs: JS 174 → 300 ms; Dart AOT 262 → 475 ms. The swept-width result
requires additional geometric work, rather than merely optimizing the
old instantaneous calculation.

No new numerical file backends or solar-system barycentric model have been
added. The lightweight apparent-position chain is still heliocentric rather
than a full replacement with native barycentric observer geometry.
