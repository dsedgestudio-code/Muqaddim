import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/core/adhan_alarm.dart';

/// The adhan rings on both phones, and this pins the fact that makes it legal.
///
/// ── ⚠️ THE FILE IS THE CONTRACT, NOT THE FLAG ─────────────────────────────
///
/// iOS caps a custom `UNNotificationSound` at 30 seconds and SILENTLY
/// substitutes the default system chime above that. `ios/Runner/adhan_full.mp3`
/// was the full 180-second recording, so the adhan was switched off on iPhone
/// entirely — a switch labelled "Call the adhan" that plays a *ding* is a
/// switch that lies.
///
/// It is on now because the file was replaced with the same 10-second cut
/// Android uses. That means the guard is no longer a line of Dart anybody can
/// read — it is a property of a binary in the repository, and the only way to
/// keep the code and the file in step is to MEASURE the file.
///
/// So these tests decode the mp3's frame headers. Drop the 180-second
/// recording back into `ios/Runner/` and this goes red, naming the duration.
/// Without that, the regression is a silent chime on every iPhone at every
/// prayer time, and nothing in the codebase would look wrong.
void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  const iosLimitSeconds = 30;

  test('the iOS sound is inside the 30-second cap iOS enforces', () {
    final seconds = _mp3Seconds(File('ios/Runner/adhan_full.mp3'));
    expect(seconds, greaterThan(0),
        reason: 'ios/Runner/adhan_full.mp3 has no decodable MPEG frames. If it '
            'was replaced with a different container — .caf, .aiff, .wav — '
            'this measurement is inert and needs teaching about that format.');
    expect(seconds, lessThan(iosLimitSeconds),
        reason: 'The bundled iOS adhan is ${seconds.toStringAsFixed(1)}s. iOS '
            'plays the DEFAULT system sound instead of anything over '
            '${iosLimitSeconds}s, and says nothing — so every prayer '
            'notification on every iPhone would be a chime. Either shorten the '
            'cut or take iOS back out of AdhanAlarm.isSupported.');
  });

  test('both platforms ship the same call', () {
    final ios = _mp3Seconds(File('ios/Runner/adhan_full.mp3'));
    final android =
        _mp3Seconds(File('android/app/src/main/res/raw/adhan_full.mp3'));
    expect(ios, closeTo(android, 0.5),
        reason: 'The two bundles carry different recordings — iOS '
            '${ios.toStringAsFixed(1)}s, Android ${android.toStringAsFixed(1)}s. '
            'They are the same feature and should be the same audio; a drift '
            'here is how one platform quietly gets a different adhan.');
  });

  test('the adhan is available on Android and on iOS', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(AdhanAlarm.isSupported, isTrue, reason: '$platform');
      expect(AdhanAlarm.unavailableBecause, isNull, reason: '$platform');
    }
  });

  test('an unsupported platform is told why', () {
    // The regression this still guards: the prayer screen once hard-coded "a
    // browser cannot ring an alarm" for every unsupported case, which became
    // nonsense the moment a second unsupported platform existed.
    //
    // ⚠️ DESKTOP, NOT iOS. This test used to make itself unsupported by
    // overriding to iOS, which quietly stopped testing anything the moment
    // iOS became supported — it would have passed while asserting the
    // opposite of the truth.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(AdhanAlarm.isSupported, isFalse);
    expect(AdhanAlarm.unavailableBecause, isNotNull);
  });

  test('every entry point no-ops rather than throwing when unsupported',
      () async {
    // The guard is only worth anything if the methods behind it are safe to
    // call anyway — the prayer screen still builds everywhere and still holds
    // these callbacks.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await expectLater(AdhanAlarm.init(), completes);
    await expectLater(AdhanAlarm.cancelAll(), completes);
    await expectLater(
      AdhanAlarm.reschedule(enabled: const {'Fajr': true}, sound: AdhanSound.full),
      completes,
    );
    expect(await AdhanAlarm.requestPermission(), isFalse);
  });
}

/// An mp3's duration, by walking its MPEG frame headers.
///
/// No decoder and no dependency: each frame header states its bitrate and
/// sample rate, and a Layer III frame is a fixed number of samples, so the
/// duration is the frame count times samples-per-frame over the rate. Variable
/// bitrate is handled for free because every frame is measured on its own.
double _mp3Seconds(File file) {
  if (!file.existsSync()) return 0;
  final b = file.readAsBytesSync();

  const v1l3 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0];
  const v2l3 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0];
  const rates = {
    3: [44100, 48000, 32000], // MPEG 1
    2: [22050, 24000, 16000], // MPEG 2
    0: [11025, 12000, 8000], // MPEG 2.5
  };

  var i = 0;
  // Skip an ID3v2 tag: its length is four 7-bit bytes.
  if (b.length > 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) {
    i = 10 +
        ((b[6] & 0x7f) << 21 |
            (b[7] & 0x7f) << 14 |
            (b[8] & 0x7f) << 7 |
            (b[9] & 0x7f));
  }

  var seconds = 0.0;
  while (i < b.length - 4) {
    if (b[i] != 0xff || (b[i + 1] & 0xe0) != 0xe0) {
      i++;
      continue;
    }
    final version = (b[i + 1] >> 3) & 0x03;
    final layer = (b[i + 1] >> 1) & 0x03; // 1 == Layer III
    final bitrateIdx = (b[i + 2] >> 4) & 0x0f;
    final rateIdx = (b[i + 2] >> 2) & 0x03;
    if (layer != 1 ||
        rateIdx == 3 ||
        bitrateIdx == 0 ||
        bitrateIdx == 15 ||
        !rates.containsKey(version)) {
      i++;
      continue;
    }
    final bitrate = (version == 3 ? v1l3 : v2l3)[bitrateIdx] * 1000;
    final rate = rates[version]![rateIdx];
    final samples = version == 3 ? 1152 : 576;
    final padding = (b[i + 2] >> 1) & 1;
    final length = (samples ~/ 8) * bitrate ~/ rate + padding;
    if (length < 4) {
      i++;
      continue;
    }
    seconds += samples / rate;
    i += length;
  }
  return seconds;
}
