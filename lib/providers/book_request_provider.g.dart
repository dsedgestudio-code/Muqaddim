// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_request_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myBookRequestsHash() => r'c656317f89c927e03036be0c9ad8ce6204aeaa41';

/// What THIS person has asked for. Every role has this, guests included.
///
/// Copied from [myBookRequests].
@ProviderFor(myBookRequests)
final myBookRequestsProvider =
    AutoDisposeFutureProvider<List<BookRequest>>.internal(
  myBookRequests,
  name: r'myBookRequestsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myBookRequestsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyBookRequestsRef = AutoDisposeFutureProviderRef<List<BookRequest>>;
String _$pendingBookRequestsHash() =>
    r'255fb2b7b4846b750984db99930bfbd7a42e6637';

/// The librarian's queue — everything still waiting on a decision.
///
/// Pending only, and therefore self-bounding: a queue that also listed every
/// answered request would grow forever and bury the two rows that need work.
/// Answered requests stay in the table as evidence, and a reader sees their
/// own outcome on their own list.
///
/// Copied from [pendingBookRequests].
@ProviderFor(pendingBookRequests)
final pendingBookRequestsProvider =
    AutoDisposeFutureProvider<List<BookRequest>>.internal(
  pendingBookRequests,
  name: r'pendingBookRequestsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pendingBookRequestsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PendingBookRequestsRef
    = AutoDisposeFutureProviderRef<List<BookRequest>>;
String _$bookRequestActionsHash() =>
    r'7c773b228ff3ab956e8ffcface413f97e49febd7';

/// See also [BookRequestActions].
@ProviderFor(BookRequestActions)
final bookRequestActionsProvider =
    AutoDisposeNotifierProvider<BookRequestActions, void>.internal(
  BookRequestActions.new,
  name: r'bookRequestActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$bookRequestActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$BookRequestActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
