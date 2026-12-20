// Fixed Vondrak 2011 / IAU 2000B specialization of Taiyin 1.4.0.
// Table 9 predictor, signed pole transport and Wallace & Capitaine Eq. 16.
import 'dart:math' as math;
import 'coordinates.dart';
import 'ephemeris_types.dart' show j2000;
import 'generated/coordinate_data.dart' show nutationTerms;

const _c = 36525.0, _tileDays = 8 * 365.25, _panel = 96 * 365.25;
const _anchor = -1.0133965177563562e-8,
    _tau = 2 * math.pi,
    _u = 1e-7 * arcsecToRad;
const _terms = <List<double>>[
  [256.75, 861.759585, 17367.906013],
  [402.79, -3534.781660, -206.865955],
  [708.15, -1757.969632, 937.453020],
  [288.92, -379.971514, 794.788562],
  [274.20, 808.400066, 101.350197],
  [537.22, 528.646661, -509.801031],
  [241.45, 566.991239, -302.310637],
  [729.81, -164.251097, -538.092166],
  [483.00, 239.102099, 383.848135],
  [438.22, -239.146933, -373.925805],
  [128.38, -61.768986, -344.946642],
  [1552.00, -279.716974, -85.660616],
  [2022.00, -96.750819, -132.781674],
  [230.44, -57.265608, 38.452480],
];
const _arg = [
  485868.249036,
  1287104.79305,
  335779.526232,
  1072260.70369,
  450160.398036,
];
const _freq = [
  1717915923.2178,
  129596581.0481,
  1739527262.8478,
  1602961601.2090,
  -6962890.5431,
];
double _dot(List<double> a, List<double> b) =>
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
Matrix3 _mm(Matrix3 a, Matrix3 b) => a
    .map(
      (r) => List.generate(
        3,
        (i) => r[0] * b[0][i] + r[1] * b[1][i] + r[2] * b[2][i],
      ),
    )
    .toList();
Matrix3 _rx(double x) => [
  [1, 0, 0],
  [0, math.cos(x), math.sin(x)],
  [0, -math.sin(x), math.cos(x)],
];
Matrix3 _rz(double x) => [
  [math.cos(x), math.sin(x), 0],
  [-math.sin(x), math.cos(x), 0],
  [0, 0, 1],
];
List<double> _pole(double d) => vondrak2011PrecessionMatrix(j2000 + d)[2];
double _transport(List<double> a, List<double> b) =>
    -2 * math.atan2(a[0] * b[1] - a[1] * b[0], 1 + a[2] + b[2] + _dot(a, b));

double _integral(double a, double b) {
  final count = ((b - a).abs() / _panel).ceil();
  if (count > 20000000) throw RangeError('CIO integration interval too large');
  if (count == 0) return 0;
  final h = (b - a) / count;
  var first = _pole(a), sum = 0.0, correction = 0.0;
  for (var i = 0; i < count; i++) {
    final nodes = [
      first,
      for (var j = 1; j <= 8; j++) _pole(a + h * (i + j / 8)),
    ];
    final row = List<double>.filled(4, 0);
    for (var level = 0; level <= 3; level++) {
      final stride = 8 >> level;
      for (var j = stride; j <= 8; j += stride) {
        row[level] += _transport(nodes[j - stride], nodes[j]);
      }
    }
    for (var order = 1, scale = 4; order <= 3; order++, scale *= 4) {
      for (var k = 3; k >= order; k--) {
        row[k] += (row[k] - row[k - 1]) / (scale - 1);
      }
    }
    final inc = row[3] - correction, next = sum + inc;
    correction = (next - sum) - inc;
    sum = next;
    first = nodes[8];
  }
  return sum;
}

(double, double) _predictor(double d) {
  final t = d / _c;
  var s = t * (-414.3015011 + t * (.00085448 + t * 365e-9));
  var v = -414.3015011 + t * (2 * .00085448 + t * 3 * 365e-9);
  for (final term in _terms) {
    final w = _tau / term[0],
        p = w * t,
        sh = math.sin(p / 2),
        sp = math.sin(p),
        c = term[1],
        b = term[2];
    s += -2 * c * sh * sh + b * sp;
    v += w * (-c * sp + b * math.cos(p));
  }
  return (-s * arcsecToRad, -v * arcsecToRad / _c);
}

double _meanRate(double d) {
  final a = _pole(d - .5), b = _pole(d + .5), p = _pole(d);
  return -(p[0] * (b[1] - a[1]) - p[1] * (b[0] - a[0])) / (1 + p[2]);
}

