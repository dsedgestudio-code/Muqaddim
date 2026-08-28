// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'announcements_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$latestAnnouncementHash() =>
    r'5c8d354463ca90755ed0d0442bbbe014e1a25510';

/// The newest announcement, for the dashboard banner.
///
/// Copied from [latestAnnouncement].
@ProviderFor(latestAnnouncement)
final latestAnnouncementProvider =
    AutoDisposeFutureProvider<Announcement?>.internal(
  latestAnnouncement,
  name: r'latestAnnouncementProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$latestAnnouncementHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef LatestAnnouncementRef = AutoDisposeFutureProviderRef<Announcement?>;
String _$announcementsNotifierHash() =>
    r'61ec16d096a715b2a64ab75f69e48669643b25a2';

/// Announcements the caller is actually meant to see.
///
/// No client-side targeting filter is applied here, and that is deliberate:
/// `ann_select_targeted` resolves `target` / `target_id` in the database, so a
/// circle-scoped notice never reaches another circle and a 'roofka_only' one
/// never reaches a regular member. Filtering again in Dart would duplicate that
/// logic in a second place, where it would eventually drift.
///
/// Copied from [AnnouncementsNotifier].
@ProviderFor(AnnouncementsNotifier)
final announcementsNotifierProvider = AutoDisposeAsyncNotifierProvider<
    AnnouncementsNotifier, List<Announcement>>.internal(
  AnnouncementsNotifier.new,
  name: r'announcementsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$announcementsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$AnnouncementsNotifier = AutoDisposeAsyncNotifier<List<Announcement>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
