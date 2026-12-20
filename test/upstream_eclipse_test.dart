// Regression scenarios from JS test/eclipses.test.js; original bounds retained.
import 'dart:convert';
import 'dart:io';
import 'package:ephemeris_lite/ephemeris_lite.dart';
import 'package:test/test.dart';

JulianTime tt(num days) => JulianTime.fromTT(2451545 + days.toDouble());
void main() {
  test('PMO 2026 swept solar path width', () {
    expect(getSolarEclipseDetails(tt(9719.5))!.pathWidthKm, closeTo(300.3, 5));
  });
  test('swept core width matches Taiyin 1.4.0 at low solar altitudes', () {
    for (final (jd, expected, tolerance) in [
      (2461265.241038399749, 299.34157379, .03),
      (2446707.296005783603, 31.24043210, .03),
      (2446382.091283923015, 722.76535020, .05),
      (2463687.251804860774, 833.34480806, .05),
    ]) {
      expect(
        getSolarEclipseDetails(JulianTime.fromTT(jd))!.pathWidthKm,
        closeTo(expected, tolerance),
        reason: '$jd',
      );
    }
    // Independent dense-envelope reference where the native route reports
    // NaN; native topocentric geometry was checked on both sides.
    for (final (jd, expected) in [
      (2519322.443244146, 934.82334978),
      (2452790.673176718, 1223.40988260),
    ]) {
      expect(
        getSolarEclipseDetails(JulianTime.fromTT(jd))!.pathWidthKm,
        closeTo(expected, .02),
        reason: '$jd',
      );
    }
  });
  test('old Dart independent 2025 PMO lunar eclipse TD table', () {
    final e = getLunarEclipseDetails(tt(9380.5))!;
    final pmo = [
      2460926.144444444,
      2460926.186041667,
      2460926.230208333,
      2460926.259027778,
      2460926.287777778,
      2460926.331944444,
      2460926.373472222,
    ];
    final names = [
      LunarEclipseContact.penumbralBegin,
      LunarEclipseContact.partialBegin,
      LunarEclipseContact.totalBegin,
      LunarEclipseContact.maximum,
      LunarEclipseContact.totalEnd,
      LunarEclipseContact.partialEnd,
      LunarEclipseContact.penumbralEnd,
    ];
    for (var i = 0; i < names.length; i++) {
      expect(
        (e.contacts[names[i]]!.jdTT - pmo[i]) * 86400,
        closeTo(0, 7),
        reason: names[i].name,
      );
    }
  });
  test(
    'mean-radius lunar contacts match Taiyin 1.4.0 native semi-analytic',
    () {
      const cases = [
        (
          2459891.95,
          LunarEclipseKind.total,
          <double?>[
            2459891.834619801491,
            2459891.882013783790,
            2459891.928805386648,
            2459891.958584294654,
            2459891.988349018153,
            2459892.035129913129,
            2459892.082629989833,
          ],
        ),
        (
          2460069.2,
          LunarEclipseKind.penumbral,
          <double?>[
            2460070.134255845565,
            null,
            null,
            2460070.225115498528,
            null,
            null,
            2460070.315906347707,
          ],
        ),
        (
          2460246.35,
          LunarEclipseKind.partial,
          <double?>[
            2460246.250783144031,
            2460246.316413739230,
            null,
            2460246.343899822328,
            null,
            2460246.371357201133,
            2460246.437076820061,
          ],
        ),
        (
          2460926.26,
          LunarEclipseKind.total,
          <double?>[
            2460926.144516090397,
            2460926.186068659183,
            2460926.230220015161,
            2460926.259009696078,
            2460926.287811320275,
            2460926.331971978303,
            2460926.373442249373,
          ],
        ),
      ];
      const names = [
        LunarEclipseContact.penumbralBegin,
        LunarEclipseContact.partialBegin,
        LunarEclipseContact.totalBegin,
        LunarEclipseContact.maximum,
        LunarEclipseContact.totalEnd,
        LunarEclipseContact.partialEnd,
        LunarEclipseContact.penumbralEnd,
      ];
      for (final (jd, kind, contacts) in cases) {
        final e = getLunarEclipseDetails(JulianTime.fromTT(jd))!;
        expect(e.kind, kind);
        for (var i = 0; i < names.length; i++) {
          final expected = contacts[i], actual = e.contacts[names[i]];
          if (expected == null) {
            expect(actual, isNull);
          } else {
            expect((actual!.jdTT - expected) * 86400, closeTo(0, .05));
          }
        }
      }
    },
  );
  test('old Dart independent 2026 PMO global solar summary', () {
    final e = getSolarEclipseDetails(tt(9719.5))!;
    final pmo = [
      2461265.148773148,
      2461265.208402778,
      2461265.240231481,
      2461265.272361111,
      2461265.331932870,
    ];
    final c = e.contacts;
    final actual = [
      c.partialBegin!.time,
      c.centralBegin!.time,
      e.maximum,
      c.centralEnd!.time,
      c.partialEnd!.time,
    ];
    // Taiyin 1.4.0, semi-analytic route, IAU mean lunar radius, JD(TT).
    const native = [
      2461265.149599595461,
      2461265.209216894582,
      2461265.241038399749,
      2461265.273168432992,
      2461265.332725420594,
    ];
    for (var i = 0; i < actual.length; i++) {
      expect((actual[i].jdTT - native[i]) * 86400, closeTo(0, .05));
      // The independent PMO first contact differs by 2.30 s from Taiyin
      // when using the new 1737.4 km radius. Keep its original 2 s bound
      // on all other contacts and document this model-dependent exception.
      expect((actual[i].jdUT1 - pmo[i]) * 86400, closeTo(0, i == 0 ? 3 : 2));
    }
    expect(e.maximumLocation.latitudeDeg, closeTo(65 + 13.3 / 60, .02));
    expect(e.maximumLocation.longitudeDeg, closeTo(-(25 + 15.2 / 60), .02));
    expect(e.magnitude, closeTo(1.040, .002));
    expect(e.centralDurationSeconds, closeTo(141.2, 5));
  });
  test('grazing eclipses survive classification', () {
    for (final near in [
      -343287.6017978299,
      385970.0547769653,
      -23737.277315980806,
    ]) {
      final e = getSolarEclipseDetails(tt(near))!;
      expect(e.kind, SolarEclipseKind.partial);
      expect(e.magnitude, inExclusiveRange(0, .01));
      expect(
        e.contacts.partialBegin!.time.jdTT,
        lessThan(e.contacts.partialEnd!.time.jdTT),
      );
    }
    expect(getSolarEclipseDetails(tt(-178123.22420314816)), isNull);
    expect(getSolarEclipseDetails(tt(5054.03))!.kind, SolarEclipseKind.hybrid);
  });
  test('total annular hybrid physical circumstances and local consistency', () {
    for (final r in [
      (8509, SolarEclipseKind.hybrid, 125.77, -9.60, 54, 83),
      (8687, SolarEclipseKind.annular, -83.11, 11.37, 182, 309),
      (8864, SolarEclipseKind.total, -104.15, 25.29, 202, 274),
    ]) {
      final e = getSolarEclipseDetails(tt(r.$1))!;
      expect(e.kind, r.$2);
      expect(e.maximumLocation.longitudeDeg, closeTo(r.$3, .05));
      expect(e.maximumLocation.latitudeDeg, closeTo(r.$4, .05));
      expect(e.pathWidthKm, closeTo(r.$5, 5));
      expect(e.centralDurationSeconds, closeTo(r.$6, 3));
      final local = getLocalSolarEclipse(
        tt(r.$1),
        Observer(
          longitudeDeg: e.maximumLocation.longitudeDeg,
          latitudeDeg: e.maximumLocation.latitudeDeg,
        ),
      )!;
      expect(local.visible, isTrue);
      expect(
        local.kind.name,
        r.$2 == SolarEclipseKind.hybrid ? 'total' : r.$2.name,
      );
      final c = local.contacts;
      final ordered = [
        SolarEclipseContact.partialBegin,
        SolarEclipseContact.centralBegin,
        SolarEclipseContact.maximum,
        SolarEclipseContact.centralEnd,
        SolarEclipseContact.partialEnd,
      ];
      for (var i = 1; i < ordered.length; i++) {
        expect(c[ordered[i]]!.jdTT, greaterThan(c[ordered[i - 1]]!.jdTT));
      }
      expect(
        (c[SolarEclipseContact.centralEnd]!.jdTT -
                c[SolarEclipseContact.centralBegin]!.jdTT) *
            86400,
        closeTo(e.centralDurationSeconds, .01),
      );
    }
  });
  test('noncentral eclipses do not manufacture central intervals', () {
    for (final near in [5231.76, -11748.26]) {
      final e = getSolarEclipseDetails(tt(near))!;
      expect([
        SolarEclipseKind.annular,
        SolarEclipseKind.total,
      ], contains(e.kind));
      expect(e.contacts.centralBegin, isNull);
      expect(e.contacts.centralEnd, isNull);
      expect(e.centralDurationSeconds, 0);
      expect(e.pathWidthKm, 0);
    }
  });
  test('sunset clipping and completely hidden local eclipse', () {
    final e = getLocalSolarEclipse(
      tt(8509),
      Observer(longitudeDeg: -175, latitudeDeg: -35),
    )!;
    expect(e.visible, isTrue);
    expect(e.horizonClipped, SolarHorizonClipped.sunset);
    expect(e.contacts[SolarEclipseContact.partialBegin], isNotNull);
    expect(e.contacts[SolarEclipseContact.partialEnd], isNull);
    final hidden = getLocalSolarEclipse(
      tt(8864),
      Observer(longitudeDeg: 116.4, latitudeDeg: 39.9),
    )!;
    expect(hidden.visible, isFalse);
    expect(hidden.kind, LocalSolarEclipseKind.none);
    expect(hidden.contacts.values, everyElement(isNull));
  });
  test('interpolated contacts agree with frozen direct 3-D roots', () {
    final fixture =
        jsonDecode(
              File(
                'test/fixtures/upstream/direct-eclipses.json',
              ).readAsStringSync(),
            )
            as Map;
    expect(fixture['solar'], isNotEmpty);
    expect((fixture['lunar'] as List).length, greaterThanOrEqualTo(4));
    for (final row in fixture['solar']) {
      final e = getSolarEclipseDetails(tt(row['maximum']))!;
      expect(e.kind.name, row['kind']);
      expect(
        (e.maximum.jdTT - 2451545 - row['maximum']) * 86400,
        closeTo(0, .1),
      );
      final contacts = {
        'partialBegin': e.contacts.partialBegin?.time,
        'partialEnd': e.contacts.partialEnd?.time,
        'centralBegin': e.contacts.centralBegin?.time,
        'centralEnd': e.contacts.centralEnd?.time,
      };
      for (final key in contacts.keys) {
        final expected = row['contacts'][key];
        if (expected == null) {
          expect(contacts[key], isNull);
        } else {
          expect(
            (contacts[key]!.jdTT - 2451545 - expected) * 86400,
            closeTo(0, .1),
            reason: 'solar ${row['k']} $key',
          );
        }
      }
    }
    for (final row in fixture['lunar']) {
      final e = getLunarEclipseDetails(tt(row['maximum']))!;
      expect(e.kind.name, row['kind']);
      for (final contact in e.contacts.entries) {
        final expected = contact.key == LunarEclipseContact.maximum
            ? row['maximum']
            : row['contacts'][contact.key.name];
        if (expected == null) {
          expect(contact.value, isNull);
        } else {
          expect(
            (contact.value!.jdTT - 2451545 - expected) * 86400,
            closeTo(0, .03),
            reason: 'lunar ${row['k']} ${contact.key.name}',
          );
        }
      }
    }
  });
}
