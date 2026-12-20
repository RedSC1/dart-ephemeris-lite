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
oracle agrees within 0.011 s). The existing PMO path-width known-discrepancy
skip is unchanged.

## Local experiments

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
maximum shift at remote epochs. The test samples were already-detected events,
not all candidate months. This promising alternative is not enabled yet.

An experimental port of the native nine-point lunar altitude bracket fit
tested 24 windows (six latitudes −65° to 80°, four dates, upper limb with
refraction). Sixteen were admitted, eight declined, no count difference
among admitted windows, and maximum time shift 0.000282 s after exact
residual evaluation. Candidate bracket/root work took 166 ms, compared with
1307 ms for 24 original API calls, but excluded transits, extrema and the
declined full searches. This is a bracket-only observation, not an end-to-end
speedup. The C++ native fast predictor does not admit semi-analytic sources;
the existing lite full-day search remains in use pending broader validation.

No new numerical file backends or solar-system barycentric model have been
added. The lightweight apparent-position chain is still heliocentric rather
than a full replacement with native barycentric observer geometry.
