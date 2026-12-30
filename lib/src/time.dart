// Port of js-ephemeris-lite/src/time.js. Apache-2.0.
import 'dart:math' as math;
import 'generated/delta_t_data.dart';

/// 一天的秒数，用于儒略日与秒的换算。
const secondsPerDay = 86400.0;

/// Unix 时间原点（1970-01-01 00:00）的儒略日。
const unixEpochJd = 2440587.5;

const _mjdOffset = 2400000.5;
const _ttMinusTaiSeconds = 32.184;
const _utcHistoryStartJd = 2436934.5;

// TAI-UTC history. Before 1972 the final column is the historical UTC
// frequency adjustment in seconds per UTC day; since 1972 the rows are the
// leap-second steps. The table is synchronized with IERS Bulletin C 72.
// Columns: effective MJD, base seconds, reference MJD, drift seconds/day.
const _taiMinusUtcHistory = <List<double>>[
  [36934, 1.4178180, 37300, 0.0012960],
  [37300, 1.4228180, 37300, 0.0012960],
  [37512, 1.3728180, 37300, 0.0012960],
  [37665, 1.8458580, 37665, 0.0011232],
  [38334, 1.9458580, 37665, 0.0011232],
  [38395, 3.2401300, 38761, 0.0012960],
  [38486, 3.3401300, 38761, 0.0012960],
  [38639, 3.4401300, 38761, 0.0012960],
  [38761, 3.5401300, 38761, 0.0012960],
  [38820, 3.6401300, 38761, 0.0012960],
  [38942, 3.7401300, 38761, 0.0012960],
  [39004, 3.8401300, 38761, 0.0012960],
  [39126, 4.3131700, 39126, 0.0025920],
  [39887, 4.2131700, 39126, 0.0025920],
  [41317, 10, 41317, 0],
  [41499, 11, 41499, 0],
  [41683, 12, 41683, 0],
  [42048, 13, 42048, 0],
  [42413, 14, 42413, 0],
  [42778, 15, 42778, 0],
  [43144, 16, 43144, 0],
  [43509, 17, 43509, 0],
  [43874, 18, 43874, 0],
  [44239, 19, 44239, 0],
  [44786, 20, 44786, 0],
  [45151, 21, 45151, 0],
  [45516, 22, 45516, 0],
  [46247, 23, 46247, 0],
  [47161, 24, 47161, 0],
  [47892, 25, 47892, 0],
  [48257, 26, 48257, 0],
  [48804, 27, 48804, 0],
  [49169, 28, 49169, 0],
  [49534, 29, 49534, 0],
  [50083, 30, 50083, 0],
  [50630, 31, 50630, 0],
  [51179, 32, 51179, 0],
  [53736, 33, 53736, 0],
  [54832, 34, 54832, 0],
  [56109, 35, 56109, 0],
  [57204, 36, 57204, 0],
  [57754, 37, 57754, 0],
];

/// Civil fields in the hybrid Julian/Gregorian calendar; year 0 is 1 BCE.
class CalendarDate {
  final int year, month, day, hour, minute;
  final double second;
  const CalendarDate({
    required this.year,
    required this.month,
    required this.day,
    this.hour = 0,
    this.minute = 0,
    this.second = 0,
  });
  Map<String, num> toJson() => {
    'year': year,
    'month': month,
    'day': day,
    'hour': hour,
    'minute': minute,
    'second': second,
  };
}

/// Low-level conversion, including JS-style day overflow normalization.
/// Use [ZonedTime] when civil fields must be validated.
double julianDay({
  required int year,
  required int month,
  required int day,
  int hour = 0,
  int minute = 0,
  double second = 0,
}) {
  if (!second.isFinite) throw ArgumentError.value(second, 'second');
  var y = year, m = month;
  if (m <= 2) {
    y--;
    m += 12;
  }
  final gregorian =
      year > 1582 ||
      (year == 1582 && (month > 10 || (month == 10 && day >= 15)));
  var correction = 0;
  if (gregorian) {
    final c = (y / 100).truncate();
    correction = 2 - c + (c / 4).truncate();
  }
  return (365.25 * (y + 4716)).floor() +
      (30.6001 * (m + 1)).floor() +
      day +
      (hour + (minute + second / 60) / 60) / 24 +
      correction -
      1524.5;
}

