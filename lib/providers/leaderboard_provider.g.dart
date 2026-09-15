// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'leaderboard_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$circleBoardHash() => r'7542e3375097997a3fccfebeb8a0aa094a38f679';

/// Circles, org-wide. Every member can see this, not just the Nazim.
///
/// `leaderboard_circles()` is VOLATILE, not STABLE — it can build the
/// period's snapshot on first read via `leaderboard_current_season()`. A
/// STABLE declaration here would make PostgREST pick a read-only transaction
/// and that write would fail with 25006, so this is not something to "fix"
/// if it is ever revisited.
///
/// Copied from [circleBoard].
@ProviderFor(circleBoard)
final circleBoardProvider =
    AutoDisposeFutureProvider<List<LeaderboardStanding>>.internal(
  circleBoard,
  name: r'circleBoardProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$circleBoardHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CircleBoardRef
    = AutoDisposeFutureProviderRef<List<LeaderboardStanding>>;
String _$pocketBoardHash() => r'97dd95e19d41a620dd0cbd8b7d24394f56744b00';

/// Pockets, org-wide. Empty until pocket scores are written — see
/// `leaderboard_pockets()` in 118 §4; the snapshot builder only writes
/// `board = 'circle'` rows so far, so an empty list here is an ordinary
/// state, not an error.
///
/// Copied from [pocketBoard].
@ProviderFor(pocketBoard)
final pocketBoardProvider =
    AutoDisposeFutureProvider<List<LeaderboardStanding>>.internal(
  pocketBoard,
  name: r'pocketBoardProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$pocketBoardHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PocketBoardRef
    = AutoDisposeFutureProviderRef<List<LeaderboardStanding>>;
String _$memberBoardHash() => r'871264d20a52003fdb867c98f7944d43bc02a035';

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

/// The member board at the caller's chosen scope: a sealed ranking, with the
/// reader's own figures live.
///
/// ⚠️ THIS USED TO BE COMPUTED ON EVERY READ and is not any more — patch 205.
/// `member_scores()` costs four correlated subqueries per person, measured at
/// 401ms and 209,448 buffers for a 500-member halqa, and it ran per request.
/// The ranked list now comes from the snapshot `leaderboard_build_snapshot()`
/// writes when a half-month period closes, on the same cycle as the circle and
/// pocket boards.
///
/// What stayed live is the reader's OWN row — one person's scoring rather than
/// the halqa's — so a prayer logged this morning still moves his numbers this
/// morning. His PLACE settles when the period closes.
///
/// Copied from [memberBoard].
@ProviderFor(memberBoard)
const memberBoardProvider = MemberBoardFamily();

/// The member board at the caller's chosen scope: a sealed ranking, with the
/// reader's own figures live.
///
/// ⚠️ THIS USED TO BE COMPUTED ON EVERY READ and is not any more — patch 205.
/// `member_scores()` costs four correlated subqueries per person, measured at
/// 401ms and 209,448 buffers for a 500-member halqa, and it ran per request.
/// The ranked list now comes from the snapshot `leaderboard_build_snapshot()`
/// writes when a half-month period closes, on the same cycle as the circle and
/// pocket boards.
///
/// What stayed live is the reader's OWN row — one person's scoring rather than
/// the halqa's — so a prayer logged this morning still moves his numbers this
/// morning. His PLACE settles when the period closes.
///
/// Copied from [memberBoard].
class MemberBoardFamily extends Family<AsyncValue<List<LeaderboardStanding>>> {
  /// The member board at the caller's chosen scope: a sealed ranking, with the
  /// reader's own figures live.
  ///
  /// ⚠️ THIS USED TO BE COMPUTED ON EVERY READ and is not any more — patch 205.
  /// `member_scores()` costs four correlated subqueries per person, measured at
  /// 401ms and 209,448 buffers for a 500-member halqa, and it ran per request.
  /// The ranked list now comes from the snapshot `leaderboard_build_snapshot()`
  /// writes when a half-month period closes, on the same cycle as the circle and
  /// pocket boards.
  ///
  /// What stayed live is the reader's OWN row — one person's scoring rather than
  /// the halqa's — so a prayer logged this morning still moves his numbers this
  /// morning. His PLACE settles when the period closes.
  ///
  /// Copied from [memberBoard].
  const MemberBoardFamily();

  /// The member board at the caller's chosen scope: a sealed ranking, with the
  /// reader's own figures live.
  ///
  /// ⚠️ THIS USED TO BE COMPUTED ON EVERY READ and is not any more — patch 205.
  /// `member_scores()` costs four correlated subqueries per person, measured at
  /// 401ms and 209,448 buffers for a 500-member halqa, and it ran per request.
  /// The ranked list now comes from the snapshot `leaderboard_build_snapshot()`
  /// writes when a half-month period closes, on the same cycle as the circle and
  /// pocket boards.
  ///
  /// What stayed live is the reader's OWN row — one person's scoring rather than
  /// the halqa's — so a prayer logged this morning still moves his numbers this
  /// morning. His PLACE settles when the period closes.
  ///
  /// Copied from [memberBoard].
  MemberBoardProvider call({
    BoardScope scope = BoardScope.halqa,
  }) {
    return MemberBoardProvider(
      scope: scope,
    );
  }

  @override
  MemberBoardProvider getProviderOverride(
    covariant MemberBoardProvider provider,
  ) {
    return call(
      scope: provider.scope,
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
  String? get name => r'memberBoardProvider';
}

/// The member board at the caller's chosen scope: a sealed ranking, with the
/// reader's own figures live.
///
/// ⚠️ THIS USED TO BE COMPUTED ON EVERY READ and is not any more — patch 205.
/// `member_scores()` costs four correlated subqueries per person, measured at
/// 401ms and 209,448 buffers for a 500-member halqa, and it ran per request.
/// The ranked list now comes from the snapshot `leaderboard_build_snapshot()`
/// writes when a half-month period closes, on the same cycle as the circle and
/// pocket boards.
///
/// What stayed live is the reader's OWN row — one person's scoring rather than
/// the halqa's — so a prayer logged this morning still moves his numbers this
/// morning. His PLACE settles when the period closes.
///
/// Copied from [memberBoard].
class MemberBoardProvider
    extends AutoDisposeFutureProvider<List<LeaderboardStanding>> {
  /// The member board at the caller's chosen scope: a sealed ranking, with the
  /// reader's own figures live.
  ///
  /// ⚠️ THIS USED TO BE COMPUTED ON EVERY READ and is not any more — patch 205.
  /// `member_scores()` costs four correlated subqueries per person, measured at
  /// 401ms and 209,448 buffers for a 500-member halqa, and it ran per request.
  /// The ranked list now comes from the snapshot `leaderboard_build_snapshot()`
  /// writes when a half-month period closes, on the same cycle as the circle and
  /// pocket boards.
  ///
  /// What stayed live is the reader's OWN row — one person's scoring rather than
  /// the halqa's — so a prayer logged this morning still moves his numbers this
  /// morning. His PLACE settles when the period closes.
  ///
  /// Copied from [memberBoard].
  MemberBoardProvider({
    BoardScope scope = BoardScope.halqa,
  }) : this._internal(
          (ref) => memberBoard(
            ref as MemberBoardRef,
            scope: scope,
          ),
          from: memberBoardProvider,
          name: r'memberBoardProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$memberBoardHash,
          dependencies: MemberBoardFamily._dependencies,
          allTransitiveDependencies:
              MemberBoardFamily._allTransitiveDependencies,
          scope: scope,
        );

  MemberBoardProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.scope,
  }) : super.internal();

  final BoardScope scope;

  @override
  Override overrideWith(
    FutureOr<List<LeaderboardStanding>> Function(MemberBoardRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MemberBoardProvider._internal(
        (ref) => create(ref as MemberBoardRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        scope: scope,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<LeaderboardStanding>> createElement() {
    return _MemberBoardProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MemberBoardProvider && other.scope == scope;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, scope.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MemberBoardRef
    on AutoDisposeFutureProviderRef<List<LeaderboardStanding>> {
  /// The parameter `scope` of this provider.
  BoardScope get scope;
}

class _MemberBoardProviderElement
    extends AutoDisposeFutureProviderElement<List<LeaderboardStanding>>
    with MemberBoardRef {
  _MemberBoardProviderElement(super.provider);

  @override
  BoardScope get scope => (origin as MemberBoardProvider).scope;
}

String _$standingDetailHash() => r'50f1675a55e1f51fc1712083fb4c722f10ae65be';

/// The breakdown behind one circle's or pocket's place — patch 125's
/// `leaderboard_standing_detail()`.
///
/// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
/// anything else, deliberately: a member has no programmes of their own to
/// count, so there is no breakdown of the kind this sheet shows. Passing
/// 'member' is a programming error and is meant to be loud — do not "fix" it
/// here by returning null.
///
/// ⚠️ THE OLD REASON IS GONE, THE RULE IS NOT. This used to say a member had
/// no snapshot row to explain. After 205 he does — `leaderboard_standings`
/// carries board = 'member'. What has not changed is that the sheet describes
/// programmes held and attendance gathered, which is a question about a circle
/// or a pocket and not about a person.
///
/// Family-keyed on both arguments so two entities' sheets do not share a cache
/// entry. `keepAlive` is deliberately OFF: the standing this describes is
/// sealed for ten days, but the sheet is transient, and holding every tapped
/// circle's detail for the life of the app buys nothing a reader would notice.
///
/// Copied from [standingDetail].
@ProviderFor(standingDetail)
const standingDetailProvider = StandingDetailFamily();

/// The breakdown behind one circle's or pocket's place — patch 125's
/// `leaderboard_standing_detail()`.
///
/// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
/// anything else, deliberately: a member has no programmes of their own to
/// count, so there is no breakdown of the kind this sheet shows. Passing
/// 'member' is a programming error and is meant to be loud — do not "fix" it
/// here by returning null.
///
/// ⚠️ THE OLD REASON IS GONE, THE RULE IS NOT. This used to say a member had
/// no snapshot row to explain. After 205 he does — `leaderboard_standings`
/// carries board = 'member'. What has not changed is that the sheet describes
/// programmes held and attendance gathered, which is a question about a circle
/// or a pocket and not about a person.
///
/// Family-keyed on both arguments so two entities' sheets do not share a cache
/// entry. `keepAlive` is deliberately OFF: the standing this describes is
/// sealed for ten days, but the sheet is transient, and holding every tapped
/// circle's detail for the life of the app buys nothing a reader would notice.
///
/// Copied from [standingDetail].
class StandingDetailFamily extends Family<AsyncValue<LeaderboardDetail?>> {
  /// The breakdown behind one circle's or pocket's place — patch 125's
  /// `leaderboard_standing_detail()`.
  ///
  /// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
  /// anything else, deliberately: a member has no programmes of their own to
  /// count, so there is no breakdown of the kind this sheet shows. Passing
  /// 'member' is a programming error and is meant to be loud — do not "fix" it
  /// here by returning null.
  ///
  /// ⚠️ THE OLD REASON IS GONE, THE RULE IS NOT. This used to say a member had
  /// no snapshot row to explain. After 205 he does — `leaderboard_standings`
  /// carries board = 'member'. What has not changed is that the sheet describes
  /// programmes held and attendance gathered, which is a question about a circle
  /// or a pocket and not about a person.
  ///
  /// Family-keyed on both arguments so two entities' sheets do not share a cache
  /// entry. `keepAlive` is deliberately OFF: the standing this describes is
  /// sealed for ten days, but the sheet is transient, and holding every tapped
  /// circle's detail for the life of the app buys nothing a reader would notice.
  ///
  /// Copied from [standingDetail].
  const StandingDetailFamily();

  /// The breakdown behind one circle's or pocket's place — patch 125's
  /// `leaderboard_standing_detail()`.
  ///
  /// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
  /// anything else, deliberately: a member has no programmes of their own to
  /// count, so there is no breakdown of the kind this sheet shows. Passing
  /// 'member' is a programming error and is meant to be loud — do not "fix" it
  /// here by returning null.
  ///
  /// ⚠️ THE OLD REASON IS GONE, THE RULE IS NOT. This used to say a member had
  /// no snapshot row to explain. After 205 he does — `leaderboard_standings`
  /// carries board = 'member'. What has not changed is that the sheet describes
  /// programmes held and attendance gathered, which is a question about a circle
  /// or a pocket and not about a person.
  ///
  /// Family-keyed on both arguments so two entities' sheets do not share a cache
  /// entry. `keepAlive` is deliberately OFF: the standing this describes is
  /// sealed for ten days, but the sheet is transient, and holding every tapped
  /// circle's detail for the life of the app buys nothing a reader would notice.
  ///
  /// Copied from [standingDetail].
  StandingDetailProvider call({
    required String board,
    required String entityId,
  }) {
    return StandingDetailProvider(
      board: board,
      entityId: entityId,
    );
  }

  @override
  StandingDetailProvider getProviderOverride(
    covariant StandingDetailProvider provider,
  ) {
    return call(
      board: provider.board,
      entityId: provider.entityId,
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
  String? get name => r'standingDetailProvider';
}

/// The breakdown behind one circle's or pocket's place — patch 125's
/// `leaderboard_standing_detail()`.
///
/// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
/// anything else, deliberately: a member has no programmes of their own to
/// count, so there is no breakdown of the kind this sheet shows. Passing
/// 'member' is a programming error and is meant to be loud — do not "fix" it
/// here by returning null.
///
/// ⚠️ THE OLD REASON IS GONE, THE RULE IS NOT. This used to say a member had
/// no snapshot row to explain. After 205 he does — `leaderboard_standings`
/// carries board = 'member'. What has not changed is that the sheet describes
/// programmes held and attendance gathered, which is a question about a circle
/// or a pocket and not about a person.
///
/// Family-keyed on both arguments so two entities' sheets do not share a cache
/// entry. `keepAlive` is deliberately OFF: the standing this describes is
/// sealed for ten days, but the sheet is transient, and holding every tapped
/// circle's detail for the life of the app buys nothing a reader would notice.
///
/// Copied from [standingDetail].
class StandingDetailProvider
    extends AutoDisposeFutureProvider<LeaderboardDetail?> {
  /// The breakdown behind one circle's or pocket's place — patch 125's
  /// `leaderboard_standing_detail()`.
  ///
  /// ⚠️ `board` IS 'circle' OR 'pocket', NEVER 'member'. The RPC raises 22023 on
  /// anything else, deliberately: a member has no programmes of their own to
  /// count, so there is no breakdown of the kind this sheet shows. Passing
  /// 'member' is a programming error and is meant to be loud — do not "fix" it
  /// here by returning null.
  ///
  /// ⚠️ THE OLD REASON IS GONE, THE RULE IS NOT. This used to say a member had
  /// no snapshot row to explain. After 205 he does — `leaderboard_standings`
  /// carries board = 'member'. What has not changed is that the sheet describes
  /// programmes held and attendance gathered, which is a question about a circle
  /// or a pocket and not about a person.
  ///
  /// Family-keyed on both arguments so two entities' sheets do not share a cache
  /// entry. `keepAlive` is deliberately OFF: the standing this describes is
  /// sealed for ten days, but the sheet is transient, and holding every tapped
  /// circle's detail for the life of the app buys nothing a reader would notice.
  ///
  /// Copied from [standingDetail].
  StandingDetailProvider({
    required String board,
    required String entityId,
  }) : this._internal(
          (ref) => standingDetail(
            ref as StandingDetailRef,
            board: board,
            entityId: entityId,
          ),
          from: standingDetailProvider,
          name: r'standingDetailProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$standingDetailHash,
          dependencies: StandingDetailFamily._dependencies,
          allTransitiveDependencies:
              StandingDetailFamily._allTransitiveDependencies,
          board: board,
          entityId: entityId,
        );

  StandingDetailProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.board,
    required this.entityId,
  }) : super.internal();

  final String board;
  final String entityId;

  @override
  Override overrideWith(
    FutureOr<LeaderboardDetail?> Function(StandingDetailRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: StandingDetailProvider._internal(
        (ref) => create(ref as StandingDetailRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        board: board,
        entityId: entityId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<LeaderboardDetail?> createElement() {
    return _StandingDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is StandingDetailProvider &&
        other.board == board &&
        other.entityId == entityId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, board.hashCode);
    hash = _SystemHash.combine(hash, entityId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin StandingDetailRef on AutoDisposeFutureProviderRef<LeaderboardDetail?> {
  /// The parameter `board` of this provider.
  String get board;

  /// The parameter `entityId` of this provider.
  String get entityId;
}

class _StandingDetailProviderElement
    extends AutoDisposeFutureProviderElement<LeaderboardDetail?>
    with StandingDetailRef {
  _StandingDetailProviderElement(super.provider);

  @override
  String get board => (origin as StandingDetailProvider).board;
  @override
  String get entityId => (origin as StandingDetailProvider).entityId;
}

String _$memberStandingDetailHash() =>
    r'e228b09aabe1843f3876302658f6091b300bd054';

/// See also [memberStandingDetail].
@ProviderFor(memberStandingDetail)
const memberStandingDetailProvider = MemberStandingDetailFamily();

/// See also [memberStandingDetail].
class MemberStandingDetailFamily
    extends Family<AsyncValue<MemberStandingDetail?>> {
  /// See also [memberStandingDetail].
  const MemberStandingDetailFamily();

  /// See also [memberStandingDetail].
  MemberStandingDetailProvider call(
    String profileId,
  ) {
    return MemberStandingDetailProvider(
      profileId,
    );
  }

  @override
  MemberStandingDetailProvider getProviderOverride(
    covariant MemberStandingDetailProvider provider,
  ) {
    return call(
      provider.profileId,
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
  String? get name => r'memberStandingDetailProvider';
}

/// See also [memberStandingDetail].
class MemberStandingDetailProvider
    extends AutoDisposeFutureProvider<MemberStandingDetail?> {
  /// See also [memberStandingDetail].
  MemberStandingDetailProvider(
    String profileId,
  ) : this._internal(
          (ref) => memberStandingDetail(
            ref as MemberStandingDetailRef,
            profileId,
          ),
          from: memberStandingDetailProvider,
          name: r'memberStandingDetailProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$memberStandingDetailHash,
          dependencies: MemberStandingDetailFamily._dependencies,
          allTransitiveDependencies:
              MemberStandingDetailFamily._allTransitiveDependencies,
          profileId: profileId,
        );

  MemberStandingDetailProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.profileId,
  }) : super.internal();

  final String profileId;

  @override
  Override overrideWith(
    FutureOr<MemberStandingDetail?> Function(MemberStandingDetailRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MemberStandingDetailProvider._internal(
        (ref) => create(ref as MemberStandingDetailRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        profileId: profileId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<MemberStandingDetail?> createElement() {
    return _MemberStandingDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MemberStandingDetailProvider &&
        other.profileId == profileId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, profileId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MemberStandingDetailRef
    on AutoDisposeFutureProviderRef<MemberStandingDetail?> {
  /// The parameter `profileId` of this provider.
  String get profileId;
}

class _MemberStandingDetailProviderElement
    extends AutoDisposeFutureProviderElement<MemberStandingDetail?>
    with MemberStandingDetailRef {
  _MemberStandingDetailProviderElement(super.provider);

  @override
  String get profileId => (origin as MemberStandingDetailProvider).profileId;
}

String _$memberMedalCountsHash() => r'55392583beba9a015ff1504bbe0be8fc9f17010a';

/// How many of each medal a member holds — gold first, then silver, then
/// bronze. Tiers never won are absent rather than zero (patch 148), so the
/// caller draws one badge per returned row and nothing for the rest.
///
/// Copied from [memberMedalCounts].
@ProviderFor(memberMedalCounts)
const memberMedalCountsProvider = MemberMedalCountsFamily();

/// How many of each medal a member holds — gold first, then silver, then
/// bronze. Tiers never won are absent rather than zero (patch 148), so the
/// caller draws one badge per returned row and nothing for the rest.
///
/// Copied from [memberMedalCounts].
class MemberMedalCountsFamily
    extends Family<AsyncValue<List<({int medal, int count})>>> {
  /// How many of each medal a member holds — gold first, then silver, then
  /// bronze. Tiers never won are absent rather than zero (patch 148), so the
  /// caller draws one badge per returned row and nothing for the rest.
  ///
  /// Copied from [memberMedalCounts].
  const MemberMedalCountsFamily();

  /// How many of each medal a member holds — gold first, then silver, then
  /// bronze. Tiers never won are absent rather than zero (patch 148), so the
  /// caller draws one badge per returned row and nothing for the rest.
  ///
  /// Copied from [memberMedalCounts].
  MemberMedalCountsProvider call(
    String profileId,
  ) {
    return MemberMedalCountsProvider(
      profileId,
    );
  }

  @override
  MemberMedalCountsProvider getProviderOverride(
    covariant MemberMedalCountsProvider provider,
  ) {
    return call(
      provider.profileId,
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
  String? get name => r'memberMedalCountsProvider';
}

/// How many of each medal a member holds — gold first, then silver, then
/// bronze. Tiers never won are absent rather than zero (patch 148), so the
/// caller draws one badge per returned row and nothing for the rest.
///
/// Copied from [memberMedalCounts].
class MemberMedalCountsProvider
    extends AutoDisposeFutureProvider<List<({int medal, int count})>> {
  /// How many of each medal a member holds — gold first, then silver, then
  /// bronze. Tiers never won are absent rather than zero (patch 148), so the
  /// caller draws one badge per returned row and nothing for the rest.
  ///
  /// Copied from [memberMedalCounts].
  MemberMedalCountsProvider(
    String profileId,
  ) : this._internal(
          (ref) => memberMedalCounts(
            ref as MemberMedalCountsRef,
            profileId,
          ),
          from: memberMedalCountsProvider,
          name: r'memberMedalCountsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$memberMedalCountsHash,
          dependencies: MemberMedalCountsFamily._dependencies,
          allTransitiveDependencies:
              MemberMedalCountsFamily._allTransitiveDependencies,
          profileId: profileId,
        );

  MemberMedalCountsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.profileId,
  }) : super.internal();

  final String profileId;

  @override
  Override overrideWith(
    FutureOr<List<({int medal, int count})>> Function(
            MemberMedalCountsRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MemberMedalCountsProvider._internal(
        (ref) => create(ref as MemberMedalCountsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        profileId: profileId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<({int medal, int count})>>
      createElement() {
    return _MemberMedalCountsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MemberMedalCountsProvider && other.profileId == profileId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, profileId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MemberMedalCountsRef
    on AutoDisposeFutureProviderRef<List<({int medal, int count})>> {
  /// The parameter `profileId` of this provider.
  String get profileId;
}

class _MemberMedalCountsProviderElement
    extends AutoDisposeFutureProviderElement<List<({int medal, int count})>>
    with MemberMedalCountsRef {
  _MemberMedalCountsProviderElement(super.provider);

  @override
  String get profileId => (origin as MemberMedalCountsProvider).profileId;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
