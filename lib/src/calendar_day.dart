// Port of js-ephemeris-lite/src/calendar-day.js. Apache-2.0.
import 'historical_calendar.dart';
import 'time.dart';

// Internal helpers: fixed clock boundaries use UTC, mean-solar boundaries UT1.
extension CalendarBoundary on CalendarOptions {
  bool get localMeanSolar =>
      dayBoundaryMode == CalendarDayBoundaryMode.meanSolarMeridian;

  bool get structureMeanSolar =>
      mode == CalendarMode.localAstronomical && localMeanSolar;
}

// Choose once per candidate midnight. If the limit is crossed between
// UTC and UT1 midnight, never undo a day that has already begun.
bool _useUt1Boundary(double midnight) {
  final offset = taiMinusUtcSeconds(midnight);
  if (offset == null) return true;
  final dt = deltaTSecondsFromUt1(utcToUt1(midnight));
  return (dt - (offset + 32.184)).abs() > 3600;
}

int calendarBoundaryDay(
  double jdUT1,
  double offset,
  bool meanSolar, {
  double? jdUTC,
}) {
  final utDay = civilDayNumber(jdUT1, offset);
  if (meanSolar) return utDay;
  final day = civilDayNumber(jdUTC ?? ut1ToUtc(jdUT1), offset);
  return day != utDay && _useUt1Boundary(day - 0.5 - offset) ? utDay : day;
}

double boundaryTimeToUt1(double jd, bool meanSolar) =>
    meanSolar || _useUt1Boundary(jd) ? jd : utcToUt1(jd);