/// 将儒略日转换为儒略历／格里高利历混合历法的日期字段。
///
/// 本函数只转换日数与日期，不转换时间尺度或时区；输入日数采用什么
/// 时间尺度，返回字段就采用什么时间尺度。1582-10-15 起使用格里高利历。
CalendarDate calendarDateFromJulianDay(double jd) {
  if (!jd.isFinite) throw ArgumentError.value(jd, 'jd');
  final shifted = jd + 0.5, z = shifted.floor();
  final fraction = shifted - z;
  var a = z;
  if (z >= 2299161) {
    final alpha = ((z - 1867216.25) / 36524.25).floor();
    a = z + 1 + alpha - (alpha / 4).truncate();
  }
  final b = a + 1524, c = ((b - 122.1) / 365.25).floor();
  final d = (365.25 * c).floor(), e = ((b - d) / 30.6001).floor();
  final dd = b - d - (30.6001 * e).floor() + fraction;
  final day = dd.floor(), month = e < 14 ? e - 1 : e - 13;
  final year = month > 2 ? c - 4716 : c - 4715;
  var seconds = (dd - day) * secondsPerDay;
  final hour = (seconds / 3600).floor();
  seconds -= hour * 3600;
  final minute = (seconds / 60).floor();
  return CalendarDate(
    year: year,
    month: month,
    day: day,
    hour: hour,
    minute: minute,
    second: seconds - minute * 60,
  );
}

/// 将儒略日转换为十进制年份，用于 ΔT 模型的时间参数。
double decimalYearFromJulianDay(double jd) {
  if (!jd.isFinite) return jd;
  final year = calendarDateFromJulianDay(jd).year;
  final start = julianDay(year: year, month: 1, day: 1);
  final next = julianDay(year: year + 1, month: 1, day: 1);
  return year + (jd - start) / (next - start);
}

double _longTerm(double y) {
  final u = (y - 1820) / 100;
  return -20 + 32 * u * u;
}

double _longTermRate(double y) => 64 * (y - 1820) / 10000;
double _future(double y) {
  final u = (y - 1825) / 100;
  // Offset anchors the periodic model to 69.502062 s at the forecast end.
  return -293.9754415302561 +
      32.50725 * u * u +
      348.7880578 * math.cos(0.41887902047863906 * u) +
      0.58635 * math.sin(0.33756972584642919 * (y - 2013.91314));
}

// IERS Bulletin A, 2026-12-17, and 200-year bridge to the periodic model.
double _futureJoin(double y) {
  const end = 2027.978082191781, longEnd = end + 200.0;
  const p0 = 69.11, p1 = 69.3090088, p2 = 69.502062;
  const m0 = (69.10 - 69.1376779) / 2;
  const m1 = (p2 - p0) / (end - 2026);
  const m2 = 0.20390351342465754;
  if (y >= longEnd) return _future(y);
  if (y >= end) {
    const span = longEnd - end;
    return _hermite(
      (y - end) / span,
      p2,
      _future(longEnd),
      m2 * span,
      0.9710321129081669 *
          span, // periodic derivative at longEnd, scaled by span
    );
  }
  if (y >= 2027) {
    const span = end - 2027;
    return _hermite((y - 2027) / span, p1, p2, m1 * span, m2 * span);
  }
  return _hermite(y - 2026, p0, p1, m0, m1);
}

double _s15(double y, {bool derivative = false}) {
  final r = s15Spline.firstWhere(
    (r) => y >= r[0] && y < r[1],
    orElse: () => s15Spline.last,
  );
  final x = y >= 1953 ? 1.0 : (y - r[0]) / (r[1] - r[0]);
  return derivative
      ? (3 * r[2] * x * x + 2 * r[3] * x + r[4]) / (r[1] - r[0])
      : ((r[2] * x + r[3]) * x + r[4]) * x + r[5];
}

