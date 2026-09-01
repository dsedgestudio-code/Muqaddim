// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'zakat_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$zakatForYearHash() => r'8a362a99eb600ecd938598d43bc6f644c9c50d92';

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

/// Zakat for one year, both directions.
///
/// Copied from [zakatForYear].
@ProviderFor(zakatForYear)
const zakatForYearProvider = ZakatForYearFamily();

/// Zakat for one year, both directions.
///
/// Copied from [zakatForYear].
class ZakatForYearFamily extends Family<AsyncValue<List<ZakatEntry>>> {
  /// Zakat for one year, both directions.
  ///
  /// Copied from [zakatForYear].
  const ZakatForYearFamily();

  /// Zakat for one year, both directions.
  ///
  /// Copied from [zakatForYear].
  ZakatForYearProvider call(
    int year,
  ) {
    return ZakatForYearProvider(
      year,
    );
  }

  @override
  ZakatForYearProvider getProviderOverride(
    covariant ZakatForYearProvider provider,
  ) {
    return call(
      provider.year,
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
  String? get name => r'zakatForYearProvider';
}

/// Zakat for one year, both directions.
///
/// Copied from [zakatForYear].
class ZakatForYearProvider extends AutoDisposeFutureProvider<List<ZakatEntry>> {
  /// Zakat for one year, both directions.
  ///
  /// Copied from [zakatForYear].
  ZakatForYearProvider(
    int year,
  ) : this._internal(
          (ref) => zakatForYear(
            ref as ZakatForYearRef,
            year,
          ),
          from: zakatForYearProvider,
          name: r'zakatForYearProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$zakatForYearHash,
          dependencies: ZakatForYearFamily._dependencies,
          allTransitiveDependencies:
              ZakatForYearFamily._allTransitiveDependencies,
          year: year,
        );

  ZakatForYearProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.year,
  }) : super.internal();

  final int year;

  @override
  Override overrideWith(
    FutureOr<List<ZakatEntry>> Function(ZakatForYearRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ZakatForYearProvider._internal(
        (ref) => create(ref as ZakatForYearRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        year: year,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<ZakatEntry>> createElement() {
    return _ZakatForYearProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ZakatForYearProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ZakatForYearRef on AutoDisposeFutureProviderRef<List<ZakatEntry>> {
  /// The parameter `year` of this provider.
  int get year;
}

class _ZakatForYearProviderElement
    extends AutoDisposeFutureProviderElement<List<ZakatEntry>>
    with ZakatForYearRef {
  _ZakatForYearProviderElement(super.provider);

  @override
  int get year => (origin as ZakatForYearProvider).year;
}

String _$zakatBalanceHash() => r'ddfd324560a28127f286590ca74e26c6e8156e4b';

/// See also [zakatBalance].
@ProviderFor(zakatBalance)
const zakatBalanceProvider = ZakatBalanceFamily();

/// See also [zakatBalance].
class ZakatBalanceFamily extends Family<AsyncValue<ZakatBalance>> {
  /// See also [zakatBalance].
  const ZakatBalanceFamily();

  /// See also [zakatBalance].
  ZakatBalanceProvider call(
    int year,
  ) {
    return ZakatBalanceProvider(
      year,
    );
  }

  @override
  ZakatBalanceProvider getProviderOverride(
    covariant ZakatBalanceProvider provider,
  ) {
    return call(
      provider.year,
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
  String? get name => r'zakatBalanceProvider';
}

/// See also [zakatBalance].
class ZakatBalanceProvider extends AutoDisposeFutureProvider<ZakatBalance> {
  /// See also [zakatBalance].
  ZakatBalanceProvider(
    int year,
  ) : this._internal(
          (ref) => zakatBalance(
            ref as ZakatBalanceRef,
            year,
          ),
          from: zakatBalanceProvider,
          name: r'zakatBalanceProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$zakatBalanceHash,
          dependencies: ZakatBalanceFamily._dependencies,
          allTransitiveDependencies:
              ZakatBalanceFamily._allTransitiveDependencies,
          year: year,
        );

  ZakatBalanceProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.year,
  }) : super.internal();

  final int year;

  @override
  Override overrideWith(
    FutureOr<ZakatBalance> Function(ZakatBalanceRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ZakatBalanceProvider._internal(
        (ref) => create(ref as ZakatBalanceRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        year: year,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<ZakatBalance> createElement() {
    return _ZakatBalanceProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ZakatBalanceProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ZakatBalanceRef on AutoDisposeFutureProviderRef<ZakatBalance> {
  /// The parameter `year` of this provider.
  int get year;
}

class _ZakatBalanceProviderElement
    extends AutoDisposeFutureProviderElement<ZakatBalance>
    with ZakatBalanceRef {
  _ZakatBalanceProviderElement(super.provider);

  @override
  int get year => (origin as ZakatBalanceProvider).year;
}

String _$zakatBalanceAllTimeHash() =>
    r'ff0a72264a4cf9740ac7a46d980fb0c36ec29753';

/// Zakat received and sent on since the branch started keeping records.
///
/// The statement's "still to send" line is this, not the year's — an obligation
/// does not reset in January. See [ZakatRepository.fetchZakatTotalsAllTime] for
/// why it is paged.
///
/// Copied from [zakatBalanceAllTime].
@ProviderFor(zakatBalanceAllTime)
final zakatBalanceAllTimeProvider =
    AutoDisposeFutureProvider<ZakatBalance>.internal(
  zakatBalanceAllTime,
  name: r'zakatBalanceAllTimeProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$zakatBalanceAllTimeHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ZakatBalanceAllTimeRef = AutoDisposeFutureProviderRef<ZakatBalance>;
String _$markazSubmissionsHash() => r'9e74da1efb93a999b7eeb4b90e63dc62d27ac4c9';

/// Every Markaz submission ever made, newest first.
///
/// Not filtered by year. "Permanent, never deleted. One tap proof of any
/// submission" — the whole value is that the history is complete, so the screen
/// loads it complete and groups by year for reading.
///
/// Copied from [markazSubmissions].
@ProviderFor(markazSubmissions)
final markazSubmissionsProvider =
    AutoDisposeFutureProvider<List<MarkazEntry>>.internal(
  markazSubmissions,
  name: r'markazSubmissionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$markazSubmissionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MarkazSubmissionsRef = AutoDisposeFutureProviderRef<List<MarkazEntry>>;
String _$zakatActionsHash() => r'7b07e1a0d4eb2b37a3ddf45a8e6a14c17eb07f0a';

/// See also [ZakatActions].
@ProviderFor(ZakatActions)
final zakatActionsProvider =
    AutoDisposeNotifierProvider<ZakatActions, void>.internal(
  ZakatActions.new,
  name: r'zakatActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$zakatActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ZakatActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
