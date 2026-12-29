import 'dart:math' as math;
import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

void main() {
  test(
    'accurate new moon in March 9900 is smooth across adjacent TT values',
    () {
      final root = solveNewMoon(
        5337044,
        accuracy: Accuracy.accurate,
        toleranceSeconds: 0.001,
      );
      final step = math
          .pow(2, -30)
          .toDouble(); // One JD step, about 80 microseconds.
      double angle(double jd) =>
          (apparentBodyPosition(SkyBody.moon, jd).longitudeDeg -
              apparentBodyPosition(SkyBody.sun, jd).longitudeDeg) *
          math.pi /
          180;
      final samples = List.generate(
        65,
        (i) => angle(root.jdTT + (i - 32) * step),
      );
      final jumps = List.generate(64, (i) => samples[i + 1] - samples[i]);
      // Same lunation as Taiyin C++ 3e8e223; Lite uses compact coefficients.
      expect(root.jdUT1, closeTo(5337041.238567125, 0.01 / 86400));
      expect(samples.first, lessThan(0));
      expect(samples.last, greaterThan(0));
      expect(jumps.reduce(math.min), greaterThan(0));
      expect(jumps.reduce(math.max), lessThan(5e-10));
    },
  );
}
