// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notifications_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$rudadBadgeCountHash() => r'e04df48ddbf4816c1fa8f40f2d3129704c837b4b';

/// How many unread Rudad notifications there are, for the tab badge.
///
/// Copied from [rudadBadgeCount].
@ProviderFor(rudadBadgeCount)
final rudadBadgeCountProvider = AutoDisposeProvider<int>.internal(
  rudadBadgeCount,
  name: r'rudadBadgeCountProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$rudadBadgeCountHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef RudadBadgeCountRef = AutoDisposeProviderRef<int>;
String _$unreadNotificationsHash() =>
    r'5740043aa12ac74efab9f68a487a195845b76cce';

/// Unread notifications for the signed-in user, kept live.
///
/// Seeded by a fetch, then maintained by a Realtime subscription so the badge
/// changes the moment a report is filed rather than on the next screen the user
/// happens to open.
///
/// RLS narrows the stream: `notif_select_own` restricts rows to
/// `user_id = auth.uid()`, and Realtime honours it — so this subscription
/// receives only its own notifications, never the whole table.
///
/// Copied from [UnreadNotifications].
@ProviderFor(UnreadNotifications)
final unreadNotificationsProvider = AutoDisposeAsyncNotifierProvider<
    UnreadNotifications, List<AppNotification>>.internal(
  UnreadNotifications.new,
  name: r'unreadNotificationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$unreadNotificationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$UnreadNotifications = AutoDisposeAsyncNotifier<List<AppNotification>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
