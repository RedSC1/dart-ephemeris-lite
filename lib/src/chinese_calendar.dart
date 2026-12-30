// Port of js-ephemeris-lite/src/chinese-calendar.js. Apache-2.0.
import 'dart:math' as math;
import 'calendar_events.dart';
import 'calendar_day.dart';
import 'event_mid.dart';
import 'historical_calendar.dart';
import 'time.dart';

/// Distinguishes historical names that share a numeric month.
/// Values preserve the JS MONTH_NAME codes; do not infer leap status from names.
enum MonthName { normal, thirteen, laterNine, altTwelve, altOne, laterSameName }

/// 以指定时刻为参照，向前或向后查找节气。
enum SolarTermDirection { previous, next }

/// 节气筛选范围：全部二十四节气、十二节或十二中气。
enum SolarTermFilter { any, jie, qi }

/// 朔的天文时刻及历法指定日；两者在历史模式下可能落在不同日期。
class CalendarNewMoon {
  final JulianTime time;
  final int civilDayNumber;
  const CalendarNewMoon(this.time, this.civilDayNumber);
}

/// 节气的天文时刻、历法指定日与目标黄经。
///
/// indexFromWinterSolstice 从冬至计数，targetLongitude 为弧度。
class CalendarSolarTerm extends CalendarNewMoon {
  final int indexFromWinterSolstice;
  final double targetLongitude;
  const CalendarSolarTerm(
    super.time,
    super.civilDayNumber,
    this.indexFromWinterSolstice,
    this.targetLongitude,
  );
}

/// 计算所得农历月，含月长、闰月标志、历史月名与朔时刻。
///
/// firstCivilDayNumber 是历法归日标签，newMoon 是天文时刻，不应混用。
class LunarMonth {
  final int lunarYear,
      historicalYear,
      month,
      dayCount,
      monthBuildingBranch,
      firstCivilDayNumber;
  final bool isLeap;
  final MonthName monthName;
  final JulianTime newMoon;
  const LunarMonth({
    required this.lunarYear,
    required this.historicalYear,
    required this.month,
    required this.dayCount,
    required this.monthBuildingBranch,
    required this.firstCivilDayNumber,
    required this.isLeap,
    required this.monthName,
    required this.newMoon,
  });
}

/// 以冬至为结构边界的农历月序及气朔数据，不等同于民用年事件列表。
class ChineseCalendarYear {
  final List<CalendarSolarTerm> solarTerms;
  final List<CalendarNewMoon> newMoons;
  final List<LunarMonth> months;
  final int leapMonthIndex;
  final CalendarOptions options;
  ChineseCalendarYear._(
    List<CalendarSolarTerm> terms,
    List<CalendarNewMoon> moons,
    List<LunarMonth> months,
    this.leapMonthIndex,
    this.options,
  ) : solarTerms = List.unmodifiable(terms),
      newMoons = List.unmodifiable(moons),
      months = List.unmodifiable(months);
  int get firstWinterSolsticeDayNumber => solarTerms.first.civilDayNumber;
  int get secondWinterSolsticeDayNumber => solarTerms[24].civilDayNumber;
}

/// Input for lunar-to-solar conversion. [year] is the source lunar-year label;
/// historicalYear may differ during reforms and is returned separately.
class LunarDate {
  final int year, month, day;
  final bool isLeap;
  final MonthName monthName;
  const LunarDate({
    required this.year,
    required this.month,
    required this.day,
    this.isLeap = false,
    this.monthName = MonthName.normal,
  });
  Map<String, Object> toJson() => {
    'year': year,
    'month': month,
    'day': day,
    'isLeap': isLeap,
    'monthName': monthName.index,
  };
}

/// 农历转换结果，除输入日期字段外包含历史年份标签与当月天数。
class LunarCalendarDate extends LunarDate {
  final int historicalYear, monthDays;
  const LunarCalendarDate({
    required super.year,
    required super.month,
    required super.day,
    required super.isLeap,
    required super.monthName,
    required this.historicalYear,
    required this.monthDays,
  });
  @override
  Map<String, Object> toJson() => {
    ...super.toJson(),
    'historicalYear': historicalYear,
    'monthDays': monthDays,
  };
}

const _yearDays = 365.2422,
    _monthDays = 29.5306,
    _termDays = 15.2184,
    _twoPi = 2 * math.pi;
