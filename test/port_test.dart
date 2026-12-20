import 'dart:convert';
import 'dart:io';
import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

void main() {
  final oracle =
      jsonDecode(File('test/fixtures/js_oracles.json').readAsStringSync())
          as Map<String, dynamic>;
  test('Delta-T agrees with JS across joins and future model', () {
    for (final row in oracle['deltaT'] as List) {
      expect(
        deltaTSeconds((row['year'] as num).toDouble()),
        closeTo(row['value'] as num, 1e-8),
        reason: 'year ${row['year']}',
      );
    }
  });
  test('hybrid calendar, decimal years and TT/UT1 agree with JS', () {
    for (final row in oracle['time'] as List) {
      final c = row['civil'];
      final jd = julianDay(
        year: c['year'],
        month: c['month'],
        day: c['day'],
        hour: c['hour'],
        minute: c['minute'],
        second: c['second'],
      );
      expect(jd, row['jd']);
      final result = calendarDateFromJulianDay(jd).toJson();
      for (final field in ['year', 'month', 'day', 'hour', 'minute']) {
        expect(result[field], row['roundtrip'][field]);
      }
      expect(result['second'], closeTo(row['roundtrip']['second'], 1e-8));
      expect(decimalYearFromJulianDay(jd), closeTo(row['decimalYear'], 1e-10));
      final instant = JulianTime.fromUT1(jd);
      expect(instant.jdTT, closeTo(row['instant']['jdTT'], 1e-9));
      expect(JulianTime.fromTT(instant.jdTT).jdUT1, closeTo(jd, 1e-9));
    }
  });
  test('1107 position/velocity states agree with JS in all three tiers', () {
    for (final row in oracle['states'] as List) {
      final jd = (row['jd'] as num).toDouble(),
          accuracy = Accuracy.values.byName(row['accuracy']);
      final body = row['body'] as String;
      final state = body == 'moon'
          ? moonState(jd, accuracy: accuracy)
          : planetHeliocentricState(
              Planet.values.byName(body),
              jd,
              accuracy: accuracy,
            );
      for (var i = 0; i < 3; i++) {
        expect(
          state.position[i],
          closeTo(row['position'][i], body == 'moon' ? 1e-6 : 1e-11),
          reason: '$body $jd $accuracy position $i',
        );
        expect(
          state.velocity[i],
          closeTo(row['velocity'][i], body == 'moon' ? 1e-6 : 1e-11),
          reason: '$body $jd $accuracy velocity $i',
        );
      }
    }
  });
  test('civil validation and historical calendar gap', () {
    expect(
      () => ZonedTime(year: 1582, month: 10, day: 10, offsetMinutes: 480),
      throwsArgumentError,
    );
    expect(
      () => ZonedTime(year: 1900, month: 2, day: 29, offsetMinutes: 0),
      throwsArgumentError,
    );
    expect(
      () => ZonedTime(year: 2000, month: 1, day: 1, offsetMinutes: 841),
      throwsArgumentError,
    );
    expect(
      () => ZonedTime(
        year: 2000,
        month: 1,
        day: 1,
        second: double.nan,
        offsetMinutes: 0,
      ),
      throwsArgumentError,
    );
    expect(() => earthState(double.nan), throwsArgumentError);
    expect(
      () =>
          JulianTime.fromValues(jdUT1: j2000, jdTT: j2000, deltaTSeconds: 100),
      throwsArgumentError,
    );
    expect(
      julianDay(year: 1582, month: 10, day: 15) -
          julianDay(year: 1582, month: 10, day: 4),
      1,
    );
  });
  test('DateTime is an instant, fixed offset selects wall clock', () {
    final utc = DateTime.utc(2000, 1, 1, 12);
    final t = JulianTime.fromDateTime(utc);
    expect(t.jdUTC, j2000);
    expect(t.jdUT1, isNot(j2000));
    expect(t.toDateTime(), utc);
    expect(t.toZonedTime(480).hour, 20);
    expect(
      ZonedTime.fromDateTime(utc, offsetMinutes: 480).toJulianTime().jdUTC,
      j2000,
    );
  });
  test('rubber seconds and leap seconds match the JS time-scale table', () {
    double fromMjd(double mjd) => mjd + 2400000.5;
    expect(taiMinusUtcSeconds(fromMjd(36933.999)), isNull);
    expect(taiMinusUtcSeconds(fromMjd(36934)), closeTo(0.943482, 1e-12));
    expect(taiMinusUtcSeconds(fromMjd(37300)), closeTo(1.422818, 1e-12));
    expect(taiMinusUtcSeconds(fromMjd(37512)), closeTo(1.64757, 1e-12));
    expect(taiMinusUtcSeconds(fromMjd(38942)), closeTo(3.974706, 1e-12));
    expect(taiMinusUtcSeconds(fromMjd(41317)), 10);
    expect(taiMinusUtcSeconds(fromMjd(41499) - 1 / secondsPerDay), 10);
    expect(taiMinusUtcSeconds(fromMjd(41499)), 11);
    expect(taiMinusUtcSeconds(fromMjd(57754)), 37);
  });
  test(
    'modern annual Delta-T knots reproduce IERS 20 C04 January 1 values',
    () {
      const expected = {
        1962: 33.9972242,
        1970: 40.1806283,
        1971: 41.1694978,
        1972: 42.2294859,
        1973: 43.3734056,
        2000: 63.8285276,
        2025: 69.1376779,
      };
      for (final entry in expected.entries) {
        final jd = julianDay(year: entry.key, month: 1, day: 1);
        expect(deltaTSecondsFromUt1(jd), closeTo(entry.value, 1e-7));
      }
    },
  );
  test('UTC, TT and estimated UT1 round trip as one instant', () {
    final utc1972 = julianDay(year: 1972, month: 1, day: 1);
    expect(
      (utcToUt1(utc1972) - utc1972) * secondsPerDay,
      closeTo(-0.0454859, 3e-5),
    );

    final utc = julianDay(year: 2025, month: 1, day: 29, hour: 4, minute: 30);
    final tt = utcToTt(utc), ut1 = utcToUt1(utc);
    expect((tt - utc) * secondsPerDay, closeTo(69.184, 3e-5));
    expect((tt - ut1) * secondsPerDay, closeTo(deltaTSecondsFromTt(tt), 3e-5));
    expect(ttToUtc(tt), closeTo(utc, 1e-12));
    expect(ut1ToUtc(ut1), closeTo(utc, 1e-12));
  });
  test('TT to UTC uses the actual 1960 historical entry boundary', () {
    final start = julianDay(year: 1960, month: 1, day: 1);
    for (final seconds in [-60, -1, 0, 1, 10, 35, 36, 60]) {
      final utc = start + seconds / secondsPerDay;
      expect(ttToUtc(utcToTt(utc)), closeTo(utc, 5e-10));
      expect(JulianTime.fromUTC(utc).jdUTC, closeTo(utc, 5e-10));
      expect(ut1ToUtc(utcToUt1(utc)), closeTo(utc, 5e-10));
    }
  });
  test('ZonedTime converts directly between fixed offsets', () {
    final china = ZonedTime(
      year: 2025,
      month: 1,
      day: 29,
      hour: 12,
      minute: 30,
      second: 15.25,
      offsetMinutes: 480,
    );
    final utc = china.toUtc();
    expect(utc.offsetMinutes, 0);
    expect(
      [utc.year, utc.month, utc.day, utc.hour, utc.minute],
      [2025, 1, 29, 4, 30],
    );
    expect(utc.second, closeTo(15.25, 5e-5));
    expect(
      utc.toZonedTime(480).toJulianTime().jdUT1,
      closeTo(china.toJulianTime().jdUT1, 1e-12),
    );
  });
  test('state results are immutable; centers and units remain explicit', () {
    final e = earthState(j2000),
        m = moonState(j2000),
        emb = embState(j2000),
        h = moonHeliocentricState(j2000),
        sun = sunGeocentricState(j2000);
    expect(() => e.position[0] = 0, throwsUnsupportedError);
    for (var i = 0; i < 3; i++) {
      expect(
        emb.position[i] - e.position[i],
        closeTo(m.position[i] / ((1 + earthMoonMassRatio) * auKm), 1e-15),
      );
      expect(
        h.position[i] - e.position[i],
        closeTo(m.position[i] / auKm, 1e-15),
      );
      expect(sun.position[i], -e.position[i]);
      expect(planetGeocentricState(Planet.earth, j2000).position[i], 0);
    }
  });
}
