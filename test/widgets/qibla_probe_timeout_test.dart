import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:muqaddim/features/utilities/qibla_screen.dart';

/// The Qibla screen never waits on a location probe for ever.
///
/// ── ⚠️ THE FAILURE THIS EXISTS FOR, AND IT WAS FOUND ON A REAL PHONE ──────
///
/// Device finding #44 said "Qibla, prayer times and the alarm do not work at
/// all". The alarm and prayer times were rebuilt and verified against the
/// system alarm table. Qibla was rebuilt — and then sat there.
///
/// On a DS CL3 Lite running Android 14, on 2026-09-14, with location
/// permission granted and location services switched on seconds earlier, the
/// screen showed a bare spinner indefinitely. `FlutterCompass` was streaming
/// the whole time — logcat carried an event every twenty milliseconds — so the
/// sensor was never the problem. `FlutterQiblah.checkLocationStatus()` simply
/// never returned: radios freshly enabled, no satellite fix indoors, nothing
/// to answer with.
///
/// ⚠️ THE CODE ALREADY LOOKED DEFENSIVE, WHICH IS WHY THIS SURVIVED A REBUILD.
/// The probe sat inside a `try`/`catch` that fell through to `ready`. A hang
/// is not an exception, so the catch never ran and the screen never moved.
/// That is the shape of bug a golden cannot see and a person reports as "it
/// doesn't work".
///
/// ── ⚠️ AND WHY THIS IS NOT A WIDGET TEST ──────────────────────────────────
///
/// The first draft pumped the screen and asserted no `CircularProgressIndicator`
/// was left. It failed against the FIXED code, which is the useful kind of
/// wrong: `_Compass` has a spinner of its own while its stream is connecting,
/// and in a test that stream never emits either. So a spinner is on screen
/// whatever the probe does, and the widget tree cannot tell "still blocked" от
/// "past the gate". The question worth asking is what the check RESOLVES to,
/// and how fast — which is exactly what this asserts.
void main() {
  tearDown(() => QiblaScreenState.debugProbe = null);

  test('a probe that never answers still resolves, and within the timeout',
      () async {
    // The device's behaviour, reproduced exactly: a call that neither returns
    // nor throws.
    QiblaScreenState.debugProbe = () => Completer<QiblaReadiness>().future;

    final watch = Stopwatch()..start();
    final result = await QiblaScreenState.resolveReadiness();
    watch.stop();

    // ⚠️ REMOVE THE `.timeout(probeTimeout)` AND THIS TEST NEVER FINISHES —
    // seen on 2026-09-14, where it hung exactly as the phone did. A test that
    // hangs rather than fails is still the guard doing its job: the suite
    // stops, which is more than the screen did.
    expect(result, QiblaReadiness.ready,
        reason: 'a probe that cannot answer must not block the compass, which '
            'seeds its bearing without needing a fix at all');
    expect(watch.elapsed, lessThan(QiblaScreenState.probeTimeout * 2),
        reason: 'it must give up on roughly the budget, not eventually');
  });

  test('a probe that throws is treated the same as one that hangs', () async {
    // Neither is the device saying no, so both show the screen rather than an
    // apology.
    QiblaScreenState.debugProbe = () async => throw StateError('no fix');

    expect(await QiblaScreenState.resolveReadiness(), QiblaReadiness.ready);
  });

  test('a probe that answers is still obeyed', () async {
    // ⚠️ THE TIMEOUT MUST NOT HAVE TURNED EVERY BLOCKED STATE INTO "ready".
    // Somebody with location switched off still has to be told so — that
    // screen is the one that tells them what to do about it.
    for (final answer in QiblaReadiness.values) {
      QiblaScreenState.debugProbe = () async => answer;
      expect(await QiblaScreenState.resolveReadiness(), answer,
          reason: '$answer is a real answer and must survive the timeout path');
    }
  });
}