CalendarDate _date(int day) => calendarDateFromJulianDay(day - 0.5);
int _assigned(
  HistoricalEventKind kind,
  double estimate,
  double precise,
  CalendarOptions o, {
  double? preciseTT,
}) =>
    (o.mode == CalendarMode.historical
        ? historicalEventCivilDay(kind, estimate)
        : null) ??
    calendarBoundaryDay(
      precise,
      o.structureOffset,
      o.structureMeanSolar,
      jdTT: preciseTT,
      utcBoundaryEndJd: o.utcBoundaryEndJd,
    );
CalendarSolarTerm _term(int index, double near, CalendarOptions o) {
  final target = ((270 + 15 * index) * math.pi / 180) % _twoPi;
  final time = solveSolarLongitude(target, near, accuracy: o.eventAccuracy);
  return CalendarSolarTerm(
    time,
    _assigned(
      HistoricalEventKind.solarTerm,
      time.jdUT1,
      time.jdUT1,
      o,
      preciseTT: time.jdTT,
    ),
    index,
    target,
  );
}

CalendarNewMoon _moon(double near, CalendarOptions o) {
  final time = solveNewMoon(near, accuracy: o.eventAccuracy);
  return CalendarNewMoon(
    time,
    _assigned(
      HistoricalEventKind.newMoon,
      time.jdUT1,
      time.jdUT1,
      o,
      preciseTT: time.jdTT,
    ),
  );
}

CalendarSolarTerm _winter(double jd, CalendarOptions o) {
  final target = calendarBoundaryDay(
    jd,
    o.structureOffset,
    o.structureMeanSolar,
    utcBoundaryEndJd: o.utcBoundaryEndJd,
  );
  var event = _term(0, ut1ToTt(jd), o);
  while (event.civilDayNumber > target) {
    event = _term(0, event.time.jdTT - _yearDays, o);
  }
  for (;;) {
    final next = _term(0, event.time.jdTT + _yearDays, o);
    if (next.civilDayNumber > target) {
      break;
    }
    event = next;
  }
  return event;
}

int _monthNumber(int sequence) =>
    const [11, 12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10][sequence % 12];

class _Month {
  int lunarYear = 0, historicalYear = 0, month = 0, monthBuildingBranch = 0;
  bool isLeap = false;
  MonthName monthName = MonthName.normal;
  final int dayCount, firstCivilDayNumber;
  final JulianTime newMoon;
  _Month(this.dayCount, this.firstCivilDayNumber, this.newMoon);
  LunarMonth freeze() => LunarMonth(
    lunarYear: lunarYear,
    historicalYear: historicalYear,
    month: month,
    dayCount: dayCount,
    monthBuildingBranch: monthBuildingBranch,
    firstCivilDayNumber: firstCivilDayNumber,
    isLeap: isLeap,
    monthName: monthName,
    newMoon: newMoon,
  );
}

void _assignYears(List<_Month> months) {
  final starts = <int>[];
  for (var i = 0; i < months.length; i++) {
    final m = months[i];
    if (m.month == 1 && !m.isLeap && m.monthName != MonthName.altOne) {
      starts.add(i);
    }
  }
  if (starts.isNotEmpty) {
    var firstYear = 0;
    for (var boundary = 0; boundary < starts.length; boundary++) {
      final first = starts[boundary],
          next = boundary + 1 < starts.length
              ? starts[boundary + 1]
              : months.length;
      final start = months[first].firstCivilDayNumber;
      final end = boundary + 1 < starts.length
          ? months[next].firstCivilDayNumber
          : start + 180;
      final year = _date(((start + end) / 2).floor()).year;
      if (boundary == 0) {
        firstYear = year;
      }
      for (var i = first; i < next; i++) {
        months[i].lunarYear = year;
        months[i].historicalYear = year;
      }
    }
    for (var i = 0; i < starts[0]; i++) {
      months[i].lunarYear = firstYear - 1;
      months[i].historicalYear = firstYear - 1;
    }
  } else {
    for (final m in months) {
      final year = _date(m.firstCivilDayNumber).year;
      m.lunarYear = m.month >= 11 ? year - 1 : year;
      m.historicalYear = m.lunarYear;
    }
  }
}

