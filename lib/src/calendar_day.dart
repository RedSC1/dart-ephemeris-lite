// Port of js-ephemeris-lite/src/calendar-day.js. Apache-2.0.
import 'historical_calendar.dart';
import 'time.dart';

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
  double? jdTT,
  double utcBoundaryEndJd = CalendarOptions.defaultUtcBoundaryEndJd,
}) {
  final utDay = civilDayNumber(jdUT1, offset);
  if (meanSolar || utDay - 0.5 - offset >= utcBoundaryEndJd) return utDay;
  // UTC and UT1 can be more than a day apart with a late cutoff.
  final tt = jdTT ?? ut1ToTt(jdUT1);
  final day = (tt + offset).floor() + 1;
  final midnight = day - 0.5 - offset;
  if (taiMinusUtcSeconds(midnight) == null) return utDay;
  if (midnight >= utcBoundaryEndJd) {
    return (utcBoundaryEndJd + offset + 0.5).ceil() - 1;
  }
  return tt < utcToTt(midnight) ? day - 1 : day;
}

double boundaryTimeToUt1(double jd, CalendarOptions o) {
  final offset = o.structureOffset;
  final midnight = (jd + offset + 0.5).floor() - 0.5 - offset;
  return o.structureMeanSolar ||
          midnight >= o.utcBoundaryEndJd ||
          taiMinusUtcSeconds(midnight) == null
      ? jd
      : utcToUt1(jd);
}