double _hermite(double x, double p0, double p1, double m0, double m1) {
  final x2 = x * x, x3 = x2 * x;
  return (2 * x3 - 3 * x2 + 1) * p0 +
      (x3 - 2 * x2 + x) * m0 +
      (-2 * x3 + 3 * x2) * p1 +
      (x3 - x2) * m1;
}

// Same DE441 historical tide correction and 1950–1953 bridge as Taiyin 1.4.0.
double _tidalCorrection(double y, double baseline) {
  final u = (y - 1955.5) / 100;
  return -0.91072 * (-25.936 - baseline) * u * u;
}

double _tidalCorrectionRate(double y, double baseline) =>
    -0.91072 * (-25.936 - baseline) * 2 * (y - 1955.5) / 10000;

double _historicalDeltaT(double y) {
  final r = s15Spline[s15Spline.length - 2], end = r[1];
  if (y < end) return _s15(y) + _tidalCorrection(y, -25.82);
  final span = 1953 - end;
  return _hermite(
    (y - end) / span,
    r[2] + r[3] + r[4] + r[5] + _tidalCorrection(end, -25.82),
    annualDeltaT[0],
    ((3 * r[2] + 2 * r[3] + r[4]) / (end - r[0]) +
            _tidalCorrectionRate(end, -25.82)) *
        span,
    (annualDeltaT[1] - annualDeltaT[0]) * span,
  );
}

/// 估算十进制年份 [year] 的 ΔT = TT − UT1，单位为秒。
///
/// 历史拟合、近现代年表与未来模型分段衔接。未来段为平滑外推，
/// 不能视作实际地球自转的精确预报，也不是 UTC 与 TAI 的闰秒差。
///
/// 1962～2025 年的年度控制点由 IERS 20 C04 每日 UT1−UTC 在各年
/// 1 月 1 日的值换算；年内使用 Catmull–Rom 插值，不等同于逐日 EOP。
///
/// 2026 年起对接 IERS 短期预测节点，再用 200 年 Hermite 曲线过渡到
/// 包含 1500 年和 18.613 年周期项的长期模型，不视为长期精确预报。
double deltaTSeconds(double year) {
  if (!year.isFinite) return year;
  if (year >= -720 && year < 1953) return _historicalDeltaT(year);
  const start = 1953;
  const end = 2026;
  if (year >= start && year < end) {
    final i = year.floor() - start;
    final i0 = math.max(i - 1, 0),
        i2 = math.min(i + 1, annualDeltaT.length - 1),
        i3 = math.min(i + 2, annualDeltaT.length - 1);
    final p0 = annualDeltaT[i0],
        p1 = annualDeltaT[i],
        p2 = annualDeltaT[i2],
        p3 = annualDeltaT[i3];
    final dt = (i2 - i).toDouble();
    return _hermite(
      (year - start - i) / dt,
      p1,
      p2,
      (p2 - p0) / (i2 - i0) * dt,
      (p3 - p1) / (i3 - i) * dt,
    );
  }
  if (year < -820) return _longTerm(year) + _tidalCorrection(year, -26);
  if (year < -720) {
    return _hermite(
      (year + 820) / 100,
      _longTerm(-820) + _tidalCorrection(-820, -26),
      _s15(-720) + _tidalCorrection(-720, -25.82),
      (_longTermRate(-820) + _tidalCorrectionRate(-820, -26)) * 100,
      (_s15(-720, derivative: true) + _tidalCorrectionRate(-720, -25.82)) * 100,
    );
  }
  return _futureJoin(year);
}

/// 根据 UT1 儒略日估算 ΔT，返回秒。
double deltaTSecondsFromUt1(double jd) =>
    deltaTSeconds(decimalYearFromJulianDay(jd));

