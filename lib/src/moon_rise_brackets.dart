// Nine-point near-horizon daily bracket predictor ported from Taiyin 1.4.0.
// Accepted brackets always use exact altitude evaluation and the existing root solver.
import 'dart:math' as math;
import 'observer.dart';
import 'event_search.dart';
import 'solar_visibility.dart';

const _deg = math.pi / 180, _guard = .2 * _deg, _edge = 120 / 86400;
const _size = 9, _scan = 144;
List<double> _basis(double x) {
  final w = 2 * math.pi * 1.00273790935,
      c = math.cos(w * x),
      s = math.sin(w * x),
      x2 = x * x;
  return [1, x, x2, c, s, x * c, x * s, x2 * c, x2 * s];
}

List<double>? _fitDailyCurve(List<List<double>> matrix) {
  for (var i = 0; i < _size; i++) {
    var p = i;
    for (var j = i + 1; j < _size; j++) {
      if (matrix[j][i].abs() > matrix[p][i].abs()) p = j;
    }
    if (!(matrix[p][i].abs() > 1e-13)) return null;
    final tmp = matrix[i];
    matrix[i] = matrix[p];
    matrix[p] = tmp;
    final divisor = matrix[i][i];
    for (var j = i; j <= _size; j++) {
      matrix[i][j] /= divisor;
    }
    for (var r = 0; r < _size; r++) {
      if (r == i) continue;
      final f = matrix[r][i];
      for (var j = i; j <= _size; j++) {
        matrix[r][j] -= f * matrix[i][j];
      }
    }
  }
  return matrix.map((r) => r[_size]).toList();
}

({List<double> rises, List<double> sets})? tryDailyMoonCrossings(
  double start,
  double horizon,
  int limbSign,
  Observer observer,
  bool refract,
  ({double altitude, double radius}) Function(double) at,
  double Function(double) altitude,
) {
  if (observer.latitudeDeg.abs() > 65 ||
      horizon.abs() > 2 ||
      observer.heightMeters < -1000 ||
      observer.heightMeters > 100000) {
    return null;
  }
  var target = horizon * _deg;
  if (refract) {
    final scale =
        observer.pressureMbar /
        1010 *
        (283 / (273 + observer.temperatureCelsius));
    double corrected(double x) =>
        x +
        hybridAtmosphericRefraction(
          x,
          pressureMbar: observer.pressureMbar,
          temperatureCelsius: observer.temperatureCelsius,
        );
    var a = -.9 * _deg, b = 3 * _deg;
    if (!(scale >= 0 &&
        scale <= 2 &&
        corrected(-_deg) < target &&
        corrected(a) < target &&
        target < corrected(b))) {
      return null;
    }
    for (var i = 0; i < 27; i++) {
      final m = (a + b) * .5;
      if (corrected(m) < target) {
        a = m;
      } else {
        b = m;
      }
    }
    target = (a + b) * .5;
  }
  double proxy(double t) {
    final p = at(start + t);
    return math.sin(p.altitude) - math.sin(target - limbSign * p.radius);
  }

  final left = proxy(0), right = proxy(1);
  if (left.abs() < _guard || right.abs() < _guard) return null;
  final matrix = List.generate(_size, (i) {
    final t = (i + .5) / _size;
    return [..._basis(t - .5), proxy(t)];
  });
  final coefficients = _fitDailyCurve(matrix);
  if (coefficients == null) return null;
  double fit(double t) {
    final a = _basis(t - .5);
    var y = 0.0;
    for (var i = 0; i < _size; i++) {
      y += a[i] * coefficients[i];
    }
    return y;
  }

  final a0 = fit(0), a1 = fit(1);
  if (a0.abs() < _guard ||
      a1.abs() < _guard ||
      (left - a0).abs() > 2 * _guard ||
      (right - a1).abs() > 2 * _guard) {
    return null;
  }
  final brackets = <({double lo, double hi, bool rising})>[];
  var prev = a0, previousSlope = 0.0;
  for (var i = 1; i <= _scan; i++) {
    final t = i / _scan, y = fit(t), slope = (y - prev) * _scan;
    if (i > 1 && slope * previousSlope <= 0) {
      final real = proxy((i - 1) / _scan);
      if (prev.abs() < _guard ||
          real.abs() < _guard ||
          (real - prev).abs() > _guard) {
        return null;
      }
    }
    if ((y < 0) != (prev < 0)) {
      if (slope.abs() < .5) return null;
      var a = (i - 1) / _scan, b = t;
      for (var k = 0; k < 18; k++) {
        final m = (a + b) / 2;
        if ((fit(m) < 0) == (prev < 0)) {
          a = m;
        } else {
          b = m;
        }
      }
      if (a < _edge || b > 1 - _edge) return null;
      final lo = start + (i - 1) / _scan,
          hi = start + i / _scan,
          fl = altitude(lo),
          fh = altitude(hi);
      if (fl == 0 ||
          fh == 0 ||
          (fl < 0) == (fh < 0) ||
          (fl < 0) != (prev < 0)) {
        return null;
      }
      brackets.add((lo: lo, hi: hi, rising: fl < 0));
    }
    prev = y;
    previousSlope = slope;
  }
  if (brackets.isEmpty) return null;
  final rises = <double>[], sets = <double>[];
  for (final b in brackets) {
    final roots = searchCrossings(altitude, b.lo, b.hi, stepDays: 1 / _scan);
    if (roots.length != 1) return null;
    final t = roots.single.time;
    if (altitude(t).abs() > 1e-4 ||
        (altitude(t + 1e-5) > altitude(t - 1e-5)) != b.rising) {
      return null;
    }
    (b.rising ? rises : sets).add(t);
  }
  return (rises: rises, sets: sets);
}