/// 构造 [jdUT1] 所在冬至周期的气朔与农历月序。
///
/// 输入为 UT1 儒略日；历法模式及天文精度由 CalendarOptions 分别控制。
///
/// 包含前一个冬至附近的 25 个节气、15 个朔与 14 个月。
/// 月序使用历法指定日构造，而不是对 TT 直接取整。
ChineseCalendarYear calculateChineseCalendarYear(
  double jdUT1, {
  CalendarOptions? options,
}) {
  if (!jdUT1.isFinite) {
    throw ArgumentError.value(jdUT1, 'jdUT1');
  }
  final o = options ?? CalendarOptions();
  final winter = _winter(jdUT1, o), terms = <CalendarSolarTerm>[];
  terms.add(winter);
  for (var i = 1; i < 25; i++) {
    terms.add(_term(i, terms.last.time.jdTT + _termDays, o));
  }
  var moon = _moon(winter.time.jdTT, o);
  while (moon.civilDayNumber > winter.civilDayNumber) {
    moon = _moon(moon.time.jdTT - _monthDays, o);
  }
  for (;;) {
    final next = _moon(moon.time.jdTT + _monthDays, o);
    if (next.civilDayNumber > winter.civilDayNumber) {
      break;
    }
    moon = next;
  }
  final moons = <CalendarNewMoon>[moon];
  while (moons.length < 15) {
    moons.add(_moon(moons.last.time.jdTT + _monthDays, o));
  }
  final sequence = List.generate(14, (i) => i);
  var leap = -1;
  if (moons[13].civilDayNumber <= terms[24].civilDayNumber) {
    leap = 1;
    while (leap < 13 &&
        moons[leap + 1].civilDayNumber > terms[2 * leap].civilDayNumber) {
      leap++;
    }
    for (var i = leap; i < sequence.length; i++) {
      sequence[i]--;
    }
  }
  final historical = o.mode == CalendarMode.historical;
  final months = <_Month>[];
  for (var i = 0; i < 14; i++) {
    final first = moons[i].civilDayNumber,
        count = moons[i + 1].civilDayNumber - first;
    final jingchu = historical && count == 28 && first == 1807696;
    if (!jingchu && (count < 29 || count > 30)) {
      // A late cutoff stretches the last UTC day, not the physical lunation.
      final lastUtc =
          (o.utcBoundaryEndJd + o.structureOffset + 0.5).ceilToDouble() - 1;
      final span = moons[i + 1].time.jdUT1 - moons[i].time.jdUT1;
      final shortened =
          !o.structureMeanSolar &&
          count > 0 &&
          count < 29 &&
          first <= lastUtc &&
          lastUtc <= first + count &&
          span >= 29 &&
          span < 30;
      if (!shortened) {
        throw RangeError(
          'invalid lunar month length $count at civil day $first',
        );
      }
    }
    months.add(_Month(count, first, moons[i].time));
  }
  final yearHint =
      ((terms.first.civilDayNumber - 2451545 + 190) / _yearDays).floor() + 2000;
  if (historical && yearHint >= -721 && yearHint <= -104) {
    final starts = <int>[], bases = <int>[], names = <MonthName>[];
    for (var i = 0; i < 3; i++) {
      final year = yearHint + i - 1;
      double? estimate;
      var base = 2, name = MonthName.thirteen;
      if (year >= -721) {
        estimate =
            1457698 + (0.342 + (year + 721) * 12.368422).floor() * _monthDays;
      }
      if (year >= -479) {
        estimate =
            1546083 + (0.5 + (year + 479) * 12.368422).floor() * _monthDays;
      }
      if (year >= -220) {
        estimate =
            1640641 + (0.866 + (year + 220) * 12.369).floor() * _monthDays;
        base = 11;
        name = MonthName.laterNine;
      }
      if (estimate == null) {
        throw RangeError('historical month table does not cover this year');
      }
      starts.add(_assigned(HistoricalEventKind.newMoon, estimate, estimate, o));
      bases.add(base);
      names.add(name);
    }
    for (var i = 0; i < months.length; i++) {
      var era = 2;
      while (era > 0 && moons[i].civilDayNumber < starts[era]) {
        era--;
      }
      final offset = ((moons[i].civilDayNumber - starts[era] + 15) / _monthDays)
              .floor(),
          m = months[i];
      m.historicalYear = yearHint + era - 1;
      m.lunarYear = yearHint + era - 1 - (bases[era] == 11 ? 1 : 0);
      m.monthBuildingBranch = sequence[i] % 12;
      if (offset < 12) {
        m.month = _monthNumber(offset + bases[era]);
      } else {
        m.monthName = names[era];
        m.month = names[era] == MonthName.thirteen ? 13 : 9;
        m.isLeap = true;
      }
    }
    leap = -1;
  } else {
    for (var i = 0; i < months.length; i++) {
      final m = months[i], s = sequence[i];
      m.monthBuildingBranch = s % 12;
      m.month = _monthNumber(s);
      m.isLeap = i == leap;
      if (!historical) {
        continue;
      }
      final day = m.firstCivilDayNumber;
      if ((day >= 1724360 && day <= 1729794) ||
          (day >= 1807724 && day <= 1808699)) {
        m.month = _monthNumber(s + 1);
      } else if (day >= 1999349 && day <= 1999467) {
        m.month = _monthNumber(s + 2);
      } else if (day >= 1973067 && day <= 1977052) {
        if (s % 12 == 0) {
          m.month = 1;
        }
        if (s == 2) {
          m.month = 1;
          m.monthName = MonthName.altOne;
        }
      }
      if (day == 1729794 || day == 1808699) {
        m.month = 12;
        m.monthName = MonthName.altTwelve;
      }
      if (day == 1977112 || day == 1999526) {
        m.monthName = MonthName.laterSameName;
      }
    }
    _assignYears(months);
    if (historical) {
      for (final m in months) {
        if (m.firstCivilDayNumber >= 1640641 &&
            m.firstCivilDayNumber < 1683490) {
          m.historicalYear = m.lunarYear + 1;
        }
      }
    }
  }
  return ChineseCalendarYear._(
    terms,
    moons,
    months.map((m) => m.freeze()).toList(),
    leap,
    o,
  );
}

