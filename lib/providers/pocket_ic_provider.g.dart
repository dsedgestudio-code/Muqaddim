// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pocket_ic_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myPocketHash() => r'7903d1360a07a95fd7ef65e874a568969a93f1bc';

/// Everything the Pocket In-Charge sees and does.
///
/// The boundary is narrow and worth stating: ONE pocket. Not the circle it sits
/// in, not the other pockets, not Finance. `my_pocket_id()` appears in every
/// relevant policy, so a Pocket In-Charge asking for another pocket's rows gets
/// an empty list rather than an error — which is why nothing here re-filters in
/// Dart. Doing so would put the rule in a second place where it can drift.
///
/// Two things the spec asks for that are NOT here:
///  * Offline queueing. BUILD_09 says attendance and programs save to Hive
///    first (CLAUDE.md rule 13). The queue itself is BUILD_15 — these are the
///    direct writes it will wrap, and the call sites are already the only two
///    places that need wrapping.
///  * Any path to Finance. Pocket expenses insert with
///    `submitted_to_finance = FALSE` and stay there until the Bazm In-Charge
///    forwards them (rule 19).
/// The pocket this person runs, or null if they run none.
///
/// Copied from [myPocket].
@ProviderFor(myPocket)
final myPocketProvider = AutoDisposeFutureProvider<Pocket?>.internal(
  myPocket,
  name: r'myPocketProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myPocketHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyPocketRef = AutoDisposeFutureProviderRef<Pocket?>;
String _$myPocketMemberListHash() =>
    r'47f2cdf2f425b40e695fac3d258f4627680020cf';

/// Members of this person's pocket.
///
/// Copied from [myPocketMemberList].
@ProviderFor(myPocketMemberList)
final myPocketMemberListProvider =
    AutoDisposeFutureProvider<List<OrgMember>>.internal(
  myPocketMemberList,
  name: r'myPocketMemberListProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myPocketMemberListHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyPocketMemberListRef = AutoDisposeFutureProviderRef<List<OrgMember>>;
String _$myPocketProgramsHash() => r'cc77fd0ae00f0f6b073a71128ea27344d832d457';

/// Programs logged for this pocket, newest first.
///
/// Copied from [myPocketPrograms].
@ProviderFor(myPocketPrograms)
final myPocketProgramsProvider =
    AutoDisposeFutureProvider<List<Program>>.internal(
  myPocketPrograms,
  name: r'myPocketProgramsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myPocketProgramsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyPocketProgramsRef = AutoDisposeFutureProviderRef<List<Program>>;
String _$myPocketExpensesHash() => r'da998ecac121cbc08a320877522ccafa4188d40c';

/// Expenses this pocket has logged.
///
/// Shows both states deliberately: still awaiting the Bazm In-Charge's review,
/// and already forwarded. The Pocket In-Charge cannot send one to Finance, so
/// seeing where each stands is the only visibility they get.
///
/// Copied from [myPocketExpenses].
@ProviderFor(myPocketExpenses)
final myPocketExpensesProvider =
    AutoDisposeFutureProvider<List<Expense>>.internal(
  myPocketExpenses,
  name: r'myPocketExpensesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myPocketExpensesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyPocketExpensesRef = AutoDisposeFutureProviderRef<List<Expense>>;
String _$myPocketWallHash() => r'05ca7f9a1339b7538af46c6aa671c485eb38de7d';

/// This pocket's wall.
///
/// Copied from [myPocketWall].
@ProviderFor(myPocketWall)
final myPocketWallProvider =
    AutoDisposeFutureProvider<List<Map<String, dynamic>>>.internal(
  myPocketWall,
  name: r'myPocketWallProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myPocketWallHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyPocketWallRef
    = AutoDisposeFutureProviderRef<List<Map<String, dynamic>>>;
String _$programAttendanceHash() => r'4a6bd02cb3180addc02e6a468327da172963d060';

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

/// Who was marked present at one program.
///
/// Returned as a set of `entity_id`, which is what the attendance screen
/// toggles against. Pocket members are `org_members`, so `entity_type` is
/// always 'org_member' here — the polymorphic pair also covers profiles, but a
/// pocket roster has none.
///
/// Copied from [programAttendance].
@ProviderFor(programAttendance)
const programAttendanceProvider = ProgramAttendanceFamily();

/// Who was marked present at one program.
///
/// Returned as a set of `entity_id`, which is what the attendance screen
/// toggles against. Pocket members are `org_members`, so `entity_type` is
/// always 'org_member' here — the polymorphic pair also covers profiles, but a
/// pocket roster has none.
///
/// Copied from [programAttendance].
class ProgramAttendanceFamily extends Family<AsyncValue<Set<String>>> {
  /// Who was marked present at one program.
  ///
  /// Returned as a set of `entity_id`, which is what the attendance screen
  /// toggles against. Pocket members are `org_members`, so `entity_type` is
  /// always 'org_member' here — the polymorphic pair also covers profiles, but a
  /// pocket roster has none.
  ///
  /// Copied from [programAttendance].
  const ProgramAttendanceFamily();

  /// Who was marked present at one program.
  ///
  /// Returned as a set of `entity_id`, which is what the attendance screen
  /// toggles against. Pocket members are `org_members`, so `entity_type` is
  /// always 'org_member' here — the polymorphic pair also covers profiles, but a
  /// pocket roster has none.
  ///
  /// Copied from [programAttendance].
  ProgramAttendanceProvider call(
    String programId,
  ) {
    return ProgramAttendanceProvider(
      programId,
    );
  }

  @override
  ProgramAttendanceProvider getProviderOverride(
    covariant ProgramAttendanceProvider provider,
  ) {
    return call(
      provider.programId,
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
  String? get name => r'programAttendanceProvider';
}

/// Who was marked present at one program.
///
/// Returned as a set of `entity_id`, which is what the attendance screen
/// toggles against. Pocket members are `org_members`, so `entity_type` is
/// always 'org_member' here — the polymorphic pair also covers profiles, but a
/// pocket roster has none.
///
/// Copied from [programAttendance].
class ProgramAttendanceProvider extends AutoDisposeFutureProvider<Set<String>> {
  /// Who was marked present at one program.
  ///
  /// Returned as a set of `entity_id`, which is what the attendance screen
  /// toggles against. Pocket members are `org_members`, so `entity_type` is
  /// always 'org_member' here — the polymorphic pair also covers profiles, but a
  /// pocket roster has none.
  ///
  /// Copied from [programAttendance].
  ProgramAttendanceProvider(
    String programId,
  ) : this._internal(
          (ref) => programAttendance(
            ref as ProgramAttendanceRef,
            programId,
          ),
          from: programAttendanceProvider,
          name: r'programAttendanceProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programAttendanceHash,
          dependencies: ProgramAttendanceFamily._dependencies,
          allTransitiveDependencies:
              ProgramAttendanceFamily._allTransitiveDependencies,
          programId: programId,
        );

  ProgramAttendanceProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.programId,
  }) : super.internal();

  final String programId;

  @override
  Override overrideWith(
    FutureOr<Set<String>> Function(ProgramAttendanceRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramAttendanceProvider._internal(
        (ref) => create(ref as ProgramAttendanceRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        programId: programId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Set<String>> createElement() {
    return _ProgramAttendanceProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramAttendanceProvider && other.programId == programId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, programId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramAttendanceRef on AutoDisposeFutureProviderRef<Set<String>> {
  /// The parameter `programId` of this provider.
  String get programId;
}

class _ProgramAttendanceProviderElement
    extends AutoDisposeFutureProviderElement<Set<String>>
    with ProgramAttendanceRef {
  _ProgramAttendanceProviderElement(super.provider);

  @override
  String get programId => (origin as ProgramAttendanceProvider).programId;
}

String _$pocketSummaryHash() => r'dcc58d569d63a836c54b88edbd0f3919659ca67b';

/// One round trip. This awaited the whole roster and every programme the pocket
/// has ever held, to produce two counts and the newest row.
///
/// Copied from [pocketSummary].
@ProviderFor(pocketSummary)
final pocketSummaryProvider = AutoDisposeFutureProvider<PocketSummary>.internal(
  pocketSummary,
  name: r'pocketSummaryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pocketSummaryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PocketSummaryRef = AutoDisposeFutureProviderRef<PocketSummary>;
String _$absentFromLastProgramHash() =>
    r'4d22e9f04baca1083db1d57dd9e5cbfda41082f1';

/// Members who missed the most recent program — the follow-up list.
///
/// Empty when no program has been logged yet: nobody can be absent from an
/// event that never happened, and showing the whole roster as "absent" on day
/// one would be a screen full of false alarms.
///
/// Copied from [absentFromLastProgram].
@ProviderFor(absentFromLastProgram)
final absentFromLastProgramProvider =
    AutoDisposeFutureProvider<List<OrgMember>>.internal(
  absentFromLastProgram,
  name: r'absentFromLastProgramProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$absentFromLastProgramHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AbsentFromLastProgramRef
    = AutoDisposeFutureProviderRef<List<OrgMember>>;
String _$pocketStreakLeadersHash() =>
    r'75d39f42a52f768115c288c579c716fc462484dd';

/// Streak leaders in this pocket.
///
/// Rank and streak ONLY (CLAUDE.md rule 21). Necki points are private and are
/// not even selected — `org_members_view` omits the column entirely, so there
/// is nothing here to leak.
///
/// Copied from [pocketStreakLeaders].
@ProviderFor(pocketStreakLeaders)
final pocketStreakLeadersProvider =
    AutoDisposeFutureProvider<List<OrgMember>>.internal(
  pocketStreakLeaders,
  name: r'pocketStreakLeadersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pocketStreakLeadersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PocketStreakLeadersRef = AutoDisposeFutureProviderRef<List<OrgMember>>;
String _$pocketIcActionsHash() => r'51fd151a4a7cadd7a58f009b4126855edf77470d';

/// The Pocket In-Charge's writes.
///
/// Copied from [PocketIcActions].
@ProviderFor(PocketIcActions)
final pocketIcActionsProvider =
    AutoDisposeNotifierProvider<PocketIcActions, void>.internal(
  PocketIcActions.new,
  name: r'pocketIcActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pocketIcActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PocketIcActions = AutoDisposeNotifier<void>;
String _$pocketAvatarActionsHash() =>
    r'3f93418f40d706764e8dce8595f6d0da35e15b0e';

/// Setting the POCKET's own picture.
///
/// A separate notifier rather than a method on an existing one: nothing else
/// in this file writes, and every other provider here is a plain read.
///
/// ⚠️ THE WRITE GOES THROUGH AN RPC, NOT A PATCH ON `pockets`. Same shape as
/// the circle side — `pockets` has a Nazim-only UPDATE policy, and a policy
/// wide enough to let an In-Charge write `avatar_url` is wide enough to let
/// them write `is_active`. `set_pocket_avatar()` (126 §2) writes one column
/// after checking that the caller is THIS pocket's In-Charge, not merely an
/// In-Charge somewhere.
///
/// Copied from [PocketAvatarActions].
@ProviderFor(PocketAvatarActions)
final pocketAvatarActionsProvider =
    AutoDisposeNotifierProvider<PocketAvatarActions, void>.internal(
  PocketAvatarActions.new,
  name: r'pocketAvatarActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pocketAvatarActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PocketAvatarActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
