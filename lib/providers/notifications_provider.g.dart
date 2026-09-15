// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notifications_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$notificationHistoryHash() =>
    r'd4851fb6d77a928bc883b4b24559c80040534d64';

/// Everything this person has been sent, read or not — the inbox list.
///
/// ⚠️ SEPARATE FROM [UnreadNotifications], WHICH FEEDS THE BADGE. The badge
/// wants only what is outstanding and is kept live by a socket; the inbox
/// wants the history and is read when somebody opens it. Serving both from one
/// provider would mean either the badge counting read rows or the inbox
/// forgetting everything the moment it was read.
///
/// Watches the unread provider rather than opening a second subscription: one
/// socket already reports every insert and update on this user's rows, so this
/// re-runs when that does.
///
/// Copied from [notificationHistory].
@ProviderFor(notificationHistory)
final notificationHistoryProvider =
    AutoDisposeFutureProvider<List<AppNotification>>.internal(
  notificationHistory,
  name: r'notificationHistoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$notificationHistoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef NotificationHistoryRef
    = AutoDisposeFutureProviderRef<List<AppNotification>>;
String _$unreadBadgeCountHash() => r'de435c8551ad7ea9b8747e535109dbe7b5a4b92d';

/// How many unread there are in total, for the bell.
///
/// Copied from [unreadBadgeCount].
@ProviderFor(unreadBadgeCount)
final unreadBadgeCountProvider = AutoDisposeProvider<int>.internal(
  unreadBadgeCount,
  name: r'unreadBadgeCountProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$unreadBadgeCountHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef UnreadBadgeCountRef = AutoDisposeProviderRef<int>;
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
    r'7fbe8d067bbbbc5aa7b18bcce4cae8387d96d885';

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
