// Port of js-ephemeris-lite historical civil-day profiles. Apache-2.0.
import 'generated/historical_calendar_data.dart';
import 'accuracy.dart';

/// Historical assignment affects calendar dates, not astronomical event roots.
enum CalendarMode { historical, chinaAstronomical, localAstronomical }

/// 本地归日边界：固定时区，或指定经线的平太阳时。
enum CalendarDayBoundaryMode { fixedUtcOffset, meanSolarMeridian }

/// 历史归日表支持的事件类型：节气与朔。
enum HistoricalEventKind { solarTerm, newMoon }

/// Calendar structure and astronomical solver choices are independent.
class CalendarOptions {
  /// 历法归日模式；默认历史模式，不改变气朔求解器返回的物理时刻。
  final CalendarMode mode;

  /// 本地日界的定义方式；仅本地天文模式用于构造月序。
  final CalendarDayBoundaryMode dayBoundaryMode;

  /// 显示时区的分钟偏移，东正西负，范围 ±840，默认 UTC+8。
  final double utcOffsetMinutes;

  /// 平太阳时日界的经度（度），东正西负；仅 meanSolarMeridian 模式必填。
  final double? meridianDeg;

  /// 气朔天文求解档位，默认 mid，与历史归日模式独立。
  final Accuracy eventAccuracy;
  CalendarOptions({
    this.mode = CalendarMode.historical,
    this.dayBoundaryMode = CalendarDayBoundaryMode.fixedUtcOffset,
    this.utcOffsetMinutes = 480,
    this.meridianDeg,
    this.eventAccuracy = Accuracy.mid,
  }) {
    if (!utcOffsetMinutes.isFinite || utcOffsetMinutes.abs() > 840) {
      throw RangeError('utcOffsetMinutes must be within ±14 hours');
    }
    if (meridianDeg != null &&
        (!meridianDeg!.isFinite || meridianDeg!.abs() > 180)) {
      throw RangeError('meridianDeg must be within ±180 degrees');
    }
    if ((dayBoundaryMode == CalendarDayBoundaryMode.meanSolarMeridian) !=
        (meridianDeg != null)) {
      throw ArgumentError('meridianDeg is required only for meanSolarMeridian');
    }
  }

  /// 本地日界相对 UT1 的偏移，单位为日。
  double get localOffset =>
      dayBoundaryMode == CalendarDayBoundaryMode.fixedUtcOffset
      ? utcOffsetMinutes / 1440
      : meridianDeg! / 360;

  /// 农历结构采用的归日偏移，单位为日；非本地天文模式固定 UTC+8。
  double get structureOffset =>
      mode == CalendarMode.localAstronomical ? localOffset : 480 / 1440;
}

/// Integer civil-day label; [dayOffset] is measured in days east of UT1.
int civilDayNumber(double jdUT1, [double dayOffset = 480 / 1440]) {
  if (!jdUT1.isFinite || !dayOffset.isFinite) {
    throw ArgumentError('Civil-day arguments must be finite');
  }
  return (jdUT1 + dayOffset + 0.5).floor();
}

bool _bit(List<int> words, int index) =>
    ((words[index >> 5] >> (index & 31)) & 1) != 0;
int _popcount(int word) {
  // Avoid JS signed 32-bit multiplication differences in Dart-to-JS builds.
  var value = word, count = 0;
  while (value != 0) {
    value = (value & (value - 1)).toUnsigned(32);
    count++;
  }
  return count;
}

int _rank(List<int> words, List<int> prefixes, int index) {
  final block = index ~/ historicalRankBlockEvents;
  final wordIndex = index >> 5;
  var rank = prefixes[block];
  for (var i = block * (historicalRankBlockEvents ~/ 32); i < wordIndex; i++) {
    rank += _popcount(words[i]);
  }
  final remainder = index & 31;
  if (remainder != 0) {
    rank += _popcount(words[wordIndex] & ((1 << remainder) - 1));
  }
  return rank;
}

int _linear(List<int> segment, int index, [int phase = 0]) {
  final ticks = segment[2] + segment[3] * (index - segment[0]) + phase;
  return ((ticks + historicalCivilDayScale / 2) / historicalCivilDayScale)
      .floor();
}

/// Historical civil-day assignment, or null outside the profile's coverage.
/// [estimateJdUT1] identifies an event cycle; it is not altered or returned as
/// a corrected astronomical instant. Non-finite estimates return null, as in JS.
int? historicalEventCivilDay(HistoricalEventKind kind, double estimateJdUT1) {
  if (!estimateJdUT1.isFinite || estimateJdUT1 >= historicalProfileEndJd) {
    return null;
  }
  final profile = kind == HistoricalEventKind.solarTerm
      ? historicalSolarTerm
      : historicalNewMoon;
  final phaseIndex = kind == HistoricalEventKind.solarTerm
      ? ((estimateJdUT1 + 7 - 2451259) / 365.2422 * 24).floor()
      : ((estimateJdUT1 + 14 - 2451551) / 29.5306).floor();
  final index = phaseIndex - profile.firstPhaseIndex;
  if (index < 0 || index >= profile.eventCount) return null;
  for (final segment in profile.exactSegments) {
    if (index >= segment[0] && index < segment[0] + segment[1]) {
      return _linear(segment, index);
    }
  }
  final local = index - profile.tail[0];
  final phase = profile.phaseTicks.isEmpty
      ? 0
      : profile.phaseTicks[local % profile.phaseTicks.length];
  var day = _linear(profile.tail, index, phase);
  if (_bit(profile.residualMask, local)) {
    final rank = _rank(profile.residualMask, profile.residualRank, local);
    day += _bit(profile.residualSigns, rank) ? 1 : -1;
  }
  return day;
}
