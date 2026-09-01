// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$filteredMembersHash() => r'e520915e3090ea10345f5347e99b610ba8156936';

/// Members matching the query, by name or phone.
/// ⚠️ GATED BY ROLE, LIKE THE TWO BELOW. BUILD_18 item 28.
///
/// This and [filteredPrograms] were the only two of the four search providers
/// with no role check at all, while `filteredBooks` and `filteredDonations`
/// two functions down have always had one. RLS still decides which ROWS come
/// back — a Circle In-Charge sees their circle because `om_select_*` says so —
/// but an ordinary member has no reason to be handed a directory of the
/// organisation, and the gate belongs beside the two that already exist.
///
/// Copied from [filteredMembers].
@ProviderFor(filteredMembers)
final filteredMembersProvider = AutoDisposeProvider<List<OrgMember>>.internal(
  filteredMembers,
  name: r'filteredMembersProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$filteredMembersHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FilteredMembersRef = AutoDisposeProviderRef<List<OrgMember>>;
String _$filteredProgramsHash() => r'6781586462ef7572cbfd31bbf604c4b61fa42ea0';

/// Programs matching the query, by name or the person who logged it.
///
/// Copied from [filteredPrograms].
@ProviderFor(filteredPrograms)
final filteredProgramsProvider = AutoDisposeProvider<List<Program>>.internal(
  filteredPrograms,
  name: r'filteredProgramsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$filteredProgramsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FilteredProgramsRef = AutoDisposeProviderRef<List<Program>>;
String _$filteredBooksHash() => r'44532637bf6401fdb84fc4dae2066225a3ebe889';

/// Books matching the query, by title or author. Library Roufka and Nazim only.
///
/// BUILD_16 §1 scopes search by role, and the scoping is done by NOT WATCHING
/// what the caller may not read — a Circle In-Charge never subscribes to the
/// catalogue, so there is nothing to leak even before RLS is asked.
///
/// Copied from [filteredBooks].
@ProviderFor(filteredBooks)
final filteredBooksProvider = AutoDisposeProvider<List<Book>>.internal(
  filteredBooks,
  name: r'filteredBooksProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$filteredBooksHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FilteredBooksRef = AutoDisposeProviderRef<List<Book>>;
String _$filteredDonationsHash() => r'82a1e7c445c9b50815dda7e3dde1ba973a3e20c2';

/// Fund donors matching the query. Finance Roufka and Nazim only.
///
/// Scoped to the CURRENT MONTH, which is what `fundForMonth` loads. The
/// collection tables are ledgers — searching every donation ever made would be
/// an unbounded query, and the answer people actually want is "did this month's
/// payment come in".
///
/// Copied from [filteredDonations].
@ProviderFor(filteredDonations)
final filteredDonationsProvider = AutoDisposeProvider<List<FundEntry>>.internal(
  filteredDonations,
  name: r'filteredDonationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$filteredDonationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FilteredDonationsRef = AutoDisposeProviderRef<List<FundEntry>>;
String _$searchNotifierHash() => r'668188ebcf843de29f71ee82c1553441f193b2e6';

/// The current search query. Filtering happens in Dart over the already-loaded
/// list, so results stay correct offline and cost no round trip.
///
/// Copied from [SearchNotifier].
@ProviderFor(SearchNotifier)
final searchNotifierProvider =
    AutoDisposeNotifierProvider<SearchNotifier, String>.internal(
  SearchNotifier.new,
  name: r'searchNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$searchNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$SearchNotifier = AutoDisposeNotifier<String>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
