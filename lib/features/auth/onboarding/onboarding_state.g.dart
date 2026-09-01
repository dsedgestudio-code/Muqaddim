// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'onboarding_state.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$onboardingNotifierHash() =>
    r'7c9b0050b5d1af801418e988e1522ad7825af9fb';

/// ⚠️ `keepAlive: true`, AND IT IS THE WHOLE POINT OF THIS CLASS.
///
/// `@riverpod` alone is AUTO-DISPOSE in riverpod_generator, and every use of
/// this draft is a `ref.read` — no widget ever watches it. An auto-dispose
/// provider with no listeners is created for the read and thrown away
/// immediately afterwards, so `setName` wrote into an object that ceased to
/// exist before the next screen asked for it.
///
/// The name was therefore ALWAYS empty by the time `register_account_screen`
/// sent it as signup metadata. `handle_new_user()` does
/// `NULLIF(TRIM(...), '')`, which turns '' into NULL, hits the NOT NULL
/// constraint, and lands in the exception handler that inserts **'New User'**.
///
/// That is why three profiles in the live project are called "New User": every
/// person who typed their name during registration lost it between the screen
/// that asked and the screen that used it.
///
/// The class comment above says the draft is held here so "a back-navigation
/// or a rebuild does not lose it" — the intent was right, the default worked
/// against it. `reset()` on the announcement screen still clears it at the end
/// of the flow, so keeping it alive does not leak one person's name into the
/// next registration.
///
/// Copied from [OnboardingNotifier].
@ProviderFor(OnboardingNotifier)
final onboardingNotifierProvider =
    NotifierProvider<OnboardingNotifier, OnboardingDraft>.internal(
  OnboardingNotifier.new,
  name: r'onboardingNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$onboardingNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$OnboardingNotifier = Notifier<OnboardingDraft>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
