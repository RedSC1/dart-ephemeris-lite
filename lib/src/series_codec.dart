// Counterpart of js-ephemeris-lite/src/series-codec.js. Only six-bit
// chunks use bitwise arithmetic; the combined values can exceed 32 bits.
import 'dart:math' as math;

const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
final _digits = List<int>.generate(
  128,
  (c) => _alphabet.indexOf(String.fromCharCode(c)),
);

class _Reader {
  _Reader(this.text);
  final String text;
  int cursor = 0, available = 0, word = 0;

  int read(int bits) {
    var result = 0, multiplier = 1;
    while (bits > 0) {
      if (available == 0) {
        word = _digits[text.codeUnitAt(cursor++)];
        if (word < 0) throw const FormatException('Invalid series digit');
        available = 6;
      }
      final take = math.min(available, bits);
      result += multiplier * (word & ((1 << take) - 1));
      multiplier *= 1 << take;
      word >>= take;
      available -= take;
      bits -= take;
    }
    return result;
  }

  int magnitude(int width) => math.pow(2, width - 1).toInt() + read(width - 1);
}

List<double> decodeIntegers(
  String text,
  int count,
  double scale, {
  bool lunar = false,
}) {
  final reader = _Reader(text);
  final values = List<double>.filled(count, 0);
  for (var i = 0; i < count; i++) {
    final bits = reader.read(6);
    if (bits == 0) continue;
    final z = reader.magnitude(bits);
    final value = z.isOdd ? -(z + 1) / 2 : z / 2;
    values[i] = lunar && i % 3 == 2 ? value : value / scale;
  }
  return values;
}

List<List<List<double>>> decodeSeries(
  List<double> frequencies,
  List<double> exceptions,
  List<double> steps,
  List<String> streams,
  bool legendre,
) {
  final [data, delta, widths, info] = streams.map(_Reader.new).toList();
  var extra = 0, index = 0;
  for (var i = 0; i < frequencies.length; i++) {
    final exponent = info.read(6);
    if (exponent == 0) continue;
    final m = data.magnitude(info.read(6));
    frequencies[i] = (info.read(1) == 1 ? -m : m) / math.pow(2, exponent);
  }
  final indexBits = (frequencies.length - 1).bitLength;
  final modulus = 1 << indexBits;
  return steps
      .map(
        (step) => List.generate(data.read(5), (degree) {
          final terms = List<double>.filled(3 * data.read(11), 0);
          for (var j = 0; j < terms.length; j += 3) {
            index = (index + delta.read(indexBits)) % modulus;
            final frequency = frequencies[index];
            terms[j + 2] = frequency;
            final bits = widths.read(6);
            if (bits == 0) {
              terms[j] = exceptions[extra++];
              terms[j + 1] = exceptions[extra++];
              continue;
            }
            final m = data.magnitude(bits);
            final signed = data.read(bits + 3);
            terms[j] = legendre
                ? m * step
                : m *
                      step /
                      math.pow(8, degree) /
                      math.max(1, frequency.abs() / 500);
            terms[j + 1] = (signed.isOdd ? -(signed + 1) : signed) / (2 * m);
          }
          return terms;
        }, growable: false),
      )
      .toList(growable: false);
}

// A pair refers only to already reconstructed lunar arguments.
List<List<double>> decodeArguments(List<List<double>> rows, List<int> order) {
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    if (row.length == 8) continue;
    final a = rows[row.first.toInt()];
    final b = rows[row.last.abs().toInt() - 1];
    rows[i] = List.generate(
      8,
      (k) => a[k] + row.last.sign * b[k],
      growable: false,
    );
  }
  return order.map((i) => rows[i]).toList(growable: false);
}
