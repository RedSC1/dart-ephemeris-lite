import 'dart:io';
import 'dart:typed_data';
import 'package:ephemeris_lite/ephemeris_lite.dart';

Uint8List packStars(Uint8List raw) {
  final cat = parseTsc1Catalog(raw);
  const n = 12242, base = 132 + 2057 * 92, strings = base + 16 * n;
  final data = ByteData.sublistView(raw);
  if (raw.length != 559930 ||
      cat.starCount != 2057 ||
      cat.aliasCount != n ||
      data.getUint64(20, Endian.little) != 132 ||
      data.getUint64(28, Endian.little) != base ||
      data.getUint64(36, Endian.little) != strings) {
    throw const FormatException('Expected bright-v5 layout');
  }
  final out = Uint8List(raw.length - n * 8 + 4)..setRange(0, 132, raw);
  final view = ByteData.sublistView(out)..setUint32(0, 0x54535031);
  var p = 132;
  for (var j = 0; j < 92; j++) {
    for (var i = 132 + j; i < base; i += 92) {
      out[p++] = raw[i];
    }
  }
  final rows = List.generate(n, (i) {
    final k = base + 16 * i;
    if (i > 0 &&
        data.getUint64(k + 8, Endian.little) ==
            data.getUint64(k - 8, Endian.little)) {
      throw const FormatException('Duplicate alias hash');
    }
    return (
      data.getUint32(k, Endian.little),
      data.getUint32(k + 4, Endian.little),
    );
  })..sort((a, b) => a.$1.compareTo(b.$1));
  var prev = 0;
  for (var i = 0; i < n; i++) {
    final (offset, id) = rows[i];
    for (var j = 0; j < 4; j++) {
      out[p + i + j * n] = (offset - prev) >>> (8 * j);
      out[p + i + (4 + j) * n] = id >>> (8 * j);
    }
    prev = offset;
  }
  out.setRange(p + 8 * n, out.length - 4, raw, strings);
  var a = 1, b = 0;
  for (final byte in raw) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  view.setUint32(out.length - 4, b * 65536 + a, Endian.little);
  final check = unpackLiteStarCatalogBytes(out);
  for (var i = 0; i < raw.length; i++) {
    if (check[i] != raw[i]) throw StateError('Round-trip mismatch at $i');
  }
  return out;
}

void main(List<String> args) {
  if (args.length != 2) {
    throw ArgumentError('Expected input.tsc1 output.tsp1.gz');
  }
  final packed = packStars(File(args.first).readAsBytesSync());
  File(args.last).writeAsBytesSync(GZipCodec(level: 9).encode(packed));
}
