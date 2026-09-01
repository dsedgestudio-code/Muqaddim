// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'members_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myPocketMembersHash() => r'9e6be1b9500e8023138b0ac494207cc41312de6e';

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

String _$circleRosterCountHash() => r'03bcbdf8cb3562a7a75c9e5846e652e617d6ef04';

/// How many people are on one circle's roster, accounts or not.
///
/// A COUNT, not the rows. The Nazim's circle screen needs one integer to
/// explain why its own list is shorter than the In-Charge's — pulling the
/// roster to take `.length` would be the pattern the whole department sweep
/// exists to remove.
///
/// `head: true` sends no body at all; PostgREST answers in the `content-range`
/// header, which `.count()` reads.
///
/// Copied from [circleRosterCount].
@ProviderFor(circleRosterCount)
const circleRosterCountProvider = CircleRosterCountFamily();

/// How many people are on one circle's roster, accounts or not.
///
/// A COUNT, not the rows. The Nazim's circle screen needs one integer to
/// explain why its own list is shorter than the In-Charge's — pulling the
/// roster to take `.length` would be the pattern the whole department sweep
/// exists to remove.
///
/// `head: true` sends no body at all; PostgREST answers in the `content-range`
/// header, which `.count()` reads.
///
/// Copied from [circleRosterCount].
class CircleRosterCountFamily extends Family<AsyncValue<int>> {
  /// How many people are on one circle's roster, accounts or not.
  ///
  /// A COUNT, not the rows. The Nazim's circle screen needs one integer to
  /// explain why its own list is shorter than the In-Charge's — pulling the
  /// roster to take `.length` would be the pattern the whole department sweep
  /// exists to remove.
  ///
  /// `head: true` sends no body at all; PostgREST answers in the `content-range`
  /// header, which `.count()` reads.
  ///
  /// Copied from [circleRosterCount].
  const CircleRosterCountFamily();

  /// How many people are on one circle's roster, accounts or not.
  ///
  /// A COUNT, not the rows. The Nazim's circle screen needs one integer to
  /// explain why its own list is shorter than the In-Charge's — pulling the
  /// roster to take `.length` would be the pattern the whole department sweep
  /// exists to remove.
  ///
  /// `head: true` sends no body at all; PostgREST answers in the `content-range`
  /// header, which `.count()` reads.
  ///
  /// Copied from [circleRosterCount].
  CircleRosterCountProvider call(
    String circleId,
  ) {
    return CircleRosterCountProvider(
      circleId,
    );
  }

  @override
  CircleRosterCountProvider getProviderOverride(
    covariant CircleRosterCountProvider provider,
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
  String? get name => r'circleRosterCountProvider';
}

/// How many people are on one circle's roster, accounts or not.
///
/// A COUNT, not the rows. The Nazim's circle screen needs one integer to
/// explain why its own list is shorter than the In-Charge's — pulling the
/// roster to take `.length` would be the pattern the whole department sweep
/// exists to remove.
///
/// `head: true` sends no body at all; PostgREST answers in the `content-range`
/// header, which `.count()` reads.
///
/// Copied from [circleRosterCount].
class CircleRosterCountProvider extends AutoDisposeFutureProvider<int> {
  /// How many people are on one circle's roster, accounts or not.
  ///
  /// A COUNT, not the rows. The Nazim's circle screen needs one integer to
  /// explain why its own list is shorter than the In-Charge's — pulling the
  /// roster to take `.length` would be the pattern the whole department sweep
  /// exists to remove.
  ///
  /// `head: true` sends no body at all; PostgREST answers in the `content-range`
  /// header, which `.count()` reads.
  ///
  /// Copied from [circleRosterCount].
  CircleRosterCountProvider(
    String circleId,
  ) : this._internal(
          (ref) => circleRosterCount(
            ref as CircleRosterCountRef,
            circleId,
          ),
          from: circleRosterCountProvider,
          name: r'circleRosterCountProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$circleRosterCountHash,
          dependencies: CircleRosterCountFamily._dependencies,
          allTransitiveDependencies:
              CircleRosterCountFamily._allTransitiveDependencies,
          circleId: circleId,
        );

