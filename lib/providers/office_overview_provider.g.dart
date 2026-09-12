// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'office_overview_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myOfficeOverviewHash() => r'7693f4ec146947c1a97caab5a6117b7936d1a132';

/// The office the signed-in person holds, for the orientation shown once when
/// they are given it.
///
/// ⚠️ NO ARGUMENT, AND THAT IS THE PRIVACY. `my_office_overview()` reads
/// `auth.uid()` and takes nothing, so there is no id to pass and no way to ask
/// for another person's office. Same shape as `my_year_in_review()` — see
/// patch 177, which also explains why the RPC is `SECURITY INVOKER`: it can
/// show nothing its caller could not already read, so it can never widen the
/// halqa seal.
///
/// Null when the caller holds no office at all — a plain member, a guest, or a
/// half-registered session. That is a legitimate answer, not an error, and the
/// gate treats it as "nothing to show".
///
/// Copied from [myOfficeOverview].
@ProviderFor(myOfficeOverview)
final myOfficeOverviewProvider =
    AutoDisposeFutureProvider<OfficeOverview?>.internal(
  myOfficeOverview,
  name: r'myOfficeOverviewProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myOfficeOverviewHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyOfficeOverviewRef = AutoDisposeFutureProviderRef<OfficeOverview?>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