/// 根据 TT 儒略日迭代估算 ΔT，返回秒。
double deltaTSecondsFromTt(double jd) {
  var ut1 = jd, dt = 0.0;
  for (var i = 0; i < 2; i++) {
    dt = deltaTSecondsFromUt1(ut1);
    ut1 = jd - dt / secondsPerDay;
  }
  return dt;
}

/// 将 [jdTT] 转为 UT1 儒略日。
///
/// [deltaT] 为可选的 TT − UT1（秒）；省略时使用内置 ΔT 模型。
double ttToUt1(double jdTT, {double? deltaT}) =>
    jdTT - (deltaT ?? deltaTSecondsFromTt(jdTT)) / secondsPerDay;

/// 将 [jdUT1] 转为 TT 儒略日。
///
/// [deltaT] 为可选的 TT − UT1（秒）；省略时使用内置 ΔT 模型。
double ut1ToTt(double jdUT1, {double? deltaT}) =>
    jdUT1 + (deltaT ?? deltaTSecondsFromUt1(jdUT1)) / secondsPerDay;

/// 返回指定 UTC 儒略日的 TAI−UTC（秒）；1960 年以前返回 null。
double? taiMinusUtcSeconds(double jdUTC) {
  if (!jdUTC.isFinite) throw ArgumentError.value(jdUTC, 'jdUTC');
  if (jdUTC < _utcHistoryStartJd) return null;
  final mjd = jdUTC - _mjdOffset;
  for (var i = _taiMinusUtcHistory.length - 1; i >= 0; i--) {
    final row = _taiMinusUtcHistory[i];
    if (mjd >= row[0]) return row[1] + (mjd - row[2]) * row[3];
  }
  return null;
}

/// 将民用 UTC 儒略日转换为 TT。
///
/// 1960 年起使用 `TT = UTC + (TAI−UTC) + 32.184s`。1960～1971 年的
/// TAI−UTC 包含历史 UTC 频率调整，1972 年起为闰秒阶梯。更早日期保留
/// `UTC≈UT1` 的长年代约定。
double utcToTt(double jdUTC) {
  final taiMinusUtc = taiMinusUtcSeconds(jdUTC);
  if (taiMinusUtc == null) return ut1ToTt(jdUTC);
  return jdUTC + (taiMinusUtc + _ttMinusTaiSeconds) / secondsPerDay;
}

final _utcHistoryStartTt = utcToTt(_utcHistoryStartJd);

/// 将 TT 反算为民用 UTC；DateTime 本身不能表示闰秒标签 23:59:60。
double ttToUtc(double jdTT) {
  if (!jdTT.isFinite) throw ArgumentError.value(jdTT, 'jdTT');
  if (jdTT < _utcHistoryStartTt) return ttToUt1(jdTT);
  // Decide the history boundary in TT before estimating UTC using the latest
  // leap-second offset, which is too large for the first seconds of 1960.
  var jdUTC = math.max(
    _utcHistoryStartJd,
    jdTT - (_taiMinusUtcHistory.last[1] + _ttMinusTaiSeconds) / secondsPerDay,
  );
  for (var i = 0; i < 3; i++) {
    final taiMinusUtc = taiMinusUtcSeconds(jdUTC)!;
    jdUTC = math.max(
      _utcHistoryStartJd,
      jdTT - (taiMinusUtc + _ttMinusTaiSeconds) / secondsPerDay,
    );
  }
  return jdUTC;
}

/// 将 UTC 转换为估算 UT1。
///
/// 使用 `UT1 = UTC + (TAI−UTC) + 32.184s − ΔT`。包内不携带
/// finals2000A 等每日 EOP 数据，因此不是毫秒级 DUT1 服务。
double utcToUt1(double jdUTC) {
  if (!jdUTC.isFinite) throw ArgumentError.value(jdUTC, 'jdUTC');
  if (jdUTC < _utcHistoryStartJd) return jdUTC;
  return ttToUt1(utcToTt(jdUTC));
}

