import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/core/adhan_alarm.dart';

/// The adhan is Android-only for now, and this pins WHY.
///
/// ⚠️ IT IS NOT OFF ON iOS BECAUSE SCHEDULING FAILS THERE. Every part of the
/// iOS path works — the entitlement, the bundled mp3, the Copy Bundle Resources
/// phase, `zonedSchedule`. What fails is the sound: iOS caps a custom
/// notification sound at 30 seconds and silently substitutes the DEFAULT system
/// chime above that, and `adhan_full.mp3` is 180 seconds. A switch labelled
/// "Call the adhan" that plays a system *ding* is a switch that lies.
///
/// So the guard is a product decision, and a future reader who deletes the
/// platform test to "fix iOS" would ship exactly the lie it was added to
/// prevent. These tests fail if that happens without a shorter sound.
void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('the adhan is available on Android', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AdhanAlarm.isSupported, isTrue);
    expect(AdhanAlarm.unavailableBecause, isNull);
  });

  test('the adhan is NOT available on iOS, and says why', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AdhanAlarm.isSupported, isFalse);

    final reason = AdhanAlarm.unavailableBecause;
    expect(reason, isNotNull);
    // The sentence has to name the platform and the cause. "Not supported"
    // tells somebody holding a working iPhone nothing they can act on.
    expect(reason, contains('iPhone'));
    expect(reason, contains('30 seconds'));
  });

  test('an iPhone is never told it is using a browser', () {
    // The regression this guards: the prayer screen hard-coded "a browser
    // cannot ring an alarm" for every unsupported case, which was true while
    // web was the only one. It is now nonsense on an iPhone.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AdhanAlarm.unavailableBecause, isNot(contains('browser')));
    expect(AdhanAlarm.unavailableBecause, isNot(contains('tab')));
  });

  test('every entry point no-ops rather than throwing when unsupported',
      () async {
    // The guard is only worth anything if the methods behind it are safe to
    // call anyway — the prayer screen still builds on iOS and still holds
    // these callbacks.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await expectLater(AdhanAlarm.init(), completes);
    await expectLater(AdhanAlarm.cancelAll(), completes);
    await expectLater(
      AdhanAlarm.reschedule(enabled: const {'Fajr': true}, sound: AdhanSound.full),
      completes,
    );
    expect(await AdhanAlarm.requestPermission(), isFalse);
  });
}