double _checkpoint = 0,
    _atCheckpoint = _anchor,
    _tile = double.nan,
    _y0 = 0,
    _y1 = 0,
    _d0 = 0,
    _d1 = 0;
double _meanLocator(double days) {
  final t = (days / _tileDays).floor() * _tileDays;
  if (t != _tile) {
    final shortcut = t.abs() < (t - _checkpoint).abs();
    _atCheckpoint =
        (shortcut ? _anchor : _atCheckpoint) +
        _integral(shortcut ? 0 : _checkpoint, t);
    _checkpoint = t;
    final (a, ar) = _predictor(t);
    final (b, br) = _predictor(t + _tileDays);
    _y0 = _atCheckpoint - a;
    _y1 = _atCheckpoint + _integral(t, t + _tileDays) - b;
    _d0 = _tileDays * (_meanRate(t) - ar);
    _d1 = _tileDays * (_meanRate(t + _tileDays) - br);
    _tile = t;
  }
  final f = (days - t) / _tileDays, g = 1 - f;
  return _predictor(days).$1 +
      g * g * ((1 + 2 * f) * _y0 + f * _d0) +
      f * f * ((3 - 2 * f) * _y1 - g * _d1);
}

final _frequencies = nutationTerms.map((r) {
  var w = 0.0;
  for (var i = 0; i < 5; i++) {
    w += r[i] * _freq[i];
  }
  return w * arcsecToRad;
}).toList();
final _area = () {
  final v = [0.0, 0.0, 0.0];
  for (var i = 0; i < nutationTerms.length; i++) {
    final r = nutationTerms[i], k = .5 * _frequencies[i] * _u * _u;
    v[0] += k * (r[5] * r[8] - r[7] * r[10]);
    v[1] += k * (r[5] * r[9] + r[6] * r[8]) / 2;
    v[2] += k * r[6] * r[9] / 3;
  }
  return v;
}();
double _periodic(double days, Matrix3 p, double eps) {
  final t = days / _c,
      a = _pole(days - .5),
      b = _pole(days + .5),
      v = List.generate(3, (i) => (b[i] - a[i]) * _c);
  final vx = _dot(v, p[0]), vy = _dot(v, p[1]), se = math.sin(eps);
  final fa = List.generate(
    5,
    (i) => (_arg[i] + t * _freq[i]).remainder(1296000) * arcsecToRad,
  );
  var s = 0.0;
  for (var i = 0; i < 12; i++) {
    final r = nutationTerms[i];
    var arg = 0.0;
    for (var j = 0; j < 5; j++) {
      arg += r[j] * fa[j];
    }
    final sa = math.sin(arg),
        ca = math.cos(arg),
        x = -(r[5] + t * r[6]) * ca + r[7] * sa,
        y = (r[8] + t * r[9]) * sa - r[10] * ca;
    s += (vx * y - vy * se * x) * (_u / _frequencies[i]);
  }
  return s;
}

Matrix3 _trueFrame(Matrix3 p, NutationState n) =>
    _mm(_mm(_rx(-n.trueObliquity), _rz(-n.dpsi)), _mm(_rx(n.meanObliquity), p));
double? _initial;
double _origins(Matrix3 r, double s) {
  final x = r[2][0],
      ax = x / (1 + r[2][2]),
      v = [1 - ax * x, -ax * r[2][1], -x];
  return s - math.atan2(_dot(r[1], v), _dot(r[0], v));
}

double meanEquationOfOrigins(double jdTT) =>
    _origins(vondrak2011PrecessionMatrix(jdTT), _meanLocator(jdTT - j2000));
double apparentEquationOfOrigins(double jdTT, NutationState n) {
  final d = jdTT - j2000,
      t = d / _c,
      p = vondrak2011PrecessionMatrix(jdTT),
      r = _trueFrame(p, n);
  if (_initial == null) {
    final p0 = vondrak2011PrecessionMatrix(j2000), n0 = iau2000bNutation(j2000);
    _initial =
        _transport(p0[2], _trueFrame(p0, n0)[2]) +
        _periodic(0, p0, n0.meanObliquity);
  }
  final secular =
      math.sin(n.meanObliquity) *
      t *
      (_area[0] + t * (_area[1] + t * _area[2]));
  return _origins(
    r,
    _meanLocator(d) +
        _transport(p[2], r[2]) +
        _periodic(d, p, n.meanObliquity) -
        _initial! +
        secular,
  );
}

double earthRotationAngle(double jdUT1) =>
    _tau *
    (jdUT1.remainder(1) +
        .7790572732640 +
        .00273781191135448 * (jdUT1 - j2000));
