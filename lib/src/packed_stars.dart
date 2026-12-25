part of 'fixed_stars.dart';

// TSP1 only encodes the bright-v5 lite layout. Never allocate from file counts.
const _packedAliases = 12242, _packedStars = 2057, _rawSize = 559930;
const _aliasStart = tsc1HeaderSize + _packedStars * tsc1StarRecordSize;
const _stringStart = _aliasStart + _packedAliases * tsc1AliasRecordSize;

/// Restores the original lite TSC1 bytes from a decompressed TSP1 payload.
Uint8List unpackLiteStarCatalogBytes(Uint8List input) {
  if (input.length != _rawSize - 8 * _packedAliases + 4 ||
      ByteData.sublistView(input).getUint32(0) != 0x54535031) {
    throw const FormatException('Invalid TSP1 asset');
  }
  final raw = Uint8List(_rawSize)..setRange(0, tsc1HeaderSize, input);
  final data = ByteData.sublistView(raw)..setUint32(0, 0x54534331);
  var p = tsc1HeaderSize;
  for (var j = 0; j < tsc1StarRecordSize; j++) {
    for (var i = tsc1HeaderSize + j; i < _aliasStart; i += tsc1StarRecordSize) {
      raw[i] = input[p++];
    }
  }
  raw.setRange(_stringStart, raw.length, input, p + 8 * _packedAliases);
  int column(int i) {
    var value = 0;
    for (var j = 3; j >= 0; j--) {
      value = value * 256 + input[p + i + j * _packedAliases];
    }
    return value;
  }

  var offset = 0, previousEnd = _stringStart;
  final rows = List.generate(
    _packedAliases,
    (i) {
      final delta = column(i), id = column(i + 4 * _packedAliases);
      offset += delta;
      final start = _stringStart + offset;
      if (start <= previousEnd || start >= raw.length || id >= _packedStars) {
        throw const FormatException('Invalid TSP1 alias');
      }
      // FNV-1a 64 as two exact 32-bit halves, including on dart2js.
      var lo = 0x84222325, hi = 0xcbf29ce4;
      var end = start;
      while (end < raw.length && raw[end] != 0) {
        lo = (lo ^ raw[end++]).toUnsigned(32);
        final product = lo * 435;
        hi = (hi * 435 + lo * 256 + product ~/ 4294967296).toUnsigned(32);
        lo = product.toUnsigned(32);
      }
      if (end == start || end == raw.length) {
        throw const FormatException('Invalid TSP1 string');
      }
      previousEnd = end;
      return (hi: hi, lo: lo, offset: offset, id: id);
    },
  )..sort((a, b) => a.hi == b.hi ? a.lo.compareTo(b.lo) : a.hi.compareTo(b.hi));
  p = _aliasStart;
  for (final row in rows) {
    data
      ..setUint32(p, row.offset, Endian.little)
      ..setUint32(p + 4, row.id, Endian.little)
      ..setUint32(p + 8, row.lo, Endian.little)
      ..setUint32(p + 12, row.hi, Endian.little);
    p += 16;
  }
  var a = 1, b = 0;
  for (final byte in raw) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  if (b * 65536 + a !=
      ByteData.sublistView(input).getUint32(input.length - 4, Endian.little)) {
    throw const FormatException('TSP1 checksum mismatch');
  }
  return raw;
}
