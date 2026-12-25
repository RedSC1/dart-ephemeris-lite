import 'dart:io';
import 'dart:typed_data';
import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';
import '../tool/pack_stars.dart' show packStars;

void main() {
  final raw = File('test/fixtures/stars.tsc1').readAsBytesSync();
  final packed = packStars(raw);
  test('TSP1 preserves every byte and Unicode aliases', () {
    final input = Uint8List.sublistView(Uint8List.fromList([0, ...packed]), 1);
    final catalog = parseTsc1Catalog(input);
    expect(catalog.bytes, orderedEquals(raw));
    expect(catalog.find('织女一')!.index, catalog.find('HIP 91262')!.index);
    expect(catalog.find('角宿一')!.canonicalId, 'spica');
  });
  test('invalid TSP1 data is rejected', () {
    for (final index in [200, 132 + 2057 * 92 + 3 * 12242, packed.length - 1]) {
      final invalid = Uint8List.fromList(packed);
      invalid[index] ^= 128;
      expect(() => parseTsc1Catalog(invalid), throwsFormatException);
    }
    expect(
      () => parseTsc1Catalog(packed.sublist(0, 132)),
      throwsFormatException,
    );
  });
}
