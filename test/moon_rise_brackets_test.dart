import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

void main() {
  test(
    'moon day results retain exact roots, two rises and near-tangent events',
    () {
      // Frozen ordinary-path JS/Dart comparison at baseline 704272c.
      const cases = [
        (
          2460409.5,
          Observer(latitudeDeg: 39.9, longitudeDeg: 116.4, heightMeters: 40),
          BodyVisibilityOptions(),
          AltitudeState.crosses,
          <List<double>>[
            [2460410.4318908495],
            [2460409.9822681653],
            [2460409.6923671914],
            [2460410.210746154],
          ],
        ),
        (
          625295.0,
          Observer(latitudeDeg: -30, longitudeDeg: -73),
          BodyVisibilityOptions(limb: DiscLimb.lower, refraction: false),
          AltitudeState.crosses,
          <List<double>>[
            [625295.1069222393],
            [625295.6911163565],
            [625295.4017368406],
            [625295.9196909715],
          ],
        ),
        (
          5008295.0,
          Observer(latitudeDeg: 60, longitudeDeg: 170),
          BodyVisibilityOptions(
            limb: DiscLimb.center,
            horizonDegrees: 1.8,
            apparent: ApparentOptions(accuracy: Accuracy.fast),
          ),
          AltitudeState.crosses,
          <List<double>>[
            [5008295.958403777],
            [5008295.372531828],
            [5008295.141958955],
            [5008295.658315304],
          ],
        ),
        (
          2461212.0,
          Observer(latitudeDeg: -80, longitudeDeg: 0),
          BodyVisibilityOptions(),
          AltitudeState.crosses,
          <List<double>>[
            [2461212.0594731807, 2461212.9898149935],
            [2461212.407198413],
            [2461212.2131537944],
            [2461212.728477503],
          ],
        ),
        (
          2460344.5,
          Observer(latitudeDeg: -65, longitudeDeg: 0),
          BodyVisibilityOptions(
            limb: DiscLimb.lower,
            refraction: false,
            // Slightly below the extremum to avoid testing rounding at
            // an exactly double root across JIT, AOT and JavaScript.
            horizonDegrees: -.943528,
          ),
          AltitudeState.tangent,
          <List<double>>[
            [],
            [],
            [2460344.786999516],
            [2460345.305482921],
          ],
        ),
        (
          2460344.5,
          Observer(latitudeDeg: -65, longitudeDeg: 0),
          BodyVisibilityOptions(
            limb: DiscLimb.lower,
            refraction: false,
            horizonDegrees: -.9435174914586638,
          ),
          AltitudeState.crosses,
          <List<double>>[
            [2460345.3019170277],
            [2460345.301601014],
            [2460344.786999516],
            [2460345.305482921],
          ],
        ),
      ];
      for (final (jd, observer, options, state, expected) in cases) {
        final r = bodyRiseSetForDay(
          SkyBody.moon,
          jd,
          observer,
          options: options,
        );
        expect(r.altitudeState, state);
        final actual = [r.rises, r.sets, r.upperTransits, r.lowerTransits];
        for (var i = 0; i < 4; i++) {
          expect(actual[i].length, expected[i].length, reason: '$jd $i');
          for (var j = 0; j < actual[i].length; j++) {
            expect(
              (actual[i][j].jdUT1 - expected[i][j]) * 86400,
              closeTo(0, .001),
              reason: '$jd $i',
            );
          }
        }
      }
      final cutoff = bodyRiseSetForDay(
        SkyBody.moon,
        2460409.5,
        const Observer(
          latitudeDeg: 39.9,
          longitudeDeg: 116.4,
          heightMeters: 40,
        ),
        options: const BodyVisibilityOptions(
          limb: DiscLimb.center,
          refraction: true,
          horizonDegrees: -.8,
        ),
      );
      expect(cutoff.altitudeState, AltitudeState.notFound);
      expect(cutoff.rises.length + cutoff.sets.length, 0);
      expect(cutoff.upperTransits.length + cutoff.lowerTransits.length, 2);
    },
  );
}