/// 使用相同的 TAI−UTC 历史与 ΔT 模型将估算 UT1 反算为 UTC。
double ut1ToUtc(double jdUT1) {
  if (!jdUT1.isFinite) throw ArgumentError.value(jdUT1, 'jdUT1');
  if (jdUT1 < _utcHistoryStartJd) return jdUT1;
  return ttToUtc(ut1ToTt(jdUT1));
}

/// 同时保存 TT、UT1、UTC 与 ΔT 的物理瞬间。
class JulianTime {
  /// 同一瞬间的 UT1、TT、UTC 儒略日，以及 TT−UT1（秒）。
  final double jdUT1, jdTT, jdUTC, deltaT;

  /// TT − UT1，单位为秒。
  double get deltaTSeconds => deltaT;
  const JulianTime._(this.jdUT1, this.jdTT, this.jdUTC, this.deltaT);

  /// 从有限的 UT1 儒略日构造瞬间，使用内置 ΔT 推导 TT。
  factory JulianTime.fromUT1(double jd) {
    if (!jd.isFinite) throw ArgumentError.value(jd, 'jdUT1');
    final dt = deltaTSecondsFromUt1(jd);
    final tt = ut1ToTt(jd, deltaT: dt);
    return JulianTime._(jd, tt, ttToUtc(tt), dt);
  }

  /// 从有限的 TT 儒略日构造瞬间，使用内置 ΔT 推导 UT1。
  factory JulianTime.fromTT(double jd) {
    if (!jd.isFinite) throw ArgumentError.value(jd, 'jdTT');
    final dt = deltaTSecondsFromTt(jd);
    return JulianTime._(ttToUt1(jd, deltaT: dt), jd, ttToUtc(jd), dt);
  }

  /// 从有限的 UTC 儒略日构造瞬间，按 TAI−UTC 和 ΔT 推导 TT、UT1。
  factory JulianTime.fromUTC(double jd) {
    if (!jd.isFinite) throw ArgumentError.value(jd, 'jdUTC');
    if (jd < _utcHistoryStartJd) return JulianTime.fromUT1(jd);
    final tt = utcToTt(jd);
    final dt = deltaTSecondsFromTt(tt);
    return JulianTime._(ttToUt1(tt, deltaT: dt), tt, jd, dt);
  }

  /// 用显式的 UT1、TT 和 ΔT（秒）构造瞬间。
  ///
  /// 三个值必须有限且彼此一致，否则抛出 ArgumentError。可用于外部 ΔT 数据。
  factory JulianTime.fromValues({
    required double jdUT1,
    required double jdTT,
    required double deltaTSeconds,
  }) {
    if (![jdUT1, jdTT, deltaTSeconds].every((v) => v.isFinite)) {
      throw ArgumentError('Time fields must be finite');
    }
    final tolerance =
        2 *
        2.220446049250313e-16 *
        math.max(1, math.max(jdTT.abs(), jdUT1.abs()));
    if ((jdTT - ut1ToTt(jdUT1, deltaT: deltaTSeconds)).abs() > tolerance) {
      throw ArgumentError('Inconsistent TT, UT1 and Delta-T');
    }
    return JulianTime._(jdUT1, jdTT, ttToUtc(jdTT), deltaTSeconds);
  }

  /// 从 Unix 毫秒时间戳构造瞬间；时间戳按 UTC 解释。
  factory JulianTime.fromUnixMilliseconds(double ms) {
    if (!ms.isFinite) throw ArgumentError.value(ms, 'milliseconds');
    return JulianTime.fromUTC(unixEpochJd + ms / 86400000);
  }

  /// 按 DateTime 的时间戳导入瞬间，而非重新解释其年月日。
  factory JulianTime.fromDateTime(DateTime date) => JulianTime.fromUTC(
    unixEpochJd + date.microsecondsSinceEpoch / 86400000000,
  );

  /// 返回 Unix 毫秒时间戳；精度受 double 儒略日分辨率限制。
  double toUnixMilliseconds() => (jdUTC - unixEpochJd) * 86400000;

