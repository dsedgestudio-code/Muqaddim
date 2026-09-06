// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'year_in_review_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myYearInReviewHash() => r'075b0c4685049c55aa1498ff52998d4d41f96006';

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

/// The signed-in member's own year.
///
/// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
/// reads `auth.uid()` and takes only a year, so there is nothing to pass and
/// no way to ask for somebody else's. See patch 149 — the privacy is in the
/// signature rather than in a policy this provider has to remember.
///
/// Null when the caller has no profile row, which is the shape a signed-out or
/// half-registered session takes.
///
/// Copied from [myYearInReview].
@ProviderFor(myYearInReview)
const myYearInReviewProvider = MyYearInReviewFamily();

/// The signed-in member's own year.
///
/// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
/// reads `auth.uid()` and takes only a year, so there is nothing to pass and
/// no way to ask for somebody else's. See patch 149 — the privacy is in the
/// signature rather than in a policy this provider has to remember.
///
/// Null when the caller has no profile row, which is the shape a signed-out or
/// half-registered session takes.
///
/// Copied from [myYearInReview].
class MyYearInReviewFamily extends Family<AsyncValue<YearInReview?>> {
  /// The signed-in member's own year.
  ///
  /// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
  /// reads `auth.uid()` and takes only a year, so there is nothing to pass and
  /// no way to ask for somebody else's. See patch 149 — the privacy is in the
  /// signature rather than in a policy this provider has to remember.
  ///
  /// Null when the caller has no profile row, which is the shape a signed-out or
  /// half-registered session takes.
  ///
  /// Copied from [myYearInReview].
  const MyYearInReviewFamily();

  /// The signed-in member's own year.
  ///
  /// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
  /// reads `auth.uid()` and takes only a year, so there is nothing to pass and
  /// no way to ask for somebody else's. See patch 149 — the privacy is in the
  /// signature rather than in a policy this provider has to remember.
  ///
  /// Null when the caller has no profile row, which is the shape a signed-out or
  /// half-registered session takes.
  ///
  /// Copied from [myYearInReview].
  MyYearInReviewProvider call(
    int year,
  ) {
    return MyYearInReviewProvider(
      year,
    );
  }

  @override
  MyYearInReviewProvider getProviderOverride(
    covariant MyYearInReviewProvider provider,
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
  String? get name => r'myYearInReviewProvider';
}

/// The signed-in member's own year.
///
/// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
/// reads `auth.uid()` and takes only a year, so there is nothing to pass and
/// no way to ask for somebody else's. See patch 149 — the privacy is in the
/// signature rather than in a policy this provider has to remember.
///
/// Null when the caller has no profile row, which is the shape a signed-out or
/// half-registered session takes.
///
/// Copied from [myYearInReview].
class MyYearInReviewProvider extends AutoDisposeFutureProvider<YearInReview?> {
  /// The signed-in member's own year.
  ///
  /// ⚠️ NO PROFILE ARGUMENT, AND THAT IS NOT AN OVERSIGHT. `my_year_in_review()`
  /// reads `auth.uid()` and takes only a year, so there is nothing to pass and
  /// no way to ask for somebody else's. See patch 149 — the privacy is in the
  /// signature rather than in a policy this provider has to remember.
  ///
  /// Null when the caller has no profile row, which is the shape a signed-out or
  /// half-registered session takes.
  ///
  /// Copied from [myYearInReview].
  MyYearInReviewProvider(
    int year,
  ) : this._internal(
          (ref) => myYearInReview(
            ref as MyYearInReviewRef,
            year,
          ),
          from: myYearInReviewProvider,
          name: r'myYearInReviewProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$myYearInReviewHash,
          dependencies: MyYearInReviewFamily._dependencies,
          allTransitiveDependencies:
              MyYearInReviewFamily._allTransitiveDependencies,
          year: year,
        );

  MyYearInReviewProvider._internal(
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
    FutureOr<YearInReview?> Function(MyYearInReviewRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MyYearInReviewProvider._internal(
        (ref) => create(ref as MyYearInReviewRef),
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
  AutoDisposeFutureProviderElement<YearInReview?> createElement() {
    return _MyYearInReviewProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MyYearInReviewProvider && other.year == year;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MyYearInReviewRef on AutoDisposeFutureProviderRef<YearInReview?> {
  /// The parameter `year` of this provider.
  int get year;
}

class _MyYearInReviewProviderElement
    extends AutoDisposeFutureProviderElement<YearInReview?>
    with MyYearInReviewRef {
  _MyYearInReviewProviderElement(super.provider);

  @override
  int get year => (origin as MyYearInReviewProvider).year;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
