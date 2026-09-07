// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'halqa_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myHalqaHash() => r'5e6f9d6f44692f4d75990430df4f1e08976e1963';

/// The caller's own halqa, for headers and the handover screen.
///
/// Returns null for anyone who has none — a fresh registration, or a Nazim
/// between seats.
///
/// Copied from [myHalqa].
@ProviderFor(myHalqa)
final myHalqaProvider = AutoDisposeFutureProvider<Halqa?>.internal(
  myHalqa,
  name: r'myHalqaProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myHalqaHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyHalqaRef = AutoDisposeFutureProviderRef<Halqa?>;
String _$eligibleSuccessorsHash() =>
    r'09758f71db6d43c3c642d6d6b23c5cf5e116efa3';

/// Who this Nazim may hand his halqa to.
///
/// ⚠️ AN RPC, NOT A QUERY, AND THAT IS NOT A STYLE CHOICE. Half the answer is
/// invisible to a query: an unassigned Nazim has `halqa_id IS NULL`, and the
/// restrictive seal on `profiles` admits `can_see_halqa(halqa_id) OR id =
/// auth.uid()` — NULL satisfies neither. A `select()` here would return the
/// Rufqa half, look entirely healthy, and silently omit the very people the
/// design put on this list. See `eligible_successors()` in patch 159.
///
/// Copied from [eligibleSuccessors].
@ProviderFor(eligibleSuccessors)
final eligibleSuccessorsProvider =
    AutoDisposeFutureProvider<List<Successor>>.internal(
  eligibleSuccessors,
  name: r'eligibleSuccessorsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$eligibleSuccessorsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef EligibleSuccessorsRef = AutoDisposeFutureProviderRef<List<Successor>>;
String _$allHalqasHash() => r'757750cc1c65216dd41b8053699bf41bacee23d7';

/// Every halqa a caller may see.
///
/// ⚠️ ONLY EVER MORE THAN ONE ROW FOR SOMEBODY WHO HAS NO HALQA. `halqas_select`
/// is `can_see_halqa(id) OR my_halqa_id() IS NULL`, so a placed member gets his
/// own and a registering stranger gets the list to choose from. That is what
/// makes this both the registration picker and safe to call from anywhere.
///
/// Copied from [allHalqas].
@ProviderFor(allHalqas)
final allHalqasProvider = AutoDisposeFutureProvider<List<Halqa>>.internal(
  allHalqas,
  name: r'allHalqasProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$allHalqasHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AllHalqasRef = AutoDisposeFutureProviderRef<List<Halqa>>;
String _$halqaAdminHash() => r'c87282ba68f98cb9d1cf99024736d4ddfe1ced98';

/// Founding halqas and moving the seat.
///
/// Copied from [HalqaAdmin].
@ProviderFor(HalqaAdmin)
final halqaAdminProvider =
    AutoDisposeNotifierProvider<HalqaAdmin, void>.internal(
  HalqaAdmin.new,
  name: r'halqaAdminProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$halqaAdminHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$HalqaAdmin = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
