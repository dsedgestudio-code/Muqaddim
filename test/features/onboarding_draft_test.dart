import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/auth/onboarding/onboarding_state.dart';

/// The name somebody types during registration has to survive two screens.
///
/// ⚠️ IT DID NOT, AND NOTHING ANYWHERE SAID SO.
///
/// The draft is only ever touched with `ref.read` — no widget watches it. An
/// auto-dispose provider with no listeners is created for the read and
/// disposed straight after, so `setName` wrote into an object that was gone
/// before the signup screen asked for it. The metadata went up empty,
/// `handle_new_user()` fell into its NOT NULL exception handler, and the
/// person was created as **"New User"**.
///
/// Three profiles in the live project are called "New User" because of this.
/// No error, no log, no failed signup — just the wrong name, forever.
void main() {
  /// ⚠️ THE ONLY CHECK HERE THAT ACTUALLY CATCHES THE BUG.
  ///
  /// The behavioural test below passes EITHER WAY: inside a `ProviderContainer`
  /// an auto-dispose provider is not collected synchronously, so reading it
  /// back in the same test still finds the value. I wrote that test first,
  /// watched it pass against the broken code, and had to throw the assertion
  /// away — a test that cannot fail is worse than no test, because it reports
  /// success over a live bug.
  ///
  /// What actually decides the behaviour is the GENERATED provider type, so
  /// that is what this reads. Drop `keepAlive: true` and riverpod_generator
  /// emits `AutoDisposeNotifierProvider`, this fails, and nobody has to
  /// rediscover why three people are called "New User".
  test('the draft provider is NOT auto-dispose', () {
    final generated = File(
      'lib/features/auth/onboarding/onboarding_state.g.dart',
    ).readAsStringSync();

    expect(generated, isNot(contains('AutoDispose')),
        reason: 'the onboarding draft is only ever touched with ref.read, so '
            'nothing ever watches it. Auto-dispose therefore throws the name '
            'away between the screen that asks for it and the screen that '
            'sends it as signup metadata, and the person is created as '
            '"New User".');
  });

  test('the name survives the screens between typing it and using it', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Step 2 — the name screen writes it and is then popped.
    container.read(onboardingNotifierProvider.notifier).setName('Bilal Ahmed');

    // Steps 3 and 4 — nothing watches the draft in between. This read is
    // exactly what `register_account_screen` does when it builds the signup
    // metadata.
    //
    // ⚠️ This assertion does NOT prove the fix — see the test above. It is
    // here to document the flow, not to guard it.
    expect(container.read(onboardingNotifierProvider).fullName, 'Bilal Ahmed');
  });

  test('the name is trimmed, so a stray space is not the name', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(onboardingNotifierProvider.notifier).setName('  Ayesha  ');
    expect(container.read(onboardingNotifierProvider).fullName, 'Ayesha');
  });

  test('reset clears it, so one registration cannot name the next', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(onboardingNotifierProvider.notifier);
    notifier.setName('Bilal Ahmed');
    notifier.reset();

    // Kept alive means it now outlives the flow, so the announcement screen
    // clearing it is what stops the previous person's name being sent as the
    // next person's signup metadata.
    expect(container.read(onboardingNotifierProvider).fullName, '');
  });
}
