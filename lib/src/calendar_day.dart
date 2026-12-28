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
  double? jdTT,
}) {
  if (meanSolar) return civilDayNumber(jdUT1, offset);
  // Only the nearest local UT1 midnight can move (by at most one hour).
  // Compare in TT: a UTC JD cannot distinguish 23:59:60 from 00:00:00.
  final day = (jdUT1 + offset).floor() + 1;
  final midnight = day - 0.5 - offset;
  final boundaryTT = _useUt1Boundary(midnight)
      ? ut1ToTt(midnight)
      : utcToTt(midnight);
  return (jdTT ?? ut1ToTt(jdUT1)) < boundaryTT ? day - 1 : day;
}

double boundaryTimeToUt1(double jd, bool meanSolar) =>
    meanSolar || _useUt1Boundary(jd) ? jd : utcToUt1(jd);