  /// Converts with microsecond rounding, limited by the resolution of double JD.
  DateTime toDateTime() => DateTime.fromMicrosecondsSinceEpoch(
    ((jdUTC - unixEpochJd) * 86400000000).round(),
    isUtc: true,
  );

  /// 按东正西负的固定时区偏移（分钟）显示同一瞬间，不应用夏令时。
  ZonedTime toZonedTime(int offsetMinutes) =>
      ZonedTime.fromJulianTime(this, offsetMinutes: offsetMinutes);
  Map<String, double> toJson() => {
    'jdUT1': jdUT1,
    'jdTT': jdTT,
    'jdUTC': jdUTC,
    'deltaTSeconds': deltaT,
  };
}

/// Validated civil time with an explicit fixed offset; no automatic DST.
class ZonedTime extends CalendarDate {
  /// 相对 UTC 的固定偏移，单位分钟，东正西负；允许范围 ±840。
  final int offsetMinutes;
  ZonedTime({
    required super.year,
    required super.month,
    required super.day,
    super.hour,
    super.minute,
    super.second,
    required this.offsetMinutes,
  }) {
    _validateOffset(offsetMinutes);
    if (month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31 ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        !second.isFinite ||
        second < 0 ||
        second >= 60) {
      throw ArgumentError('Civil field outside valid range');
    }
    final check = calendarDateFromJulianDay(
      julianDay(year: year, month: month, day: day, hour: 12),
    );
    if (check.year != year || check.month != month || check.day != day) {
      throw ArgumentError('Invalid hybrid-calendar date');
    }
  }

  /// 将物理瞬间转换为指定固定时区的民用日期。
  factory ZonedTime.fromJulianTime(
    JulianTime time, {
    required int offsetMinutes,
  }) {
    _validateOffset(offsetMinutes);
    final d = calendarDateFromJulianDay(time.jdUTC + offsetMinutes / 1440);
    return ZonedTime(
      year: d.year,
      month: d.month,
      day: d.day,
      hour: d.hour,
      minute: d.minute,
      second: d.second,
      offsetMinutes: offsetMinutes,
    );
  }

  /// 按时间戳导入 DateTime，再转换为指定固定时区。
  factory ZonedTime.fromDateTime(DateTime date, {required int offsetMinutes}) =>
      JulianTime.fromDateTime(date).toZonedTime(offsetMinutes);

  /// 将已验证的民用日期和固定时区转换为物理瞬间。
  JulianTime toJulianTime() => JulianTime.fromUTC(
    julianDay(
          year: year,
          month: month,
          day: day,
          hour: hour,
          minute: minute,
          second: second,
        ) -
        offsetMinutes / 1440,
  );

  /// 将同一物理瞬间显示为另一个固定时区的民用钟表。
  ZonedTime toZonedTime(int offsetMinutes) =>
      ZonedTime.fromJulianTime(toJulianTime(), offsetMinutes: offsetMinutes);

  /// 将同一物理瞬间显示为 UTC+00:00 钟表。
  ZonedTime toUtc() => toZonedTime(0);

  /// 转换为 UTC DateTime；历史日期按同一时间戳对应。
  DateTime toDateTime() => toJulianTime().toDateTime();
  @override
  Map<String, num> toJson() => {
    ...super.toJson(),
    'offsetMinutes': offsetMinutes,
  };
}

void _validateOffset(int minutes) {
  if (minutes.abs() > 840) {
    throw ArgumentError.value(
      minutes,
      'offsetMinutes',
      'must be within ±14 hours',
    );
  }
}

/// Normalize an explicit UT1 Julian day or JulianTime to JD(UT1).
double asUt1JulianDay(Object value) {
  final jd = value is JulianTime
      ? value.jdUT1
      : value is num
      ? value.toDouble()
      : double.nan;
  if (!jd.isFinite) {
    throw ArgumentError('Expected finite UT1 Julian day or JulianTime');
  }
  return jd;
}
