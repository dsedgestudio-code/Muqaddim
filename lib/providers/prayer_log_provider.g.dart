// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'prayer_log_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$todaysPrayersHash() => r'4d3060ed36322aefe67e1a37c217851d43c9d36d';

/// Which of today's prayers this person has logged.
///
/// ⚠️ THEIR OWN, ALWAYS. `prayer_select_own` is the only SELECT policy on
/// `prayer_log` — no In-Charge policy, no Nazim policy — so this cannot return
/// anybody else's rows however it is called. The In-Charge's pastoral view is a
/// separate aggregate function that never exposes individual prayers.
///
/// Copied from [todaysPrayers].
@ProviderFor(todaysPrayers)
final todaysPrayersProvider = AutoDisposeFutureProvider<Set<String>>.internal(
  todaysPrayers,
  name: r'todaysPrayersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$todaysPrayersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef TodaysPrayersRef = AutoDisposeFutureProviderRef<Set<String>>;
String _$prayerStreakHash() => r'd726514f915e62afb6d7f5602362825c697852d8';

/// Consecutive days with all five logged.
///
/// Computed in Postgres by `my_prayer_streak()` rather than here, because the
/// "today does not break it" rule is fiddly enough that two implementations
/// would eventually disagree — and the one that matters is the one the badge
/// award reads.
///
/// Copied from [prayerStreak].
@ProviderFor(prayerStreak)
final prayerStreakProvider = AutoDisposeFutureProvider<int>.internal(
  prayerStreak,
  name: r'prayerStreakProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$prayerStreakHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PrayerStreakRef = AutoDisposeFutureProviderRef<int>;
String _$circlePrayerSupportHash() =>
    r'4d657a093d760e27d3b7e03e22959e135bffeb55';

/// Members whose prayer logging has gone quiet — the In-Charge's follow-up list.
///
/// ⚠️ AGGREGATE ONLY, BY DESIGN. `circle_prayer_support()` returns a count of
/// days and a last date; it cannot return which prayer or which day, and its
/// verification block in 99z §6 fails if anyone widens it.
///
/// "Has not logged for eleven days" invites a phone call. "Missed Fajr on
/// Tuesday" invites something else, and a member who believes the second is
/// possible will log what looks good rather than what happened.
///
/// Copied from [circlePrayerSupport].
@ProviderFor(circlePrayerSupport)
final circlePrayerSupportProvider =
    AutoDisposeFutureProvider<List<PrayerSupportRow>>.internal(
  circlePrayerSupport,
  name: r'circlePrayerSupportProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circlePrayerSupportHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CirclePrayerSupportRef
    = AutoDisposeFutureProviderRef<List<PrayerSupportRow>>;
String _$prayerActionsHash() => r'77eaeb14d8c34cfd17c724b937ab78925faabeb8';

/// See also [PrayerActions].
@ProviderFor(PrayerActions)
final prayerActionsProvider =
    AutoDisposeNotifierProvider<PrayerActions, void>.internal(
  PrayerActions.new,
  name: r'prayerActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$prayerActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PrayerActions = AutoDisposeNotifier<void>;
String _$honoursActionsHash() => r'5908b8bf9be57ee936d3efd1301df3c1a00f8b72';

/// Re-check the tracks the database does not watch continuously.
///
/// Attendance badges are granted by `recalculate_engagement()` on every
/// attendance insert, so they are always current. Books and prayers are not
/// watched by a trigger, so somebody who just returned a book would otherwise
/// wait until their next prayer tick to see the badge.
///
/// One RPC rather than one per track: `refresh_my_achievements` (101 §3a) knows
/// which routines exist, so adding a track later is a SQL change and not a Dart
/// one.
///
/// Copied from [HonoursActions].
@ProviderFor(HonoursActions)
final honoursActionsProvider =
    AutoDisposeNotifierProvider<HonoursActions, void>.internal(
  HonoursActions.new,
  name: r'honoursActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$honoursActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$HonoursActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
