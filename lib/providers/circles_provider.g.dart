// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'circles_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$archivedCirclesHash() => r'ce970b957cc02f550f1b383692595ff4717d149c';

/// Retired circles, newest name order. The Nazim's screen shows these below the
/// live ones so a retirement can be undone; nothing else reads this.
///
/// Copied from [archivedCircles].
@ProviderFor(archivedCircles)
final archivedCirclesProvider =
    AutoDisposeFutureProvider<List<Circle>>.internal(
  archivedCircles,
  name: r'archivedCirclesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$archivedCirclesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ArchivedCirclesRef = AutoDisposeFutureProviderRef<List<Circle>>;
String _$circleByIdHash() => r'496004019449ef31794ae82eaa96858b9ee74ab3';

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

/// One circle by id, for detail screens.
///
/// Copied from [circleById].
@ProviderFor(circleById)
const circleByIdProvider = CircleByIdFamily();

/// One circle by id, for detail screens.
///
/// Copied from [circleById].
class CircleByIdFamily extends Family<AsyncValue<Circle?>> {
  /// One circle by id, for detail screens.
  ///
  /// Copied from [circleById].
  const CircleByIdFamily();

  /// One circle by id, for detail screens.
  ///
  /// Copied from [circleById].
  CircleByIdProvider call(
    String? circleId,
  ) {
    return CircleByIdProvider(
      circleId,
    );
  }

  @override
  CircleByIdProvider getProviderOverride(
    covariant CircleByIdProvider provider,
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
  String? get name => r'circleByIdProvider';
}

/// One circle by id, for detail screens.
///
/// Copied from [circleById].
class CircleByIdProvider extends AutoDisposeFutureProvider<Circle?> {
  /// One circle by id, for detail screens.
  ///
  /// Copied from [circleById].
  CircleByIdProvider(
    String? circleId,
  ) : this._internal(
          (ref) => circleById(
            ref as CircleByIdRef,
            circleId,
          ),
          from: circleByIdProvider,
          name: r'circleByIdProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$circleByIdHash,
          dependencies: CircleByIdFamily._dependencies,
          allTransitiveDependencies:
              CircleByIdFamily._allTransitiveDependencies,
          circleId: circleId,
        );

  CircleByIdProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.circleId,
  }) : super.internal();

  final String? circleId;

  @override
  Override overrideWith(
    FutureOr<Circle?> Function(CircleByIdRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CircleByIdProvider._internal(
        (ref) => create(ref as CircleByIdRef),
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
  AutoDisposeFutureProviderElement<Circle?> createElement() {
    return _CircleByIdProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CircleByIdProvider && other.circleId == circleId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin CircleByIdRef on AutoDisposeFutureProviderRef<Circle?> {
  /// The parameter `circleId` of this provider.
  String? get circleId;
}

class _CircleByIdProviderElement
    extends AutoDisposeFutureProviderElement<Circle?> with CircleByIdRef {
  _CircleByIdProviderElement(super.provider);

  @override
  String? get circleId => (origin as CircleByIdProvider).circleId;
}

String _$circlesNotifierHash() => r'3159d8d3400195d1e56e3e707dfec95296848d63';

/// Circles in use. Readable by every authenticated user — the join flow needs
/// the list before a member belongs anywhere. Only Nazim may write.
///
/// ACTIVE ONLY. Every consumer of this list is a picker or a dashboard, and a
/// retired circle must not be selectable — someone would register into it.
/// [archivedCircles] is the other half, for the Nazim's management screen.
///
/// Copied from [CirclesNotifier].
@ProviderFor(CirclesNotifier)
final circlesNotifierProvider =
    AutoDisposeAsyncNotifierProvider<CirclesNotifier, List<Circle>>.internal(
  CirclesNotifier.new,
  name: r'circlesNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circlesNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$CirclesNotifier = AutoDisposeAsyncNotifier<List<Circle>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
