import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import 'auth_provider.dart';

part 'nudge_provider.g.dart';

/// Nazim nudges — a short message pushed to a group or to one person.
class NudgeEntry {
  final String id;
  final String message;
  final DateTime createdAt;

  /// Who it was aimed at — `all`, `circle_incharges`, `bazm_incharge` or
  /// `specific`. RLS already decides whether this row reaches this reader, so
  /// it is carried for display rather than for filtering.
  final String targetScope;

  const NudgeEntry({
    required this.id,
    required this.message,
    required this.createdAt,
    required this.targetScope,
  });

  factory NudgeEntry.fromJson(Map<String, dynamic> json) => NudgeEntry(
        id: json['id'] as String,
        message: json['message'] as String? ?? '',
        createdAt: json['created_at'] == null
            ? DateTime.now()
            : DateTime.parse(json['created_at'] as String),
        targetScope: json['target_scope'] as String? ?? 'all',
      );
}

/// A reply sent back to the Nazim in response to a nudge.
class NudgeReply {
  final String id;
  final String nudgeId;
  final String senderId;
  final String senderName;
  final String message;
  final DateTime createdAt;

  const NudgeReply({
    required this.id,
    required this.nudgeId,
    required this.senderId,
    required this.senderName,
    required this.message,
    required this.createdAt,
  });

  factory NudgeReply.fromJson(Map<String, dynamic> json) => NudgeReply(
        id: json['id'] as String,
        nudgeId: json['nudge_id'] as String,
        senderId: json['sender_id'] as String,
        senderName: json['sender_name'] as String? ?? 'A member',
        message: json['message'] as String? ?? '',
        createdAt: json['created_at'] == null
            ? DateTime.now()
            : DateTime.parse(json['created_at'] as String),
      );
}

/// A past nudge sent by the Nazim, with read receipt counts and replies.
class SentNudgeItem {
  final String id;
  final String message;
  final String targetScope;
  final String? targetId;
  final DateTime createdAt;
  final List<String> readBy;
  final List<NudgeReply> replies;

  const SentNudgeItem({
    required this.id,
    required this.message,
    required this.targetScope,
    this.targetId,
    required this.createdAt,
    required this.readBy,
    required this.replies,
  });

  factory SentNudgeItem.fromJson(Map<String, dynamic> json) {
    final rawReplies = (json['nudge_replies'] as List?) ?? const [];
    final rawReadBy = (json['read_by'] as List?) ?? const [];

    return SentNudgeItem(
      id: json['id'] as String,
      message: json['message'] as String? ?? '',
      targetScope: json['target_scope'] as String? ?? 'all',
      targetId: json['target_id'] as String?,
      createdAt: json['created_at'] == null
          ? DateTime.now()
          : DateTime.parse(json['created_at'] as String),
      readBy: rawReadBy.map((e) => e.toString()).toList(),
      replies: rawReplies
          .map((r) => NudgeReply.fromJson(r as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Unread nudges addressed to the signed-in user.
@riverpod
Future<List<NudgeEntry>> myNudges(MyNudgesRef ref) async {
  final me = currentUserId;
  if (me == null) return const [];

  final res = await supabase
      .from('nazim_nudges')
      .select('id, message, created_at, target_scope, read_by')
      .not('read_by', 'cs', '{$me}')
      .order('created_at', ascending: false)
      .limit(20);

  return (res as List)
      .map((row) => NudgeEntry.fromJson(row as Map<String, dynamic>))
      .toList();
}

/// Past nudges sent by the Nazim, including replies.
@riverpod
Future<List<SentNudgeItem>> sentNudgesWithReplies(Ref ref) async {
  final me = currentUserId;
  if (me == null) return const [];

  final res = await supabase
      .from('nazim_nudges')
      .select('id, message, created_at, target_scope, target_id, read_by, nudge_replies(id, nudge_id, sender_id, sender_name, message, created_at)')
      .order('created_at', ascending: false)
      .limit(50);

  return (res as List)
      .map((row) => SentNudgeItem.fromJson(row as Map<String, dynamic>))
      .toList();
}

/// Scopes that must name what they are aimed at.
bool nudgeScopeNeedsTarget(String scope) =>
    const {'circle', 'bazm', 'pocket', 'specific'}.contains(scope);

/// How many people this nudge would reach, excluding the sender.
@riverpod
Future<int?> nudgeAudienceCount(
  NudgeAudienceCountRef ref, {
  required String scope,
  String? targetId,
}) async {
  if (nudgeScopeNeedsTarget(scope) && targetId == null) return null;
  final n = await supabase.rpc(
    'nudge_audience_count',
    params: {'p_scope': scope, 'p_target': targetId},
  );
  return n as int?;
}

@riverpod
class NudgeActions extends _$NudgeActions {
  @override
  void build() {}

  /// Send a nudge. Nazim only — `nazim_nudges_insert` checks `is_nazim()`.
  Future<void> send({
    required String message,
    String scope = 'all',
    String? targetId,
  }) async {
    await supabase.from('nazim_nudges').insert({
      'target_scope': scope,
      'message': message,
      if (nudgeScopeNeedsTarget(scope)) 'target_id': targetId,
    });
    ref.invalidate(myNudgesProvider);
    ref.invalidate(sentNudgesWithRepliesProvider);
  }

  /// Send a custom message reply back to the Nazim.
  Future<void> reply({
    required String nudgeId,
    required String message,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    final profile = ref.read(currentProfileProvider).valueOrNull;
    final senderName = profile?.fullName ?? 'Member';

    await supabase.from('nudge_replies').insert({
      'nudge_id': nudgeId,
      'sender_id': me,
      'sender_name': senderName,
      'message': message,
    });

    await markRead(nudgeId);
    ref.invalidate(sentNudgesWithRepliesProvider);
  }

  /// Mark one nudge read, for this reader only.
  Future<void> markRead(String id) async {
    final me = currentUserId;
    if (me == null) return;

    final row = await supabase
        .from('nazim_nudges')
        .select('read_by')
        .eq('id', id)
        .maybeSingle();
    if (row == null) return;

    final readBy = ((row['read_by'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet()
      ..add(me);

    await supabase
        .from('nazim_nudges')
        .update({'read_by': readBy.toList()}).eq('id', id);

    ref.invalidate(myNudgesProvider);
  }
}

