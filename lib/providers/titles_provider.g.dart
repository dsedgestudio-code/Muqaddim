// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'titles_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$ceremonialTitlesHash() => r'f7ecc980c4a3821ae2681e94b13b0325795fdeef';

/// Ceremonial titles and who holds them.
///
/// Titles are DISPLAY ONLY — holding one grants nothing (see [CeremonialTitle]).
/// Authority comes from `role` and the In-Charge flags, never from here.
///
/// ⚠️ These two tables were unreachable until `99a_build08_gaps.sql`. They had
/// RLS enabled with zero policies, which in PostgreSQL is deny-all rather than
/// allow-all, so every query returned an empty list with no error. Run that
/// patch or nothing below works — silently.
/// The title vocabulary. Readable by every signed-in user; only Nazim edits it.
///
/// Copied from [ceremonialTitles].
@ProviderFor(ceremonialTitles)
final ceremonialTitlesProvider =
    AutoDisposeFutureProvider<List<CeremonialTitle>>.internal(
  ceremonialTitles,
  name: r'ceremonialTitlesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$ceremonialTitlesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CeremonialTitlesRef
    = AutoDisposeFutureProviderRef<List<CeremonialTitle>>;
String _$memberTitlesHash() => r'da50164ea79aadc851b306d003cb37d653b4d48b';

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

/// Titles held by one org member.
///
/// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
/// unlike `member_engagement` this one PostgREST can embed directly.
///
/// Copied from [memberTitles].
@ProviderFor(memberTitles)
const memberTitlesProvider = MemberTitlesFamily();

/// Titles held by one org member.
///
/// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
/// unlike `member_engagement` this one PostgREST can embed directly.
///
/// Copied from [memberTitles].
class MemberTitlesFamily extends Family<AsyncValue<List<CeremonialTitle>>> {
  /// Titles held by one org member.
  ///
  /// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
  /// unlike `member_engagement` this one PostgREST can embed directly.
  ///
  /// Copied from [memberTitles].
  const MemberTitlesFamily();

  /// Titles held by one org member.
  ///
  /// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
  /// unlike `member_engagement` this one PostgREST can embed directly.
  ///
  /// Copied from [memberTitles].
  MemberTitlesProvider call(
    String orgMemberId,
  ) {
    return MemberTitlesProvider(
      orgMemberId,
    );
  }

  @override
  MemberTitlesProvider getProviderOverride(
    covariant MemberTitlesProvider provider,
  ) {
    return call(
      provider.orgMemberId,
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
  String? get name => r'memberTitlesProvider';
}

/// Titles held by one org member.
///
/// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
/// unlike `member_engagement` this one PostgREST can embed directly.
///
/// Copied from [memberTitles].
class MemberTitlesProvider
    extends AutoDisposeFutureProvider<List<CeremonialTitle>> {
  /// Titles held by one org member.
  ///
  /// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
  /// unlike `member_engagement` this one PostgREST can embed directly.
  ///
  /// Copied from [memberTitles].
  MemberTitlesProvider(
    String orgMemberId,
  ) : this._internal(
          (ref) => memberTitles(
            ref as MemberTitlesRef,
            orgMemberId,
          ),
          from: memberTitlesProvider,
          name: r'memberTitlesProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$memberTitlesHash,
          dependencies: MemberTitlesFamily._dependencies,
          allTransitiveDependencies:
              MemberTitlesFamily._allTransitiveDependencies,
          orgMemberId: orgMemberId,
        );

  MemberTitlesProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.orgMemberId,
  }) : super.internal();

  final String orgMemberId;

  @override
  Override overrideWith(
    FutureOr<List<CeremonialTitle>> Function(MemberTitlesRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: MemberTitlesProvider._internal(
        (ref) => create(ref as MemberTitlesRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        orgMemberId: orgMemberId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<CeremonialTitle>> createElement() {
    return _MemberTitlesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is MemberTitlesProvider && other.orgMemberId == orgMemberId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, orgMemberId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin MemberTitlesRef on AutoDisposeFutureProviderRef<List<CeremonialTitle>> {
  /// The parameter `orgMemberId` of this provider.
  String get orgMemberId;
}

class _MemberTitlesProviderElement
    extends AutoDisposeFutureProviderElement<List<CeremonialTitle>>
    with MemberTitlesRef {
  _MemberTitlesProviderElement(super.provider);

  @override
  String get orgMemberId => (origin as MemberTitlesProvider).orgMemberId;
}

String _$titleActionsHash() => r'7102b85c98cf3ec8d2bebe5cc1e335e7f11540c5';

/// See also [TitleActions].
@ProviderFor(TitleActions)
final titleActionsProvider =
    AutoDisposeNotifierProvider<TitleActions, void>.internal(
  TitleActions.new,
  name: r'titleActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$titleActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$TitleActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
