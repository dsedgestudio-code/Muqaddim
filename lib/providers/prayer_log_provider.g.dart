// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'prayer_log_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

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
String _$prayerMonthHash() => r'4397013de91ed406822647b08b8466181f31a082';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// One person's month, as `prayer_month()` returns it.
///
/// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
/// only way anybody reads somebody else's, and it decides for itself whether
/// the caller may. A `select()` here would return the caller's own rows no
/// matter whose id was asked for — a confidently wrong answer.
///
/// Copied from [prayerMonth].
@ProviderFor(prayerMonth)
const prayerMonthProvider = PrayerMonthFamily();

/// One person's month, as `prayer_month()` returns it.
///
/// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
/// only way anybody reads somebody else's, and it decides for itself whether
/// the caller may. A `select()` here would return the caller's own rows no
/// matter whose id was asked for — a confidently wrong answer.
///
/// Copied from [prayerMonth].
class PrayerMonthFamily
    extends Family<AsyncValue<Map<DateTime, Map<String, PrayerMode>>>> {
  /// One person's month, as `prayer_month()` returns it.
  ///
  /// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
  /// only way anybody reads somebody else's, and it decides for itself whether
  /// the caller may. A `select()` here would return the caller's own rows no
  /// matter whose id was asked for — a confidently wrong answer.
  ///
  /// Copied from [prayerMonth].
  const PrayerMonthFamily();

  /// One person's month, as `prayer_month()` returns it.
  ///
  /// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
  /// only way anybody reads somebody else's, and it decides for itself whether
  /// the caller may. A `select()` here would return the caller's own rows no
  /// matter whose id was asked for — a confidently wrong answer.
  ///
  /// Copied from [prayerMonth].
  PrayerMonthProvider call({
    required String profileId,
    required int year,
    required int month,
  }) {
    return PrayerMonthProvider(
      profileId: profileId,
      year: year,
      month: month,
    );
  }

  @override
  PrayerMonthProvider getProviderOverride(
    covariant PrayerMonthProvider provider,
  ) {
    return call(
      profileId: provider.profileId,
      year: provider.year,
      month: provider.month,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'prayerMonthProvider';
}

/// One person's month, as `prayer_month()` returns it.
///
/// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
/// only way anybody reads somebody else's, and it decides for itself whether
/// the caller may. A `select()` here would return the caller's own rows no
/// matter whose id was asked for — a confidently wrong answer.
///
/// Copied from [prayerMonth].
class PrayerMonthProvider
    extends AutoDisposeFutureProvider<Map<DateTime, Map<String, PrayerMode>>> {
  /// One person's month, as `prayer_month()` returns it.
  ///
  /// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
  /// only way anybody reads somebody else's, and it decides for itself whether
  /// the caller may. A `select()` here would return the caller's own rows no
  /// matter whose id was asked for — a confidently wrong answer.
  ///
  /// Copied from [prayerMonth].
  PrayerMonthProvider({
    required String profileId,
    required int year,
    required int month,
  }) : this._internal(
          (ref) => prayerMonth(
            ref as PrayerMonthRef,
            profileId: profileId,
            year: year,
            month: month,
          ),
          from: prayerMonthProvider,
          name: r'prayerMonthProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$prayerMonthHash,
          dependencies: PrayerMonthFamily._dependencies,
          allTransitiveDependencies:
              PrayerMonthFamily._allTransitiveDependencies,
          profileId: profileId,
          year: year,
          month: month,
        );

  PrayerMonthProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.profileId,
    required this.year,
    required this.month,
  }) : super.internal();

  final String profileId;
  final int year;
  final int month;

  @override
  Override overrideWith(
    FutureOr<Map<DateTime, Map<String, PrayerMode>>> Function(
            PrayerMonthRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PrayerMonthProvider._internal(
        (ref) => create(ref as PrayerMonthRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        profileId: profileId,
        year: year,
        month: month,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Map<DateTime, Map<String, PrayerMode>>>
      createElement() {
    return _PrayerMonthProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PrayerMonthProvider &&
        other.profileId == profileId &&
        other.year == year &&
        other.month == month;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, profileId.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);
    hash = _SystemHash.combine(hash, month.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PrayerMonthRef
    on AutoDisposeFutureProviderRef<Map<DateTime, Map<String, PrayerMode>>> {
  /// The parameter `profileId` of this provider.
  String get profileId;

  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `month` of this provider.
  int get month;
}

class _PrayerMonthProviderElement extends AutoDisposeFutureProviderElement<
    Map<DateTime, Map<String, PrayerMode>>> with PrayerMonthRef {
  _PrayerMonthProviderElement(super.provider);

  @override
  String get profileId => (origin as PrayerMonthProvider).profileId;
  @override
  int get year => (origin as PrayerMonthProvider).year;
  @override
  int get month => (origin as PrayerMonthProvider).month;
}

String _$todaysPrayersHash() => r'8d2853a9a15f59f930f691731f71b5d3d65c1117';

/// See also [TodaysPrayers].
@ProviderFor(TodaysPrayers)
final todaysPrayersProvider =
    AutoDisposeAsyncNotifierProvider<TodaysPrayers, Set<String>>.internal(
  TodaysPrayers.new,
  name: r'todaysPrayersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$todaysPrayersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$TodaysPrayers = AutoDisposeAsyncNotifier<Set<String>>;
String _$prayerActionsHash() => r'35b5224d02fa03a938dc41f39e1d802af8d53217';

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
String _$todaysFastHash() => r'e94745fa709129714eebd5884fb3040b089d1c82';

/// Whether this person has ticked today's fast.
///
/// ── ⚠️ A SIXTH TICK, AND DELIBERATELY NOT A SIXTH `Prayer` ────────────────
///
/// The owner's decision, asked rather than assumed: a fast is recorded beside
/// the five prayers, with the same privacy, and stays out of every leaderboard
/// exactly as prayer does (CLAUDE.md — prayer is never ranked).
///
/// It is its own table and its own provider for the reason patch 195 records:
/// `member_scores()` counts rows in `prayer_log`, so a sixth kind of row there
/// would have put fasting into the leaderboard silently, through a function
/// nobody would think to re-read.
///
/// Copied from [TodaysFast].
@ProviderFor(TodaysFast)
final todaysFastProvider =
    AutoDisposeAsyncNotifierProvider<TodaysFast, bool>.internal(
  TodaysFast.new,
  name: r'todaysFastProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$todaysFastHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$TodaysFast = AutoDisposeAsyncNotifier<bool>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
