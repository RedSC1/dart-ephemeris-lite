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

int calendarBoundaryDay(
  double jdUT1,
  double offset,
  bool meanSolar, {
  double? jdUTC,
}) => civilDayNumber(meanSolar ? jdUT1 : (jdUTC ?? ut1ToUtc(jdUT1)), offset);

double boundaryTimeToUt1(double jd, bool meanSolar) =>
    meanSolar ? jd : utcToUt1(jd);