  CircleRosterCountProvider._internal(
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
    FutureOr<int> Function(CircleRosterCountRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CircleRosterCountProvider._internal(
        (ref) => create(ref as CircleRosterCountRef),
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
  AutoDisposeFutureProviderElement<int> createElement() {
    return _CircleRosterCountProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CircleRosterCountProvider && other.circleId == circleId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin CircleRosterCountRef on AutoDisposeFutureProviderRef<int> {
  /// The parameter `circleId` of this provider.
  String get circleId;
}

class _CircleRosterCountProviderElement
    extends AutoDisposeFutureProviderElement<int> with CircleRosterCountRef {
  _CircleRosterCountProviderElement(super.provider);

  @override
  String get circleId => (origin as CircleRosterCountProvider).circleId;
}

String _$pocketRosterCountHash() => r'cd88fd389a52b8a3435159b3650007af9c826d4e';

/// The same count for a pocket — SUGGESTIONS S5.1.
///
/// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
/// wall composer can say how many people a post is about to reach without
/// pulling a roster to measure it.
///
/// Copied from [pocketRosterCount].
@ProviderFor(pocketRosterCount)
const pocketRosterCountProvider = PocketRosterCountFamily();

/// The same count for a pocket — SUGGESTIONS S5.1.
///
/// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
/// wall composer can say how many people a post is about to reach without
/// pulling a roster to measure it.
///
/// Copied from [pocketRosterCount].
class PocketRosterCountFamily extends Family<AsyncValue<int>> {
  /// The same count for a pocket — SUGGESTIONS S5.1.
  ///
  /// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
  /// wall composer can say how many people a post is about to reach without
  /// pulling a roster to measure it.
  ///
  /// Copied from [pocketRosterCount].
  const PocketRosterCountFamily();

  /// The same count for a pocket — SUGGESTIONS S5.1.
  ///
  /// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
  /// wall composer can say how many people a post is about to reach without
  /// pulling a roster to measure it.
  ///
  /// Copied from [pocketRosterCount].
  PocketRosterCountProvider call(
    String pocketId,
  ) {
    return PocketRosterCountProvider(
      pocketId,
    );
  }

  @override
  PocketRosterCountProvider getProviderOverride(
    covariant PocketRosterCountProvider provider,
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
  String? get name => r'pocketRosterCountProvider';
}

/// The same count for a pocket — SUGGESTIONS S5.1.
///
/// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
/// wall composer can say how many people a post is about to reach without
/// pulling a roster to measure it.
///
/// Copied from [pocketRosterCount].
class PocketRosterCountProvider extends AutoDisposeFutureProvider<int> {
  /// The same count for a pocket — SUGGESTIONS S5.1.
  ///
  /// Mirrors [circleRosterCount] exactly, including `head`-style counting, so the
  /// wall composer can say how many people a post is about to reach without
  /// pulling a roster to measure it.
  ///
  /// Copied from [pocketRosterCount].
  PocketRosterCountProvider(
    String pocketId,
  ) : this._internal(
          (ref) => pocketRosterCount(
            ref as PocketRosterCountRef,
            pocketId,
          ),
          from: pocketRosterCountProvider,
          name: r'pocketRosterCountProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pocketRosterCountHash,
          dependencies: PocketRosterCountFamily._dependencies,
          allTransitiveDependencies:
              PocketRosterCountFamily._allTransitiveDependencies,
          pocketId: pocketId,
        );

  PocketRosterCountProvider._internal(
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
    FutureOr<int> Function(PocketRosterCountRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PocketRosterCountProvider._internal(
        (ref) => create(ref as PocketRosterCountRef),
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
  AutoDisposeFutureProviderElement<int> createElement() {
    return _PocketRosterCountProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PocketRosterCountProvider && other.pocketId == pocketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, pocketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PocketRosterCountRef on AutoDisposeFutureProviderRef<int> {
  /// The parameter `pocketId` of this provider.
  String get pocketId;
}

class _PocketRosterCountProviderElement
    extends AutoDisposeFutureProviderElement<int> with PocketRosterCountRef {
  _PocketRosterCountProviderElement(super.provider);

  @override
  String get pocketId => (origin as PocketRosterCountProvider).pocketId;
}

String _$orgMemberForProfileHash() =>
    r'7c8429dc16aa32996d829f11c28f711f9652ba89';

/// The roster row behind one profile, or null when there is none.
///
/// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
/// does not put anybody on a roster. So a Roufka can hold a responsibility,
/// appear in the Nazim's list, and have no `org_members` row at all — no
/// attendance, no streak, nothing to show. The screen says so rather than
/// rendering an empty person.
///
/// One row, asked for as one row. `org_members_view` so the streak and the
/// live profile name come with it (`104`).
///
/// Copied from [orgMemberForProfile].
@ProviderFor(orgMemberForProfile)
const orgMemberForProfileProvider = OrgMemberForProfileFamily();

/// The roster row behind one profile, or null when there is none.
///
/// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
/// does not put anybody on a roster. So a Roufka can hold a responsibility,
/// appear in the Nazim's list, and have no `org_members` row at all — no
/// attendance, no streak, nothing to show. The screen says so rather than
/// rendering an empty person.
///
/// One row, asked for as one row. `org_members_view` so the streak and the
/// live profile name come with it (`104`).
///
/// Copied from [orgMemberForProfile].
class OrgMemberForProfileFamily extends Family<AsyncValue<OrgMember?>> {
  /// The roster row behind one profile, or null when there is none.
  ///
  /// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
  /// does not put anybody on a roster. So a Roufka can hold a responsibility,
  /// appear in the Nazim's list, and have no `org_members` row at all — no
  /// attendance, no streak, nothing to show. The screen says so rather than
  /// rendering an empty person.
  ///
  /// One row, asked for as one row. `org_members_view` so the streak and the
  /// live profile name come with it (`104`).
  ///
  /// Copied from [orgMemberForProfile].
  const OrgMemberForProfileFamily();

  /// The roster row behind one profile, or null when there is none.
  ///
  /// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
  /// does not put anybody on a roster. So a Roufka can hold a responsibility,
  /// appear in the Nazim's list, and have no `org_members` row at all — no
  /// attendance, no streak, nothing to show. The screen says so rather than
  /// rendering an empty person.
  ///
  /// One row, asked for as one row. `org_members_view` so the streak and the
  /// live profile name come with it (`104`).
  ///
  /// Copied from [orgMemberForProfile].
  OrgMemberForProfileProvider call(
    String profileId,
  ) {
    return OrgMemberForProfileProvider(
      profileId,
    );
  }

  @override
  OrgMemberForProfileProvider getProviderOverride(
    covariant OrgMemberForProfileProvider provider,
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
  String? get name => r'orgMemberForProfileProvider';
}

/// The roster row behind one profile, or null when there is none.
///
/// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
/// does not put anybody on a roster. So a Roufka can hold a responsibility,
/// appear in the Nazim's list, and have no `org_members` row at all — no
/// attendance, no streak, nothing to show. The screen says so rather than
/// rendering an empty person.
///
/// One row, asked for as one row. `org_members_view` so the streak and the
/// live profile name come with it (`104`).
///
/// Copied from [orgMemberForProfile].
class OrgMemberForProfileProvider
    extends AutoDisposeFutureProvider<OrgMember?> {
  /// The roster row behind one profile, or null when there is none.
  ///
  /// ⚠️ NULL IS A REAL STATE, NOT AN ERROR. Promotion writes to `profiles`; it
  /// does not put anybody on a roster. So a Roufka can hold a responsibility,
  /// appear in the Nazim's list, and have no `org_members` row at all — no
  /// attendance, no streak, nothing to show. The screen says so rather than
  /// rendering an empty person.
  ///
  /// One row, asked for as one row. `org_members_view` so the streak and the
  /// live profile name come with it (`104`).
  ///
  /// Copied from [orgMemberForProfile].
  OrgMemberForProfileProvider(
    String profileId,
  ) : this._internal(
          (ref) => orgMemberForProfile(
            ref as OrgMemberForProfileRef,
            profileId,
          ),
          from: orgMemberForProfileProvider,
          name: r'orgMemberForProfileProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$orgMemberForProfileHash,
          dependencies: OrgMemberForProfileFamily._dependencies,
          allTransitiveDependencies:
              OrgMemberForProfileFamily._allTransitiveDependencies,
          profileId: profileId,
        );

  OrgMemberForProfileProvider._internal(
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
    FutureOr<OrgMember?> Function(OrgMemberForProfileRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OrgMemberForProfileProvider._internal(
        (ref) => create(ref as OrgMemberForProfileRef),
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
  AutoDisposeFutureProviderElement<OrgMember?> createElement() {
    return _OrgMemberForProfileProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OrgMemberForProfileProvider && other.profileId == profileId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, profileId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin OrgMemberForProfileRef on AutoDisposeFutureProviderRef<OrgMember?> {
  /// The parameter `profileId` of this provider.
  String get profileId;
}

class _OrgMemberForProfileProviderElement
    extends AutoDisposeFutureProviderElement<OrgMember?>
    with OrgMemberForProfileRef {
  _OrgMemberForProfileProviderElement(super.provider);

  @override
  String get profileId => (origin as OrgMemberForProfileProvider).profileId;
}

String _$membersNotifierHash() => r'7ed6c7258a1bb1e3309f32c4210f71f824b1e573';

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
