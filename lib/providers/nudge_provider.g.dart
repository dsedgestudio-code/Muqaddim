// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nudge_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myNudgesHash() => r'489dde2f8a1c36069f9596bf8e46691568913782';

/// Unread nudges addressed to the signed-in user.
///
/// ⚠️ NO CLIENT-SIDE AUDIENCE FILTER, DELIBERATELY. `nazim_nudges_select`
/// resolves all four scopes in the database — everyone sees `all`, Circle
/// In-Charges see `circle_incharges`, the Bazm In-Charge sees
/// `bazm_incharge`, and `specific` reaches only its `target_id`. Filtering
/// again here would put that rule in a second place where it can drift, and the
/// old `.eq('target_id', ...)` filter is exactly what happened when it did: it
/// silently excluded every group nudge ever sent.
///
/// "Unread" is `NOT (auth.uid() = ANY(read_by))`, expressed as a `not.cs`
/// filter on the array — there is no `is_read` boolean on this table.
///
/// Copied from [myNudges].
@ProviderFor(myNudges)
final myNudgesProvider = AutoDisposeFutureProvider<List<NudgeEntry>>.internal(
  myNudges,
  name: r'myNudgesProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myNudgesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyNudgesRef = AutoDisposeFutureProviderRef<List<NudgeEntry>>;
String _$nudgeAudienceCountHash() =>
    r'2cc5d5688f53fd718802b7ddae2b24f8efaf3a4d';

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

/// How many people this nudge would reach, excluding the sender.
///
/// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
/// In-Charge and nobody in the finance or library departments on the live
/// org today, so those nudges send successfully and notify zero people.
/// Counting server-side rather than here: the client cannot see the profiles
/// it would need to count, and `nudge_audience_count` returns a number and
/// never identities.
///
/// Copied from [nudgeAudienceCount].
@ProviderFor(nudgeAudienceCount)
const nudgeAudienceCountProvider = NudgeAudienceCountFamily();

/// How many people this nudge would reach, excluding the sender.
///
/// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
/// In-Charge and nobody in the finance or library departments on the live
/// org today, so those nudges send successfully and notify zero people.
/// Counting server-side rather than here: the client cannot see the profiles
/// it would need to count, and `nudge_audience_count` returns a number and
/// never identities.
///
/// Copied from [nudgeAudienceCount].
class NudgeAudienceCountFamily extends Family<AsyncValue<int?>> {
  /// How many people this nudge would reach, excluding the sender.
  ///
  /// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
  /// In-Charge and nobody in the finance or library departments on the live
  /// org today, so those nudges send successfully and notify zero people.
  /// Counting server-side rather than here: the client cannot see the profiles
  /// it would need to count, and `nudge_audience_count` returns a number and
  /// never identities.
  ///
  /// Copied from [nudgeAudienceCount].
  const NudgeAudienceCountFamily();

  /// How many people this nudge would reach, excluding the sender.
  ///
  /// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
  /// In-Charge and nobody in the finance or library departments on the live
  /// org today, so those nudges send successfully and notify zero people.
  /// Counting server-side rather than here: the client cannot see the profiles
  /// it would need to count, and `nudge_audience_count` returns a number and
  /// never identities.
  ///
  /// Copied from [nudgeAudienceCount].
  NudgeAudienceCountProvider call({
    required String scope,
    String? targetId,
  }) {
    return NudgeAudienceCountProvider(
      scope: scope,
      targetId: targetId,
    );
  }

  @override
  NudgeAudienceCountProvider getProviderOverride(
    covariant NudgeAudienceCountProvider provider,
  ) {
    return call(
      scope: provider.scope,
      targetId: provider.targetId,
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
  String? get name => r'nudgeAudienceCountProvider';
}

/// How many people this nudge would reach, excluding the sender.
///
/// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
/// In-Charge and nobody in the finance or library departments on the live
/// org today, so those nudges send successfully and notify zero people.
/// Counting server-side rather than here: the client cannot see the profiles
/// it would need to count, and `nudge_audience_count` returns a number and
/// never identities.
///
/// Copied from [nudgeAudienceCount].
class NudgeAudienceCountProvider extends AutoDisposeFutureProvider<int?> {
  /// How many people this nudge would reach, excluding the sender.
  ///
  /// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
  /// In-Charge and nobody in the finance or library departments on the live
  /// org today, so those nudges send successfully and notify zero people.
  /// Counting server-side rather than here: the client cannot see the profiles
  /// it would need to count, and `nudge_audience_count` returns a number and
  /// never identities.
  ///
  /// Copied from [nudgeAudienceCount].
  NudgeAudienceCountProvider({
    required String scope,
    String? targetId,
  }) : this._internal(
          (ref) => nudgeAudienceCount(
            ref as NudgeAudienceCountRef,
            scope: scope,
            targetId: targetId,
          ),
          from: nudgeAudienceCountProvider,
          name: r'nudgeAudienceCountProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$nudgeAudienceCountHash,
          dependencies: NudgeAudienceCountFamily._dependencies,
          allTransitiveDependencies:
              NudgeAudienceCountFamily._allTransitiveDependencies,
          scope: scope,
          targetId: targetId,
        );

  NudgeAudienceCountProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.scope,
    required this.targetId,
  }) : super.internal();

  final String scope;
  final String? targetId;

  @override
  Override overrideWith(
    FutureOr<int?> Function(NudgeAudienceCountRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: NudgeAudienceCountProvider._internal(
        (ref) => create(ref as NudgeAudienceCountRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        scope: scope,
        targetId: targetId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<int?> createElement() {
    return _NudgeAudienceCountProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is NudgeAudienceCountProvider &&
        other.scope == scope &&
        other.targetId == targetId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, scope.hashCode);
    hash = _SystemHash.combine(hash, targetId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin NudgeAudienceCountRef on AutoDisposeFutureProviderRef<int?> {
  /// The parameter `scope` of this provider.
  String get scope;

  /// The parameter `targetId` of this provider.
  String? get targetId;
}

class _NudgeAudienceCountProviderElement
    extends AutoDisposeFutureProviderElement<int?> with NudgeAudienceCountRef {
  _NudgeAudienceCountProviderElement(super.provider);

  @override
  String get scope => (origin as NudgeAudienceCountProvider).scope;
  @override
  String? get targetId => (origin as NudgeAudienceCountProvider).targetId;
}

String _$nudgeActionsHash() => r'85dcddcc792ef5ca176a3ec8adf9980d4ac36030';

/// See also [NudgeActions].
@ProviderFor(NudgeActions)
final nudgeActionsProvider =
    AutoDisposeNotifierProvider<NudgeActions, void>.internal(
  NudgeActions.new,
  name: r'nudgeActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$nudgeActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$NudgeActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