/// 将民用历日期转换为农历日期。
///
/// 历史特殊月名与闰月标志分别保留；日期不是 DateTime 时间戳。
/// 改历期间重复的年份／月标可能使反向转换存在歧义。
LunarCalendarDate solarToLunar(CalendarDate date, {CalendarOptions? options}) {
  final o = options ?? CalendarOptions();
  final target =
      (julianDay(year: date.year, month: date.month, day: date.day) + 0.5)
          .floor();
  final roundtrip = _date(target);
  if (roundtrip.year != date.year ||
      roundtrip.month != date.month ||
      roundtrip.day != date.day) {
    throw RangeError('invalid solar date');
  }
  final year = calculateChineseCalendarYear(
    boundaryTimeToUt1(target - o.structureOffset, o),
    options: o,
  );
  for (final m in year.months) {
    if (m.firstCivilDayNumber >= year.secondWinterSolsticeDayNumber) {
      break;
    }
    if (target < m.firstCivilDayNumber ||
        target >= m.firstCivilDayNumber + m.dayCount) {
      continue;
    }
    return LunarCalendarDate(
      year: m.lunarYear,
      historicalYear: m.historicalYear,
      month: m.month,
      day: target - m.firstCivilDayNumber + 1,
      isLeap: m.isLeap,
      monthDays: m.dayCount,
      monthName: m.monthName,
    );
  }
  throw RangeError('solar date is outside the calculated lunar window');
}

/// 将 UT1 儒略日代表的物理瞬间转换为所选历法的农历日期。
LunarCalendarDate instantToLunar(double jdUT1, {CalendarOptions? options}) {
  final o = options ?? CalendarOptions();
  return solarToLunar(
    _date(
      calendarBoundaryDay(
        jdUT1,
        o.localOffset,
        o.localMeanSolar,
        utcBoundaryEndJd: o.utcBoundaryEndJd,
      ),
    ),
    options: o,
  );
}

Iterable<LunarMonth> _lunarYearMonths(int year, CalendarOptions o) sync* {
  for (var offset = 0; offset <= 1; offset++) {
    final anchor =
        julianDay(year: year + offset, month: 6, day: 1, hour: 12) -
        o.structureOffset;
    final window = calculateChineseCalendarYear(
      boundaryTimeToUt1(anchor, o),
      options: o,
    );
    for (final m in window.months) {
      if (m.firstCivilDayNumber >= window.secondWinterSolsticeDayNumber) {
        break;
      }
      yield m;
    }
  }
}

/// 将农历标签反查为民用日期。
///
/// 历史特殊月份应同时提供 monthName 和 isLeap。改历期间重复标签
/// 沿用首个匹配结果，不保证所有历史边界都能无歧义往返。
CalendarDate lunarToSolar(LunarDate date, {CalendarOptions? options}) {
  if (date.month < 1 || date.month > 13 || date.day < 1 || date.day > 30) {
    throw RangeError('invalid lunar date');
  }
  for (final m in _lunarYearMonths(date.year, options ?? CalendarOptions())) {
    if (m.lunarYear != date.year ||
        m.month != date.month ||
        m.isLeap != date.isLeap ||
        m.monthName != date.monthName) {
      continue;
    }
    if (date.day > m.dayCount) {
      throw RangeError('lunar day is outside the month');
    }
    return _date(m.firstCivilDayNumber + date.day - 1);
  }
  throw RangeError('lunar date not found');
}

