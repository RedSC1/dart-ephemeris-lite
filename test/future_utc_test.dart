import 'package:ephemeris_lite/src/calendar_day.dart';
import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

void main() {
  test('late UTC cutoff shortens only the transition month', () {
    final opts = CalendarOptions(utcBoundaryEndJd: 5337193);
    for (final day in [1, 2, 3, 27, 28]) {
      final solar = CalendarDate(
        year: 9900,
        month: day <= 12 ? 8 : 9,
        day: day <= 12 ? 19 + day : day - 12,
      );
      final lunar = solarToLunar(solar, options: opts);
      expect(lunar.day, day == 28 ? 1 : day);
      if (day < 28) expect(lunar.monthDays, 27);
      final back = lunarToSolar(lunar, options: opts);
      expect([back.year, back.month, back.day], [9900, solar.month, solar.day]);
    }
  });
  test(
    '2016 positive leap second belongs to Dec 31 UTC and Jan 1 in Beijing',
    () {
      final midnight = utcToTt(2457754.5);
      final beijing = utcToTt(2457754.5 - 8 / 24);
      void check(double tt, double offset, int expected) {
        final opts = CalendarOptions(
          mode: CalendarMode.localAstronomical,
          utcOffsetMinutes: offset,
        );
        final time = JulianTime.fromTT(tt);
        final date = instantToLunar(time.jdUT1, options: opts);
        expect([date.year, date.month, date.day], [2016, 12, expected]);
        expect(
          calendarBoundaryDay(time.jdUT1, offset / 1440, false, jdTT: tt),
          expected == 3 ? 2457754 : 2457755,
        );
      }

      // The final second before UTC midnight is 23:59:60.
      for (final seconds in [-1.5, -1.0, -0.5, -0.001, 0.0, 0.5]) {
        check(midnight + seconds / 86400, 0, seconds < 0 ? 3 : 4);
        check(midnight + seconds / 86400, 480, 4);
      }
      check(beijing - 0.5 / 86400, 480, 3);
      check(beijing, 480, 4);
    },
  );

  test('the calendar cutoff never changes UTC or reverses an existing day', () {
    const cut = 2792177.9513070467;
    for (final u in [cut - 1 / 86400, cut + 1 / 86400, 4000000.0]) {
      final utc = ut1ToUtc(u);
      expect(taiMinusUtcSeconds(utc), 37);
      expect(ttToUtc(ut1ToTt(u)), closeTo(utc, 1e-9));
      expect(utcToUt1(utc), closeTo(u, 1e-9));
    }
    // UTC−11:30 puts the crossing between the two candidate midnights.
    for (final s in [-1, 1]) {
      expect(calendarBoundaryDay(cut + s / 86400, -690 / 1440, false), 2792178);
    }
  });

  test(
    'calendar-specific UTC cutoff controls lunar dates and event tables',
    () {
      const midnight = 2792451 - 0.5 - 8 / 24;
      for (final end in [2792453.0, double.infinity, midnight]) {
        final opts = CalendarOptions(
          mode: CalendarMode.chinaAstronomical,
          utcBoundaryEndJd: end,
        );
        final utc = end != midnight;
        final day = instantToLunar(midnight - 0.5 / 24, options: opts);
        expect(day.day, utc ? 30 : 29);
        expect(lunarToSolar(day, options: opts).day, utc ? 15 : 14);
        final event = getQiShuoYear(
          2933,
          options: opts,
        ).events.firstWhere((e) => e.localCivilDayNumber == 2792452);
        expect(event.assignedCivilDayNumber, utc ? 2792452 : 2792451);
      }
      for (final end in [double.nan, double.negativeInfinity]) {
        expect(() => CalendarOptions(utcBoundaryEndJd: end), throwsRangeError);
      }
      expect(
        calendarBoundaryDay(
          5008295,
          0,
          false,
          utcBoundaryEndJd: double.infinity,
        ),
        (ut1ToUtc(5008295) + 0.5).floor(),
      );
      expect(
        calendarBoundaryDay(
          5008295,
          0,
          true,
          utcBoundaryEndJd: double.infinity,
        ),
        5008295,
      );
    },
  );

  test('Beijing midnight and new moon after the cutoff', () {
    final opts = CalendarOptions(mode: CalendarMode.chinaAstronomical);
    // At 15:30 UT1 Beijing has passed midnight only before the cutoff.
    List<int> days(double jd) => [
      for (final h in [2.5, 3.5, 4.5])
        instantToLunar(jd + h / 24, options: opts).day,
    ];
    expect(days(2792177), [21, 22, 22]);
    expect(days(2792178), [22, 22, 23]);
    final year = calculateChineseCalendarYear(2792451, options: opts);
    final m = year.months.firstWhere((x) => x.firstCivilDayNumber == 2792451);
    expect((m.newMoon.jdUTC + 8 / 24 + 0.5).floor(), 2792452);
    final event = getQiShuoYear(
      2933,
      options: opts,
    ).events.firstWhere((e) => e.assignedCivilDayNumber == 2792451);
    expect(event.localCivilDayNumber, 2792452);
    const midnight = 2792451 - 0.5 - 8 / 24;
    final prev = instantToLunar(midnight - 1 / 86400, options: opts);
    final start = instantToLunar(midnight, options: opts);
    expect(
      [prev.day, prev.monthDays, start.day, start.monthDays],
      [29, 29, 1, 30],
    );
    final date = lunarToSolar(start, options: opts);
    expect([date.year, date.month, date.day], [2933, 5, 15]);
  });

  test('months crossing the cutoff are contiguous and round-trip', () {
    final opts = CalendarOptions(mode: CalendarMode.chinaAstronomical);
    final leaps = <List<int>>[];
    int? next;
    for (var year = 2930; year <= 2935; year++) {
      final w = calculateChineseCalendarYear(
        julianDay(year: year, month: 6, day: 1),
        options: opts,
      );
      for (final m in w.months.take(w.leapMonthIndex < 0 ? 12 : 13)) {
        if (next != null) expect(m.firstCivilDayNumber, next);
        next = m.firstCivilDayNumber + m.dayCount;
        expect(m.dayCount, anyOf(29, 30));
        if (m.isLeap) leaps.add([m.lunarYear, m.month]);
        for (final day in [1, m.dayCount]) {
          final date = LunarDate(
            year: m.lunarYear,
            month: m.month,
            isLeap: m.isLeap,
            day: day,
          );
          final solar = lunarToSolar(date, options: opts);
          expect(
            julianDay(
              year: solar.year,
              month: solar.month,
              day: solar.day,
              hour: 12,
            ),
            m.firstCivilDayNumber + day - 1,
          );
          final result = solarToLunar(solar, options: opts);
          expect(
            [result.year, result.month, result.isLeap, result.day],
            [date.year, date.month, date.isLeap, day],
          );
        }
      }
    }
    expect(leaps, [
      [2932, 7],
      [2935, 5],
    ]);
  });
}
