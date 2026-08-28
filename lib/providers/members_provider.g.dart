// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'members_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myPocketMembersHash() => r'c7a24fe4a06532b652ad5417f3a3ff5921753215';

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

/// Members of the pocket the signed-in user runs.
///
/// Copied from [myPocketMembers].
@ProviderFor(myPocketMembers)
const myPocketMembersProvider = MyPocketMembersFamily();

/// Members of the pocket the signed-in user runs.
///
/// Copied from [myPocketMembers].
class MyPocketMembersFamily extends Family<AsyncValue<List<OrgMember>>> {
  /// Members of the pocket the signed-in user runs.
  ///
  /// Copied from [myPocketMembers].
  const MyPocketMembersFamily();

  /// Members of the pocket the signed-in user runs.
  ///
  /// Copied from [myPocketMembers].
  MyPocketMembersProvider call(
    String? pocketId,
  ) {
    return MyPocketMembersProvider(
      pocketId,
    );
  }

  @override
  MyPocketMembersProvider getProviderOverride(
    covariant MyPocketMembersProvider provider,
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
  String? get name => r'myPocketMembersProvider';
}

/// Members of the pocket the signed-in user runs.
///
/// Copied from [myPocketMembers].
class MyPocketMembersProvider
    extends AutoDisposeFutureProvider<List<OrgMember>> {
  /// Members of the pocket the signed-in user runs.
  ///
  /// Copied from [myPocketMembers].
  MyPocketMembersProvider(
    String? pocketId,
  ) : this._internal(
          (ref) => myPocketMembers(
            ref as MyPocketMembersRef,
            pocketId,
          ),
          from: myPocketMembersProvider,
          name: r'myPocketMembersProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$myPocketMembersHash,
          dependencies: MyPocketMembersFamily._dependencies,
          allTransitiveDependencies:
              MyPocketMembersFamily._allTransitiveDependencies,
          pocketId: pocketId,
        );

  MyPocketMembersProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.pocketId,
  }) : super.internal();

  final String? pocketId;

  @override
  Override overrideWith(
    FutureOr<List<OrgMember>> Function(MyPocketMembersRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MyPocketMembersProvider._internal(
        (ref) => create(ref as MyPocketMembersRef),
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
  AutoDisposeFutureProviderElement<List<OrgMember>> createElement() {
    return _MyPocketMembersProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MyPocketMembersProvider && other.pocketId == pocketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, pocketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MyPocketMembersRef on AutoDisposeFutureProviderRef<List<OrgMember>> {
  /// The parameter `pocketId` of this provider.
  String? get pocketId;
}

class _MyPocketMembersProviderElement
    extends AutoDisposeFutureProviderElement<List<OrgMember>>
    with MyPocketMembersRef {
  _MyPocketMembersProviderElement(super.provider);

  @override
  String? get pocketId => (origin as MyPocketMembersProvider).pocketId;
}

String _$memberAttendanceHash() => r'a639bda4ee1f38acf48376bc77631856a6ff05d7';

/// One member's recent attendance, newest first.
///
/// Powers the history block on the member detail screen. Bounded to a page —
/// `attendance_records` is a ledger that grows with every programme forever,
/// and nobody scrolls two years back to check whether someone came.
///
/// The join reaches through to `programs` for the name and date, because a
/// list of programme ids tells a reader nothing.
///
/// Copied from [memberAttendance].
@ProviderFor(memberAttendance)
const memberAttendanceProvider = MemberAttendanceFamily();

/// One member's recent attendance, newest first.
///
/// Powers the history block on the member detail screen. Bounded to a page —
/// `attendance_records` is a ledger that grows with every programme forever,
/// and nobody scrolls two years back to check whether someone came.
///
/// The join reaches through to `programs` for the name and date, because a
/// list of programme ids tells a reader nothing.
///
/// Copied from [memberAttendance].
class MemberAttendanceFamily
    extends Family<AsyncValue<List<({String programName, DateTime heldOn})>>> {
  /// One member's recent attendance, newest first.
  ///
  /// Powers the history block on the member detail screen. Bounded to a page —
  /// `attendance_records` is a ledger that grows with every programme forever,
  /// and nobody scrolls two years back to check whether someone came.
  ///
  /// The join reaches through to `programs` for the name and date, because a
  /// list of programme ids tells a reader nothing.
  ///
  /// Copied from [memberAttendance].
  const MemberAttendanceFamily();

  /// One member's recent attendance, newest first.
  ///
  /// Powers the history block on the member detail screen. Bounded to a page —
  /// `attendance_records` is a ledger that grows with every programme forever,
  /// and nobody scrolls two years back to check whether someone came.
  ///
  /// The join reaches through to `programs` for the name and date, because a
  /// list of programme ids tells a reader nothing.
  ///
  /// Copied from [memberAttendance].
  MemberAttendanceProvider call(
    String entityId, {
    String entityType = 'org_member',
  }) {
    return MemberAttendanceProvider(
      entityId,
      entityType: entityType,
    );
  }

  @override
  MemberAttendanceProvider getProviderOverride(
    covariant MemberAttendanceProvider provider,
  ) {
    return call(
      provider.entityId,
      entityType: provider.entityType,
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
  String? get name => r'memberAttendanceProvider';
}

/// One member's recent attendance, newest first.
///
/// Powers the history block on the member detail screen. Bounded to a page —
/// `attendance_records` is a ledger that grows with every programme forever,
/// and nobody scrolls two years back to check whether someone came.
///
/// The join reaches through to `programs` for the name and date, because a
/// list of programme ids tells a reader nothing.
///
/// Copied from [memberAttendance].
class MemberAttendanceProvider extends AutoDisposeFutureProvider<
    List<({String programName, DateTime heldOn})>> {
  /// One member's recent attendance, newest first.
  ///
  /// Powers the history block on the member detail screen. Bounded to a page —
  /// `attendance_records` is a ledger that grows with every programme forever,
  /// and nobody scrolls two years back to check whether someone came.
  ///
  /// The join reaches through to `programs` for the name and date, because a
  /// list of programme ids tells a reader nothing.
  ///
  /// Copied from [memberAttendance].
  MemberAttendanceProvider(
    String entityId, {
    String entityType = 'org_member',
  }) : this._internal(
          (ref) => memberAttendance(
            ref as MemberAttendanceRef,
            entityId,
            entityType: entityType,
          ),
          from: memberAttendanceProvider,
          name: r'memberAttendanceProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$memberAttendanceHash,
          dependencies: MemberAttendanceFamily._dependencies,
          allTransitiveDependencies:
              MemberAttendanceFamily._allTransitiveDependencies,
          entityId: entityId,
          entityType: entityType,
        );

  MemberAttendanceProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.entityId,
    required this.entityType,
  }) : super.internal();

  final String entityId;
  final String entityType;

  @override
  Override overrideWith(
    FutureOr<List<({String programName, DateTime heldOn})>> Function(
            MemberAttendanceRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MemberAttendanceProvider._internal(
        (ref) => create(ref as MemberAttendanceRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        entityId: entityId,
        entityType: entityType,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<
      List<({String programName, DateTime heldOn})>> createElement() {
    return _MemberAttendanceProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MemberAttendanceProvider &&
        other.entityId == entityId &&
        other.entityType == entityType;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, entityId.hashCode);
    hash = _SystemHash.combine(hash, entityType.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MemberAttendanceRef on AutoDisposeFutureProviderRef<
    List<({String programName, DateTime heldOn})>> {
  /// The parameter `entityId` of this provider.
  String get entityId;

  /// The parameter `entityType` of this provider.
  String get entityType;
}

class _MemberAttendanceProviderElement extends AutoDisposeFutureProviderElement<
    List<({String programName, DateTime heldOn})>> with MemberAttendanceRef {
  _MemberAttendanceProviderElement(super.provider);

  @override
  String get entityId => (origin as MemberAttendanceProvider).entityId;
  @override
  String get entityType => (origin as MemberAttendanceProvider).entityType;
}

String _$membersNotifierHash() => r'2b658236cc7b0e8ab04c7f7c3906780eb9f4005d';

/// Org members, scoped automatically by RLS.
///
/// ⚠️ CORRECTED FROM BUILD_03. The spec queries:
///
///     .from('org_members')
///     .select('*, member_engagement!left(streak, longest_streak, last_attended)')
///
/// That fails outright. `member_engagement` is polymorphic on
/// (entity_type, entity_id) so it has NO foreign key to `org_members`, and
/// PostgREST refuses to embed without one:
///
///     PGRST200 — Could not find a relationship between 'org_members' and
///                'member_engagement' in the schema 'public'
///
/// `org_members_view` does that join in SQL and exposes flat `streak`,
/// `longest_streak`, `last_attended` columns, which is exactly what
/// [OrgMember.fromJson] reads — so no post-processing is needed either.
///
/// The view also omits `dormant_password`, so `select('*')` is safe here.
/// Against the raw table it would not be: SELECT on that column is revoked
/// from client roles, and `*` would fail with "permission denied for column".
///
/// Copied from [MembersNotifier].
@ProviderFor(MembersNotifier)
final membersNotifierProvider =
    AutoDisposeAsyncNotifierProvider<MembersNotifier, List<OrgMember>>.internal(
  MembersNotifier.new,
  name: r'membersNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$membersNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$MembersNotifier = AutoDisposeAsyncNotifier<List<OrgMember>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
