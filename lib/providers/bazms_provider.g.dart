// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bazms_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$bazmByIdHash() => r'4b83ac255b77cc5e4df3af9a1e1a8eb1ee9dc6ba';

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

/// One Bazm by id, for detail screens and for resolving an In-Charge's own.
///
/// Copied from [bazmById].
@ProviderFor(bazmById)
const bazmByIdProvider = BazmByIdFamily();

/// One Bazm by id, for detail screens and for resolving an In-Charge's own.
///
/// Copied from [bazmById].
class BazmByIdFamily extends Family<AsyncValue<Bazm?>> {
  /// One Bazm by id, for detail screens and for resolving an In-Charge's own.
  ///
  /// Copied from [bazmById].
  const BazmByIdFamily();

  /// One Bazm by id, for detail screens and for resolving an In-Charge's own.
  ///
  /// Copied from [bazmById].
  BazmByIdProvider call(
    String? bazmId,
  ) {
    return BazmByIdProvider(
      bazmId,
    );
  }

  @override
  BazmByIdProvider getProviderOverride(
    covariant BazmByIdProvider provider,
  ) {
    return call(
      provider.bazmId,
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
  String? get name => r'bazmByIdProvider';
}

/// One Bazm by id, for detail screens and for resolving an In-Charge's own.
///
/// Copied from [bazmById].
class BazmByIdProvider extends AutoDisposeFutureProvider<Bazm?> {
  /// One Bazm by id, for detail screens and for resolving an In-Charge's own.
  ///
  /// Copied from [bazmById].
  BazmByIdProvider(
    String? bazmId,
  ) : this._internal(
          (ref) => bazmById(
            ref as BazmByIdRef,
            bazmId,
          ),
          from: bazmByIdProvider,
          name: r'bazmByIdProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$bazmByIdHash,
          dependencies: BazmByIdFamily._dependencies,
          allTransitiveDependencies: BazmByIdFamily._allTransitiveDependencies,
          bazmId: bazmId,
        );

  BazmByIdProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.bazmId,
  }) : super.internal();

  final String? bazmId;

  @override
  Override overrideWith(
    FutureOr<Bazm?> Function(BazmByIdRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: BazmByIdProvider._internal(
        (ref) => create(ref as BazmByIdRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        bazmId: bazmId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Bazm?> createElement() {
    return _BazmByIdProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is BazmByIdProvider && other.bazmId == bazmId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, bazmId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin BazmByIdRef on AutoDisposeFutureProviderRef<Bazm?> {
  /// The parameter `bazmId` of this provider.
  String? get bazmId;
}

class _BazmByIdProviderElement extends AutoDisposeFutureProviderElement<Bazm?>
    with BazmByIdRef {
  _BazmByIdProviderElement(super.provider);

  @override
  String? get bazmId => (origin as BazmByIdProvider).bazmId;
}

String _$bazmCountHash() => r'6388a813c69e881063af8244b6ebb17061df92df';

/// How many Bazms exist — the number the leaderboard's Bazm board is gated on.
///
/// ⚠️ THE BAZM BOARD APPEARS ONLY AT TWO OR MORE. The owner's rule, and it is
/// the right one: ranking a single Bazm against nothing is not a standing, it
/// is a label. The pockets board INSIDE a Bazm is unaffected and always shows —
/// that ranking has always been meaningful.
///
/// Copied from [bazmCount].
@ProviderFor(bazmCount)
final bazmCountProvider = AutoDisposeFutureProvider<int>.internal(
  bazmCount,
  name: r'bazmCountProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$bazmCountHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef BazmCountRef = AutoDisposeFutureProviderRef<int>;
String _$bazmsNotifierHash() => r'c8127a80e35156340589d75ed3a7cfefa78a5f30';

/// The Bazms, active only.
///
/// ACTIVE ONLY, for the same reason `circlesNotifier` is: every consumer is a
/// picker or a dashboard, and a retired Bazm must not be selectable — somebody
/// would appoint an In-Charge into it or move a pocket under it.
///
/// Read is open to any signed-in person (`bazms_select_all`), so this needs no
/// role guard. What a Bazm PRESIDES OVER is governed by the policies on those
/// tables, not by hiding its name.
///
/// Copied from [BazmsNotifier].
@ProviderFor(BazmsNotifier)
final bazmsNotifierProvider =
    AutoDisposeAsyncNotifierProvider<BazmsNotifier, List<Bazm>>.internal(
  BazmsNotifier.new,
  name: r'bazmsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$bazmsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$BazmsNotifier = AutoDisposeAsyncNotifier<List<Bazm>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
