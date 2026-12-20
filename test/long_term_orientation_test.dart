import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

void main() {
  test('Vondrak obliquity and sidereal time agree with Taiyin 1.4.0', () {
    const rows = [
      [-470455.0, .42241705486251041, 3.8573231867678537, 3.857262159861325],
      [1000000.0, .41749748310106233, 3.6572863225867942, 3.65733784055988],
      [1721423.5, .41355300938261297, 1.7153387885383433, 1.7154174582999842],
      [2451545.0, .4090926006054314, 4.8949612937405176, 4.894899324223184],
      [2460409.25, .40903749258938277, 1.8759722785593616, 1.8759485419975843],
      [3912515.0, .40061278371808007, 4.9268808668712705, 4.9268552008342983],
      [5373545.0, .39544753492652168, 6.0078467912796185, 6.0078689501115656],
    ];
    for (final r in [...rows, ...rows.reversed]) {
      final jd = r[0], n = iau2000bNutation(jd);
      expect(n.meanObliquity, closeTo(r[1], 2e-15));
      expect(greenwichMeanSiderealTimeRadians(jd, jd), closeTo(r[2], 1e-11));
      expect(
        greenwichApparentSiderealTimeRadians(jd, jd, nutation: n),
        closeTo(r[3], 1e-11),
      );
    }
    for (final r in [
      [-1000.0, 25376.767224235009],
      [-720.0, 20447.47080356269],
      [0.0, 10481.710449402048],
      [1952.999, 29.999799902216367],
      [1953.0, 30.0],
    ]) {
      expect(deltaTSeconds(r[0]), closeTo(r[1], 1e-10));
    }
  });
}
