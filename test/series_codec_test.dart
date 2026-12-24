import 'dart:typed_data';

import 'package:ephemeris_lite/src/generated/series.dart';
import 'package:test/test.dart';

// Fingerprints of JS 1db2e60 decoded binary64 values, row-major, little-endian.
(int, int) fingerprint(Iterable values) {
  final bytes = ByteData(8);
  var hash = 0, count = 0;
  void visit(Iterable items) {
    for (final x in items) {
      if (x is Iterable) {
        visit(x);
        continue;
      }
      bytes.setFloat64(0, x == 0 ? 0 : x as double, Endian.little);
      for (var i = 0; i < 8; i++) {
        hash = (hash * 31 + bytes.getUint8(i)) & 0xffffffff;
      }
      count++;
    }
  }

  visit(values);
  return (count, hash);
}

void main() {
  test(
    'all decoded coefficients agree with JS including lunar phase dependencies',
    () {
      expect(fingerprint(mercurySeries), (2103, 1469042740), reason: 'mercury');
      expect(fingerprint(venusSeries), (1173, 3240726112), reason: 'venus');
      expect(fingerprint(earthSeries), (2733, 2838860850), reason: 'earth');
      expect(fingerprint(marsSeries), (3354, 2833186806), reason: 'mars');
      expect(fingerprint(jupiterSeries), (4623, 942206710), reason: 'jupiter');
      expect(fingerprint(saturnSeries), (7230, 3255045766), reason: 'saturn');
      expect(fingerprint(uranusSeries), (3612, 2281160842), reason: 'uranus');
      expect(fingerprint(neptuneSeries), (1263, 4092852687), reason: 'neptune');
      expect(fingerprint(plutoFallback), (
        4032,
        327755034,
      ), reason: 'plutoFallback');
      expect(fingerprint(plutoNear), (1155, 963210475), reason: 'plutoNear');
      expect(fingerprint([moonL, moonB, moonR]), (
        3723,
        3484801943,
      ), reason: 'moon');
      expect(fingerprint(moonArguments), (
        6104,
        214894758,
      ), reason: 'arguments');
    },
  );
}
