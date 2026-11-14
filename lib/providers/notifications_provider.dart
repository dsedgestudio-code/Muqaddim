import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_service.dart';
import 'auth_provider.dart';

part 'notifications_provider.g.dart';

/// In-app notifications, delivered over Supabase Realtime.
///
/// There is no Firebase in this project — push is Realtime, and this table IS
/// the notification. A row appears, the subscription fires, the badge lights
/// up. Nothing polls.
///
/// Rows are written server-side only: the submit trigger in 99g routes a filed
/// pocket report to the Bazm In-Charge and a circle or Bazm report to the
/// Nazim, and `remind_missing_rudad()` nudges anyone who has not filed. There
/// is no client INSERT path at all — a client that could write here could forge
/// a message from the Nazim.

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final Map<String, dynamic>? data;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    this.data,
    required this.createdAt,
  });

  /// Anything the Rudad tab is responsible for showing.
  bool get isRudad => type.startsWith('rudad');

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        type: json['type'] as String,
        isRead: (json['is_read'] as bool?) ?? false,
        data: (json['data'] as Map?)?.cast<String, dynamic>(),
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

/// Unread notifications for the signed-in user, kept live.
///
/// Seeded by a fetch, then maintained by a Realtime subscription so the badge
/// changes the moment a report is filed rather than on the next screen the user
/// happens to open.
///
/// RLS narrows the stream: `notif_select_own` restricts rows to
/// `user_id = auth.uid()`, and Realtime honours it — so this subscription
/// receives only its own notifications, never the whole table.
@riverpod
class UnreadNotifications extends _$UnreadNotifications {
  RealtimeChannel? _channel;

  @override
  Future<List<AppNotification>> build() async {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return const [];

    _subscribe(profile.id);
    // The channel outlives a rebuild but not the provider; without this an
    // account switch would leave the previous user's subscription open.
    ref.onDispose(_unsubscribe);

    final data = await supabase
        .from('in_app_notifications')
        .select('*')
        .eq('user_id', profile.id)
        .eq('is_read', false)
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Which user the live channel is currently bound to.
  ///
  /// ⚠️ THE CHANNEL MUST SURVIVE A REBUILD. Its callback calls
  /// `invalidateSelf()`, which re-runs `build()`, which used to call
  /// `_subscribe` again unconditionally — so **every arriving notification tore
  /// the socket down and built a new one**, and anything that arrived during
  /// the gap was lost. The channel only needs replacing when the PERSON
  /// changes, which is what this tracks.
  String? _subscribedFor;

  void _subscribe(String userId) {
    if (_channel != null && _subscribedFor == userId) return;
    _unsubscribe();
    _subscribedFor = userId;

    _channel = supabase
        .channel('notifications:$userId')
        .onPostgresChanges(
          // INSERT for new arrivals, UPDATE because marking one read has to
          // clear the badge on this device too, not only the one that read it.
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'in_app_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => ref.invalidateSelf(),
        )
        .subscribe();
  }

  void _unsubscribe() {
    final c = _channel;
    _channel = null;
    _subscribedFor = null;
    if (c != null) supabase.removeChannel(c);
  }

  /// Mark one read, which is what opening it in the inbox does.
  Future<void> markRead(String id) async {
    await supabase
        .from('in_app_notifications')
        .update({'is_read': true}).eq('id', id);
    ref.invalidateSelf();
    ref.invalidate(notificationHistoryProvider);
  }

  /// Delete a single notification (dismiss).
  Future<void> deleteNotification(String id) async {
    final me = ref.read(currentProfileProvider).valueOrNull;
    if (me == null) return;
    await supabase
        .from('in_app_notifications')
        .delete()
        .eq('id', id)
        .eq('user_id', me.id);
    ref.invalidateSelf();
    ref.invalidate(notificationHistoryProvider);
  }

  /// Delete all read notifications.
  Future<void> clearRead() async {
    final me = ref.read(currentProfileProvider).valueOrNull;
    if (me == null) return;
    await supabase
        .from('in_app_notifications')
        .delete()
        .eq('user_id', me.id)
        .eq('is_read', true);
    ref.invalidateSelf();
    ref.invalidate(notificationHistoryProvider);
  }

  /// Clear all notifications (both read and unread).
  Future<void> clearAll() async {
    final me = ref.read(currentProfileProvider).valueOrNull;
    if (me == null) return;
    await supabase
        .from('in_app_notifications')
        .delete()
        .eq('user_id', me.id);
    ref.invalidateSelf();
    ref.invalidate(notificationHistoryProvider);
  }

  /// Clear the lot.
  ///
  /// ⚠️ SCOPED TO THIS USER EXPLICITLY, THOUGH RLS WOULD DO IT ANYWAY.
  /// `notif_update_own` already restricts the statement to `auth.uid()`, so
  /// the filter is redundant against the policy — and it is here because an
  /// UPDATE with no WHERE is one policy change away from clearing everybody's
  /// notifications, and nothing would report that it had.
  Future<void> markAllRead() async {
    final me = ref.read(currentProfileProvider).valueOrNull;
    if (me == null) return;
    await supabase
        .from('in_app_notifications')
        .update({'is_read': true})
        .eq('user_id', me.id)
        .eq('is_read', false);
    ref.invalidateSelf();
    ref.invalidate(notificationHistoryProvider);
  }

  /// Mark a whole category read — what the Rudad tab does when it opens.
  ///
  /// Reading the tab IS the response to a Rudad notification, so clearing them
  /// there means the badge never lingers over something already dealt with. It
  /// also means no separate notifications screen is needed to drain the queue.
  Future<void> markTypeRead(String prefix) async {
    final unread = state.valueOrNull ?? const [];
    final ids = unread
        .where((n) => n.type.startsWith(prefix))
        .map((n) => n.id)
        .toList();
    if (ids.isEmpty) return;

    // `is_read` is the only column granted to clients on this table.
    await supabase
        .from('in_app_notifications')
        .update({'is_read': true}).inFilter('id', ids);

    ref.invalidateSelf();
    ref.invalidate(notificationHistoryProvider);
  }
}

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
@riverpod
Future<List<AppNotification>> notificationHistory(Ref ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null) return const [];
  ref.watch(unreadNotificationsProvider);

  // ⚠️ BOUNDED. PostgREST truncates at 1000 silently, and a year of a busy
  // halqa's wall posts would reach that. Nobody scrolls a notification list
  // past a couple of hundred, so the limit is stated here rather than
  // discovered as a missing tail later.
  final data = await supabase
      .from('in_app_notifications')
      .select('*')
      .eq('user_id', profile.id)
      .order('created_at', ascending: false)
      .limit(200);

  return (data as List)
      .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// How many unread there are in total, for the bell.
@riverpod
int unreadBadgeCount(Ref ref) =>
    (ref.watch(unreadNotificationsProvider).valueOrNull ?? const []).length;

/// How many unread Rudad notifications there are, for the tab badge.
@riverpod
int rudadBadgeCount(RudadBadgeCountRef ref) {
  final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? const [];
  return unread.where((n) => n.isRudad).length;
}
