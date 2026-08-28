// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'promotions_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$promotionRequestsHash() => r'c65daf5899079778c905ccb471956f9b12f3109e';

/// Pending promotion requests.
///
/// No filter by circle and none is needed: `ptc_select` returns everything to
/// the Bazm In-Charge (they proposed it all) and only `to_circle_id =
/// my_circle_id()` to a Circle In-Charge. Filtering again in Dart would put
/// that rule in a second place where it can drift.
///
/// Copied from [promotionRequests].
@ProviderFor(promotionRequests)
final promotionRequestsProvider =
    AutoDisposeFutureProvider<List<PromotionRequest>>.internal(
  promotionRequests,
  name: r'promotionRequestsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$promotionRequestsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PromotionRequestsRef
    = AutoDisposeFutureProviderRef<List<PromotionRequest>>;
String _$promotionActionsHash() => r'c8d870b557f104cf36a60e129af624932a7f0741';

/// See also [PromotionActions].
@ProviderFor(PromotionActions)
final promotionActionsProvider =
    AutoDisposeNotifierProvider<PromotionActions, void>.internal(
  PromotionActions.new,
  name: r'promotionActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$promotionActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PromotionActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
