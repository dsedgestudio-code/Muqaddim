// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pockets_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$archivedPocketsHash() => r'5637bd55c869c3ef5aa6546c862dba6db7f59a31';

/// Retired pockets. Read by the Nazim's Bazm screen so a retirement can be
/// undone; nothing else looks at these.
///
/// Copied from [archivedPockets].
@ProviderFor(archivedPockets)
final archivedPocketsProvider =
    AutoDisposeFutureProvider<List<Pocket>>.internal(
  archivedPockets,
  name: r'archivedPocketsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$archivedPocketsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ArchivedPocketsRef = AutoDisposeFutureProviderRef<List<Pocket>>;
String _$pocketsForCircleHash() => r'2ea998e82bac381cf6e08e684dbe722479946e8f';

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

/// Pockets under a given circle, for the Circle In-Charge's read-only view.
///
/// Copied from [pocketsForCircle].
@ProviderFor(pocketsForCircle)
const pocketsForCircleProvider = PocketsForCircleFamily();

/// Pockets under a given circle, for the Circle In-Charge's read-only view.
///
/// Copied from [pocketsForCircle].
class PocketsForCircleFamily extends Family<AsyncValue<List<Pocket>>> {
  /// Pockets under a given circle, for the Circle In-Charge's read-only view.
  ///
  /// Copied from [pocketsForCircle].
  const PocketsForCircleFamily();

  /// Pockets under a given circle, for the Circle In-Charge's read-only view.
  ///
  /// Copied from [pocketsForCircle].
  PocketsForCircleProvider call(
    String circleId,
  ) {
    return PocketsForCircleProvider(
      circleId,
    );
  }

  @override
  PocketsForCircleProvider getProviderOverride(
    covariant PocketsForCircleProvider provider,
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
  String? get name => r'pocketsForCircleProvider';
}

/// Pockets under a given circle, for the Circle In-Charge's read-only view.
///
/// Copied from [pocketsForCircle].
class PocketsForCircleProvider extends AutoDisposeFutureProvider<List<Pocket>> {
  /// Pockets under a given circle, for the Circle In-Charge's read-only view.
  ///
  /// Copied from [pocketsForCircle].
  PocketsForCircleProvider(
    String circleId,
  ) : this._internal(
          (ref) => pocketsForCircle(
            ref as PocketsForCircleRef,
            circleId,
          ),
          from: pocketsForCircleProvider,
          name: r'pocketsForCircleProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pocketsForCircleHash,
          dependencies: PocketsForCircleFamily._dependencies,
          allTransitiveDependencies:
              PocketsForCircleFamily._allTransitiveDependencies,
          circleId: circleId,
        );

  PocketsForCircleProvider._internal(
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
    FutureOr<List<Pocket>> Function(PocketsForCircleRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PocketsForCircleProvider._internal(
        (ref) => create(ref as PocketsForCircleRef),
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
  AutoDisposeFutureProviderElement<List<Pocket>> createElement() {
    return _PocketsForCircleProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PocketsForCircleProvider && other.circleId == circleId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PocketsForCircleRef on AutoDisposeFutureProviderRef<List<Pocket>> {
  /// The parameter `circleId` of this provider.
  String get circleId;
}

class _PocketsForCircleProviderElement
    extends AutoDisposeFutureProviderElement<List<Pocket>>
    with PocketsForCircleRef {
  _PocketsForCircleProviderElement(super.provider);

  @override
  String get circleId => (origin as PocketsForCircleProvider).circleId;
}

String _$pocketByIdHash() => r'1f8599559018978002df7167413d64f83d154711';

/// One pocket, asked for as one pocket.
///
/// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
///
/// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
/// thing: read the whole list — the Nazim's read the archived list on top of
/// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
/// is the primary key. This is the query that was always available.
///
/// `circles_provider` has carried `circleById` in exactly this shape all
/// along; pockets simply never got the equivalent, so every caller improvised
/// the same scan.
///
/// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
/// `circle_name`, which the table has no columns for — reading the table
/// directly gives a pocket whose member count is always zero.
///
/// No `is_active` filter, deliberately. A retired pocket must still resolve:
/// the Nazim's detail screen is where Restore lives, and filtering here would
/// make retirement permanent by making the screen unreachable.
///
/// Copied from [pocketById].
@ProviderFor(pocketById)
const pocketByIdProvider = PocketByIdFamily();

/// One pocket, asked for as one pocket.
///
/// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
///
/// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
/// thing: read the whole list — the Nazim's read the archived list on top of
/// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
/// is the primary key. This is the query that was always available.
///
/// `circles_provider` has carried `circleById` in exactly this shape all
/// along; pockets simply never got the equivalent, so every caller improvised
/// the same scan.
///
/// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
/// `circle_name`, which the table has no columns for — reading the table
/// directly gives a pocket whose member count is always zero.
///
/// No `is_active` filter, deliberately. A retired pocket must still resolve:
/// the Nazim's detail screen is where Restore lives, and filtering here would
/// make retirement permanent by making the screen unreachable.
///
/// Copied from [pocketById].
class PocketByIdFamily extends Family<AsyncValue<Pocket?>> {
  /// One pocket, asked for as one pocket.
  ///
  /// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
  ///
  /// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
  /// thing: read the whole list — the Nazim's read the archived list on top of
  /// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
  /// is the primary key. This is the query that was always available.
  ///
  /// `circles_provider` has carried `circleById` in exactly this shape all
  /// along; pockets simply never got the equivalent, so every caller improvised
  /// the same scan.
  ///
  /// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
  /// `circle_name`, which the table has no columns for — reading the table
  /// directly gives a pocket whose member count is always zero.
  ///
  /// No `is_active` filter, deliberately. A retired pocket must still resolve:
  /// the Nazim's detail screen is where Restore lives, and filtering here would
  /// make retirement permanent by making the screen unreachable.
  ///
  /// Copied from [pocketById].
  const PocketByIdFamily();

  /// One pocket, asked for as one pocket.
  ///
  /// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
  ///
  /// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
  /// thing: read the whole list — the Nazim's read the archived list on top of
  /// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
  /// is the primary key. This is the query that was always available.
  ///
  /// `circles_provider` has carried `circleById` in exactly this shape all
  /// along; pockets simply never got the equivalent, so every caller improvised
  /// the same scan.
  ///
  /// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
  /// `circle_name`, which the table has no columns for — reading the table
  /// directly gives a pocket whose member count is always zero.
  ///
  /// No `is_active` filter, deliberately. A retired pocket must still resolve:
  /// the Nazim's detail screen is where Restore lives, and filtering here would
  /// make retirement permanent by making the screen unreachable.
  ///
  /// Copied from [pocketById].
  PocketByIdProvider call(
    String? pocketId,
  ) {
    return PocketByIdProvider(
      pocketId,
    );
  }

  @override
  PocketByIdProvider getProviderOverride(
    covariant PocketByIdProvider provider,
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
  String? get name => r'pocketByIdProvider';
}

/// One pocket, asked for as one pocket.
///
/// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
///
/// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
/// thing: read the whole list — the Nazim's read the archived list on top of
/// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
/// is the primary key. This is the query that was always available.
///
/// `circles_provider` has carried `circleById` in exactly this shape all
/// along; pockets simply never got the equivalent, so every caller improvised
/// the same scan.
///
/// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
/// `circle_name`, which the table has no columns for — reading the table
/// directly gives a pocket whose member count is always zero.
///
/// No `is_active` filter, deliberately. A retired pocket must still resolve:
/// the Nazim's detail screen is where Restore lives, and filtering here would
/// make retirement permanent by making the screen unreachable.
///
/// Copied from [pocketById].
class PocketByIdProvider extends AutoDisposeFutureProvider<Pocket?> {
  /// One pocket, asked for as one pocket.
  ///
  /// ⚠️ THREE SCREENS DOWNLOADED EVERY POCKET IN THE ORGANISATION TO FIND ONE.
  ///
  /// `myPocket`, the Nazim's pocket detail and the Bazm's all did the same
  /// thing: read the whole list — the Nazim's read the archived list on top of
  /// it — and then `.where((p) => p.id == pocketId).firstOrNull` in Dart. The id
  /// is the primary key. This is the query that was always available.
  ///
  /// `circles_provider` has carried `circleById` in exactly this shape all
  /// along; pockets simply never got the equivalent, so every caller improvised
  /// the same scan.
  ///
  /// ⚠️ READS `pockets_view`, NOT `pockets`. The view carries `member_count` and
  /// `circle_name`, which the table has no columns for — reading the table
  /// directly gives a pocket whose member count is always zero.
  ///
  /// No `is_active` filter, deliberately. A retired pocket must still resolve:
  /// the Nazim's detail screen is where Restore lives, and filtering here would
  /// make retirement permanent by making the screen unreachable.
  ///
  /// Copied from [pocketById].
  PocketByIdProvider(
    String? pocketId,
  ) : this._internal(
          (ref) => pocketById(
            ref as PocketByIdRef,
            pocketId,
          ),
          from: pocketByIdProvider,
          name: r'pocketByIdProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pocketByIdHash,
          dependencies: PocketByIdFamily._dependencies,
          allTransitiveDependencies:
              PocketByIdFamily._allTransitiveDependencies,
          pocketId: pocketId,
        );

  PocketByIdProvider._internal(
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
    FutureOr<Pocket?> Function(PocketByIdRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PocketByIdProvider._internal(
        (ref) => create(ref as PocketByIdRef),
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
  AutoDisposeFutureProviderElement<Pocket?> createElement() {
    return _PocketByIdProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PocketByIdProvider && other.pocketId == pocketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, pocketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PocketByIdRef on AutoDisposeFutureProviderRef<Pocket?> {
  /// The parameter `pocketId` of this provider.
  String? get pocketId;
}

class _PocketByIdProviderElement
    extends AutoDisposeFutureProviderElement<Pocket?> with PocketByIdRef {
  _PocketByIdProviderElement(super.provider);

  @override
  String? get pocketId => (origin as PocketByIdProvider).pocketId;
}

String _$pocketsNotifierHash() => r'c5be942a69a0d6bc6dac12df869947fbf2b6cbb6';

/// Pockets, scoped automatically by RLS.
///
/// ⚠️ CORRECTED FROM BUILD_03. The spec queries `pockets` with
/// `select('*, circles(name)')`. The embed works — `circle_id` is a real
/// foreign key — but `member_count` has NO column behind it:
///
///     42703 — column pockets.member_count does not exist
///
/// So every pocket would silently read "0 members". That matters specifically
/// because the Circle In-Charge's read-only pocket view is *exactly* name plus
/// member count (CLAUDE.md rule 17) — the one number on the screen would be
/// wrong on every row.
///
/// `pockets_view` supplies a live count of active pocket members plus a flat
/// `circle_name`, which [Pocket.fromJson] prefers over the nested embed.
///
/// The count respects RLS (the view is security_invoker), so it reflects what
/// the caller may see. For every role that has a pocket-list screen — Nazim,
/// Bazm IC, Circle IC — that is the correct number.
///
/// Copied from [PocketsNotifier].
@ProviderFor(PocketsNotifier)
final pocketsNotifierProvider =
    AutoDisposeAsyncNotifierProvider<PocketsNotifier, List<Pocket>>.internal(
  PocketsNotifier.new,
  name: r'pocketsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pocketsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PocketsNotifier = AutoDisposeAsyncNotifier<List<Pocket>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
