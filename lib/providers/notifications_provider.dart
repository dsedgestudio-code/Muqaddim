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
  }
}

/// How many unread Rudad notifications there are, for the tab badge.
@riverpod
int rudadBadgeCount(RudadBadgeCountRef ref) {
  final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? const [];
  return unread.where((n) => n.isRudad).length;
}
