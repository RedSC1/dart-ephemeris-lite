import 'package:ephemeris_lite/src/calendar_day.dart';
import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

void main() {
  test('the calendar cutoff never changes UTC or reverses an existing day', () {
    const cut = 2792279.705217725;
    for (final u in [cut - 1 / 86400, cut + 1 / 86400, 4000000.0]) {
      final utc = ut1ToUtc(u);
      expect(taiMinusUtcSeconds(utc), 37);
      expect(ttToUtc(ut1ToTt(u)), closeTo(utc, 1e-9));
      expect(utcToUt1(utc), closeTo(u, 1e-9));
    }
    // UTC−05:30 puts the crossing between the two candidate midnights.
    for (final s in [-1, 1]) {
      expect(calendarBoundaryDay(cut + s / 86400, -330 / 1440, false), 2792280);
    }
  });

  test('Beijing midnight and new moon after the cutoff', () {
    final opts = CalendarOptions(mode: CalendarMode.chinaAstronomical);
    // At 15:30 UT1 Beijing has passed midnight only before the cutoff.
    List<int> days(double jd) => [
      for (final h in [2.5, 3.5, 4.5])
        instantToLunar(jd + h / 24, options: opts).day,
    ];
    expect(days(2792279), [6, 7, 7]);
    expect(days(2792280), [7, 7, 8]);
    final year = calculateChineseCalendarYear(2792451, options: opts);
    final m = year.months.firstWhere((x) => x.firstCivilDayNumber == 2792451);
    expect((m.newMoon.jdUTC + 8 / 24 + 0.5).floor(), 2792452);
    final event = getQiShuoYear(2933, options: opts).events.firstWhere(
      (e) => e.assignedCivilDayNumber == 2792451,
    );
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