/// 返回指定农历月份的天数；闰月和历史月名由命名参数区分。
int getLunarMonthDays(
  int lunarYear,
  int monthNumber, {
  bool isLeap = false,
  CalendarOptions? options,
}) {
  if (monthNumber < 1 || monthNumber > 13) {
    throw RangeError('invalid lunar month');
  }
  int? exceptional;
  for (final m in _lunarYearMonths(lunarYear, options ?? CalendarOptions())) {
    if (m.lunarYear != lunarYear ||
        m.month != monthNumber ||
        m.isLeap != isLeap) {
      continue;
    }
    if (m.monthName == MonthName.normal) {
      return m.dayCount;
    }
    exceptional ??= m.dayCount;
  }
  if (exceptional != null) {
    return exceptional;
  }
  throw RangeError('lunar month not found');
}

/// Previous includes an exact astronomical boundary; next excludes it.
CalendarSolarTerm findSolarTerm(
  double jdUT1, {
  SolarTermDirection direction = SolarTermDirection.previous,
  SolarTermFilter filter = SolarTermFilter.any,
  CalendarOptions? options,
}) {
  if (!jdUT1.isFinite) {
    throw ArgumentError.value(jdUT1, 'jdUT1');
  }
  final o = options ?? CalendarOptions(), tt = ut1ToTt(jdUT1);
  const stepAngle = math.pi / 12;
  final step = ((solarLongitudeState(tt).value % _twoPi) / stepAngle).floor();
  CalendarSolarTerm? best;
  for (var offset = -3; offset <= 3; offset++) {
    final longitudeStep = step + offset, id = (longitudeStep + 5) % 24;
    if (filter != SolarTermFilter.any &&
        (filter == SolarTermFilter.jie ? (id & 1) != 0 : (id & 1) == 0)) {
      continue;
    }
    final target = (longitudeStep % 24) * stepAngle;
    final time = solveSolarLongitude(
      target,
      tt + offset * _termDays,
      accuracy: o.eventAccuracy,
    );
    final candidate = CalendarSolarTerm(
      time,
      _assigned(
        HistoricalEventKind.solarTerm,
        time.jdUT1,
        time.jdUT1,
        o,
        preciseTT: time.jdTT,
      ),
      (id + 1) % 24,
      target,
    );
    final difference = time.jdUT1 - jdUT1,
        next = direction == SolarTermDirection.next;
    if (!(next ? difference > 1e-10 : difference <= 1e-10)) {
      continue;
    }
    if (best != null &&
        (next
            ? time.jdUT1 >= best.time.jdUT1
            : time.jdUT1 <= best.time.jdUT1)) {
      continue;
    }
    best = candidate;
  }
  if (best == null) {
    throw RangeError('solar term not found');
  }
  return best;
}

/// 查询民用年内指定的节气。
///
/// 节气序号从春分 0 开始；结果分别保留天文时刻和历法归日。
///
/// 春分为 0，冬至为 18；19～23 对应该民用年一月至三月的节气。
CalendarSolarTerm getSpecificSolarTerm(
  int civilYear,
  int termIndexFromVernalEquinox, {
  CalendarOptions? options,
}) {
  final index = termIndexFromVernalEquinox;
  if (index < 0 || index >= 24) {
    throw RangeError('term index must be 0..23');
  }
  final o = options ?? CalendarOptions();
  final winter = _winter(julianDay(year: civilYear, month: 6, day: 1), o);
  final fromWinter = index >= 19 ? index - 18 : index + 6;
  return _term(fromWinter, winter.time.jdTT + fromWinter * _termDays, o);
}

CalendarSolarTerm getPreviousSolarTerm(
  double jdUT1, {
  CalendarOptions? options,
}) => findSolarTerm(jdUT1, options: options);
CalendarSolarTerm getNextSolarTerm(double jdUT1, {CalendarOptions? options}) =>
    findSolarTerm(jdUT1, direction: SolarTermDirection.next, options: options);
CalendarSolarTerm getPreviousJie(double jdUT1, {CalendarOptions? options}) =>
    findSolarTerm(jdUT1, filter: SolarTermFilter.jie, options: options);
CalendarSolarTerm getNextJie(double jdUT1, {CalendarOptions? options}) =>
    findSolarTerm(
      jdUT1,
      direction: SolarTermDirection.next,
      filter: SolarTermFilter.jie,
      options: options,
    );
CalendarSolarTerm getPreviousQi(double jdUT1, {CalendarOptions? options}) =>
    findSolarTerm(jdUT1, filter: SolarTermFilter.qi, options: options);
CalendarSolarTerm getNextQi(double jdUT1, {CalendarOptions? options}) =>
    findSolarTerm(
      jdUT1,
      direction: SolarTermDirection.next,
      filter: SolarTermFilter.qi,
      options: options,
    );
