import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/core/prayer_location.dart';

/// `OrgLocation` is typed into three text fields by one person and read by the
/// prayer screen, the qibla compass and the adhan scheduler. A value that
/// parses but is nonsense does not throw anywhere — it just produces prayer
/// times for nowhere, on every screen, with no error to connect it to.
void main() {
  setUp(() {
    // The holder is a static, so each case starts from the shipped defaults
    // rather than from whatever the previous case left behind.
    OrgLocation.applyFrom({
      'latitude': '$fallbackLatitude',
      'longitude': '$fallbackLongitude',
      'timezone': fallbackTimeZone,
    });
  });

  test('the shipped defaults are the coordinates patch 141 seeded', () {
    // ⚠️ IF THESE DRIFT APART the app computes different prayer times
    // depending on whether the settings fetch succeeded.
    expect(fallbackLatitude, 24.8607);
    expect(fallbackLongitude, 67.0011);
    expect(fallbackTimeZone, 'Asia/Karachi');
  });

  test('a real location is taken', () {
    OrgLocation.applyFrom({
      'latitude': '31.5204',
      'longitude': '74.3587',
      'timezone': 'Asia/Karachi',
    });
    expect(OrgLocation.latitude, 31.5204);
    expect(OrgLocation.longitude, 74.3587);
  });

  test('an out-of-range coordinate is refused, not stored', () {
    // `double.tryParse('900')` succeeds. Nothing downstream complains either —
    // `adhan` returns times, they are simply for no place on earth.
    OrgLocation.applyFrom({'latitude': '900', 'longitude': '-400'});
    expect(OrgLocation.latitude, fallbackLatitude);
    expect(OrgLocation.longitude, fallbackLongitude);
  });

  test('unparseable text keeps the last good value', () {
    OrgLocation.applyFrom({'latitude': 'north a bit', 'longitude': ''});
    expect(OrgLocation.latitude, fallbackLatitude);
    expect(OrgLocation.longitude, fallbackLongitude);
  });

  test('one bad field does not discard the good ones beside it', () {
    // The failure that would be hardest to notice: a typo in latitude
    // silently reverting longitude and the time zone too.
    OrgLocation.applyFrom({
      'latitude': 'oops',
      'longitude': '74.3587',
      'timezone': 'Europe/London',
    });
    expect(OrgLocation.latitude, fallbackLatitude);
    expect(OrgLocation.longitude, 74.3587);
    expect(OrgLocation.timeZone, 'Europe/London');
  });

  test('a blank or missing time zone keeps the last good one', () {
    OrgLocation.applyFrom({'timezone': '   '});
    expect(OrgLocation.timeZone, fallbackTimeZone);
    OrgLocation.applyFrom(const {});
    expect(OrgLocation.timeZone, fallbackTimeZone);
  });

  test('an empty settings map is survivable, not a crash', () {
    // What a fresh or unreachable `org_settings` looks like.
    expect(() => OrgLocation.applyFrom(const {}), returnsNormally);
    expect(OrgLocation.latitude, fallbackLatitude);
  });
}
