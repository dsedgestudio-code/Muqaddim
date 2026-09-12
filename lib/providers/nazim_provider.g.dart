// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nazim_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$roofkaListHash() => r'7e3acf85431370749cc0670b5dffe6ea3da4b652';

/// The Nazim's Rufqa list — PROMOTED people only.
///
/// Deliberately excludes `role = 'member'`. An unpromoted member belongs to
/// their circle and is managed from the circle drill-down; they appear here
/// only once the Nazim promotes them. That is the whole point of the three
/// ranks — see [Profile.role].
///
/// Each entry carries its circle (and pocket where relevant) so the list reads
/// "who, where, doing what" without a second lookup.
///
/// Copied from [roofkaList].
@ProviderFor(roofkaList)
final roofkaListProvider =
    AutoDisposeFutureProvider<List<RoofkaEntry>>.internal(
  roofkaList,
  name: r'roofkaListProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$roofkaListHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef RoofkaListRef = AutoDisposeFutureProviderRef<List<RoofkaEntry>>;
String _$pocketInchargeHash() => r'b43d121591caf6560bd73e2f77a6959c418f67d5';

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

/// Who runs one pocket.
///
/// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
/// organisation — and then scan the list in Dart for the one person whose
/// `pocket_id` matched. That is a whole-directory download to answer a question
/// with a single row in it, and it grows with the organisation while the answer
/// stays one row.
///
/// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
/// possible, so `maybeSingle` is exact rather than optimistic.
///
/// Copied from [pocketIncharge].
@ProviderFor(pocketIncharge)
const pocketInchargeProvider = PocketInchargeFamily();

/// Who runs one pocket.
///
/// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
/// organisation — and then scan the list in Dart for the one person whose
/// `pocket_id` matched. That is a whole-directory download to answer a question
/// with a single row in it, and it grows with the organisation while the answer
/// stays one row.
///
/// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
/// possible, so `maybeSingle` is exact rather than optimistic.
///
/// Copied from [pocketIncharge].
class PocketInchargeFamily extends Family<AsyncValue<Profile?>> {
  /// Who runs one pocket.
  ///
  /// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
  /// organisation — and then scan the list in Dart for the one person whose
  /// `pocket_id` matched. That is a whole-directory download to answer a question
  /// with a single row in it, and it grows with the organisation while the answer
  /// stays one row.
  ///
  /// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
  /// possible, so `maybeSingle` is exact rather than optimistic.
  ///
  /// Copied from [pocketIncharge].
  const PocketInchargeFamily();

  /// Who runs one pocket.
  ///
  /// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
  /// organisation — and then scan the list in Dart for the one person whose
  /// `pocket_id` matched. That is a whole-directory download to answer a question
  /// with a single row in it, and it grows with the organisation while the answer
  /// stays one row.
  ///
  /// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
  /// possible, so `maybeSingle` is exact rather than optimistic.
  ///
  /// Copied from [pocketIncharge].
  PocketInchargeProvider call(
    String pocketId,
  ) {
    return PocketInchargeProvider(
      pocketId,
    );
  }

  @override
  PocketInchargeProvider getProviderOverride(
    covariant PocketInchargeProvider provider,
  ) {
    return call(
      provider.pocketId,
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
  String? get name => r'pocketInchargeProvider';
}

/// Who runs one pocket.
///
/// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
/// organisation — and then scan the list in Dart for the one person whose
/// `pocket_id` matched. That is a whole-directory download to answer a question
/// with a single row in it, and it grows with the organisation while the answer
/// stays one row.
///
/// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
/// possible, so `maybeSingle` is exact rather than optimistic.
///
/// Copied from [pocketIncharge].
class PocketInchargeProvider extends AutoDisposeFutureProvider<Profile?> {
  /// Who runs one pocket.
  ///
  /// The Nazim's pocket screen used to read `allProfiles` — EVERY profile in the
  /// organisation — and then scan the list in Dart for the one person whose
  /// `pocket_id` matched. That is a whole-directory download to answer a question
  /// with a single row in it, and it grows with the organisation while the answer
  /// stays one row.
  ///
  /// `uniq_one_pocket_incharge_per_pocket` (99 §5) makes at most one row
  /// possible, so `maybeSingle` is exact rather than optimistic.
  ///
  /// Copied from [pocketIncharge].
  PocketInchargeProvider(
    String pocketId,
  ) : this._internal(
          (ref) => pocketIncharge(
            ref as PocketInchargeRef,
            pocketId,
          ),
          from: pocketInchargeProvider,
          name: r'pocketInchargeProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pocketInchargeHash,
          dependencies: PocketInchargeFamily._dependencies,
          allTransitiveDependencies:
              PocketInchargeFamily._allTransitiveDependencies,
          pocketId: pocketId,
        );

  PocketInchargeProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.pocketId,
  }) : super.internal();

  final String pocketId;

  @override
  Override overrideWith(
    FutureOr<Profile?> Function(PocketInchargeRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PocketInchargeProvider._internal(
        (ref) => create(ref as PocketInchargeRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        pocketId: pocketId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Profile?> createElement() {
    return _PocketInchargeProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PocketInchargeProvider && other.pocketId == pocketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, pocketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PocketInchargeRef on AutoDisposeFutureProviderRef<Profile?> {
  /// The parameter `pocketId` of this provider.
  String get pocketId;
}

class _PocketInchargeProviderElement
    extends AutoDisposeFutureProviderElement<Profile?> with PocketInchargeRef {
  _PocketInchargeProviderElement(super.provider);

  @override
  String get pocketId => (origin as PocketInchargeProvider).pocketId;
}

String _$allProfilesHash() => r'7a7db86b647de72602d0b1e95a95227cb2c5258f';

/// Every profile the Nazim can see, unfiltered — for the role-assignment
/// picker, which must be able to reach someone who holds nothing yet.
///
/// Copied from [allProfiles].
@ProviderFor(allProfiles)
final allProfilesProvider = AutoDisposeFutureProvider<List<Profile>>.internal(
  allProfiles,
  name: r'allProfilesProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$allProfilesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AllProfilesRef = AutoDisposeFutureProviderRef<List<Profile>>;
String _$circleProfilesHash() => r'c77ec83b268679d9d471e98734b2eda5634791e9';

/// Everyone assigned to one circle, both ranks.
///
/// The circle drill-down splits these into Rufqa (promoted) and members (the
/// promotion pool). Unpromoted members exist ONLY here — they never reach the
/// Nazim's Rufqa list until promoted.
///
/// Copied from [circleProfiles].
@ProviderFor(circleProfiles)
const circleProfilesProvider = CircleProfilesFamily();

/// Everyone assigned to one circle, both ranks.
///
/// The circle drill-down splits these into Rufqa (promoted) and members (the
/// promotion pool). Unpromoted members exist ONLY here — they never reach the
/// Nazim's Rufqa list until promoted.
///
/// Copied from [circleProfiles].
class CircleProfilesFamily extends Family<AsyncValue<List<Profile>>> {
  /// Everyone assigned to one circle, both ranks.
  ///
  /// The circle drill-down splits these into Rufqa (promoted) and members (the
  /// promotion pool). Unpromoted members exist ONLY here — they never reach the
  /// Nazim's Rufqa list until promoted.
  ///
  /// Copied from [circleProfiles].
  const CircleProfilesFamily();

  /// Everyone assigned to one circle, both ranks.
  ///
  /// The circle drill-down splits these into Rufqa (promoted) and members (the
  /// promotion pool). Unpromoted members exist ONLY here — they never reach the
  /// Nazim's Rufqa list until promoted.
  ///
  /// Copied from [circleProfiles].
  CircleProfilesProvider call(
    String circleId,
  ) {
    return CircleProfilesProvider(
      circleId,
    );
  }

  @override
  CircleProfilesProvider getProviderOverride(
    covariant CircleProfilesProvider provider,
  ) {
    return call(
      provider.circleId,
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
  String? get name => r'circleProfilesProvider';
}

/// Everyone assigned to one circle, both ranks.
///
/// The circle drill-down splits these into Rufqa (promoted) and members (the
/// promotion pool). Unpromoted members exist ONLY here — they never reach the
/// Nazim's Rufqa list until promoted.
///
/// Copied from [circleProfiles].
class CircleProfilesProvider extends AutoDisposeFutureProvider<List<Profile>> {
  /// Everyone assigned to one circle, both ranks.
  ///
  /// The circle drill-down splits these into Rufqa (promoted) and members (the
  /// promotion pool). Unpromoted members exist ONLY here — they never reach the
  /// Nazim's Rufqa list until promoted.
  ///
  /// Copied from [circleProfiles].
  CircleProfilesProvider(
    String circleId,
  ) : this._internal(
          (ref) => circleProfiles(
            ref as CircleProfilesRef,
            circleId,
          ),
          from: circleProfilesProvider,
          name: r'circleProfilesProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$circleProfilesHash,
          dependencies: CircleProfilesFamily._dependencies,
          allTransitiveDependencies:
              CircleProfilesFamily._allTransitiveDependencies,
          circleId: circleId,
        );

  CircleProfilesProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.circleId,
  }) : super.internal();

  final String circleId;

  @override
  Override overrideWith(
    FutureOr<List<Profile>> Function(CircleProfilesRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CircleProfilesProvider._internal(
        (ref) => create(ref as CircleProfilesRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        circleId: circleId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Profile>> createElement() {
    return _CircleProfilesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CircleProfilesProvider && other.circleId == circleId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin CircleProfilesRef on AutoDisposeFutureProviderRef<List<Profile>> {
  /// The parameter `circleId` of this provider.
  String get circleId;
}

class _CircleProfilesProviderElement
    extends AutoDisposeFutureProviderElement<List<Profile>>
    with CircleProfilesRef {
  _CircleProfilesProviderElement(super.provider);

  @override
  String get circleId => (origin as CircleProfilesProvider).circleId;
}

String _$currentMonthRudadHash() => r'9a223490db911537c2ead8472837683e40fcf36e';

/// This month's reports, asked for as this month's reports.
///
/// Drives the red "OVERDUE RUDAD" section and the recent-activity list. A
/// report counts as filed once it leaves draft — a draft is not a submission.
///
/// It used to await `rudadNotifierProvider` — EVERY Rudad ever filed, with
/// three embeds — and then keep the dozen rows for the current month. That is
/// an unbounded ledger download to render six activity rows, and it would have
/// crossed PostgREST's silent 1000-row cap in a few years, at which point the
/// oldest reports would start vanishing with no error anywhere.
///
/// Two integers in a WHERE clause instead. `idx_rudad_period` (102 §3b) covers
/// it.
///
/// Copied from [currentMonthRudad].
@ProviderFor(currentMonthRudad)
final currentMonthRudadProvider =
    AutoDisposeFutureProvider<List<RudadReport>>.internal(
  currentMonthRudad,
  name: r'currentMonthRudadProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$currentMonthRudadHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CurrentMonthRudadRef = AutoDisposeFutureProviderRef<List<RudadReport>>;
String _$nazimSummaryHash() => r'8f9377e11fa68097208d7c1c1eb24361c6dcf9d1';

/// ⚠️ ONE ROUND TRIP. THIS WAS THE LAG.
///
/// It awaited SEVEN providers in series, and each one is a whole table: every
/// circle, every pocket, EVERY org_member, twelve months of programmes, every
/// Rufqa, the carry-forward chain, and every Rudad ever filed — then filtered
/// them in Dart to produce seven integers.
///
/// Seven sequential round trips and megabytes of JSON decoded on the main
/// isolate, for numbers Postgres can count against an index without sending a
/// single row anywhere. `nazim_summary()` (102 §1) returns them as one row of
/// about two hundred bytes.
///
/// The RPC is SECURITY INVOKER, so every count still runs under the caller's
/// own RLS and reports exactly what this person may see.
///
/// Copied from [nazimSummary].
@ProviderFor(nazimSummary)
final nazimSummaryProvider = AutoDisposeFutureProvider<NazimSummary>.internal(
  nazimSummary,
  name: r'nazimSummaryProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$nazimSummaryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef NazimSummaryRef = AutoDisposeFutureProviderRef<NazimSummary>;
String _$waitingMembersHash() => r'95a50ae5d993737dfc60f3fed01059a040a5e925';

/// The people standing outside: registered, in this halqa, in nothing yet.
///
/// ── ⚠️ THIS EXISTS TO BREAK A DEADLOCK, NOT TO LIST PEOPLE ────────────────
/// [roofkaList] is `profiles WHERE role = 'roofka'`, and it is the only list of
/// people the Nazim has. Somebody who registered this morning is `member`, so
/// he appears in nothing — and a Circle In-Charge can only be appointed from
/// somebody the Nazim can find. On a brand-new halqa with no In-Charge alive
/// that is a closed loop: nobody can be placed, because placing requires an
/// In-Charge, and appointing one requires somebody placed.
///
/// The database was never the obstacle — `choose_halqa`, `set_member_rank` and
/// `assign_role` all work on an unplaced person, rehearsed end to end in patch
/// 187. The obstacle was that no screen showed them.
///
/// ⚠️ AND IT IS NOT A JOIN-REQUEST QUEUE. `waiting_members()` returns no
/// request id, so there is nothing here to accept anybody with; the Nazim still
/// cannot read `circle_join_requests` at all. Accepting into a circle remains
/// the In-Charge's, which is CLAUDE.md's rule and is enforced by RLS rather
/// than by this provider's good manners.
///
/// Copied from [waitingMembers].
@ProviderFor(waitingMembers)
final waitingMembersProvider =
    AutoDisposeFutureProvider<List<WaitingMember>>.internal(
  waitingMembers,
  name: r'waitingMembersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$waitingMembersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef WaitingMembersRef = AutoDisposeFutureProviderRef<List<WaitingMember>>;
String _$profileAdminHash() => r'584970e53d169a9b34d85f0100810c916d624f8a';

/// Nazim CRUD over Rufqa profiles.
///
/// ⚠️ WHAT THE DATABASE ACTUALLY PERMITS — this is narrower than "CRUD", by
/// design, and the limits are not enforceable from here:
///
///   CREATE — impossible from the client. A profile row is created by the
///     `handle_new_user()` trigger when an account signs up. There is no INSERT
///     policy on `profiles`, so people join by registering, and the Nazim then
///     assigns them a role.
///
///   READ   — [roofkaList].
///
///   UPDATE — full_name and phone only. Every privilege field (role, the
///     In-Charge flags, department, circle_id, pocket_id, handover_until) is
///     unwritable even for the Nazim; those go through `assign_role()`
///     (CLAUDE.md rule 10).
///
///   DELETE — no policy exists, so it is denied. That is deliberate: deleting a
///     profile would leave its `auth.users` row orphaned, which is exactly the
///     state that broke this project once already. Removing someone means
///     deleting the auth account, which needs the admin API and a service_role
///     key — a server-side job, never the client's.
///
/// Copied from [ProfileAdmin].
@ProviderFor(ProfileAdmin)
final profileAdminProvider =
    AutoDisposeNotifierProvider<ProfileAdmin, void>.internal(
  ProfileAdmin.new,
  name: r'profileAdminProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$profileAdminHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ProfileAdmin = AutoDisposeNotifier<void>;
String _$roleAssignmentHash() => r'26b618e04484996a2f35ec0d8ddeb5832224e280';

/// Role changes.
///
/// ⚠️ ALWAYS through the `assign_role()` RPC, never a direct profile update
/// (CLAUDE.md rule 10). The database enforces this independently: UPDATE on
/// `profiles` is granted only on full_name and phone, and a trigger rejects any
/// privilege change that did not come from this function. A direct write here
/// would not merely be wrong style — it would fail.
///
/// Copied from [RoleAssignment].
@ProviderFor(RoleAssignment)
final roleAssignmentProvider =
    AutoDisposeNotifierProvider<RoleAssignment, void>.internal(
  RoleAssignment.new,
  name: r'roleAssignmentProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$roleAssignmentHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$RoleAssignment = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
