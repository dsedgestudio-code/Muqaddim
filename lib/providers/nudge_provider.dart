import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';

part 'nudge_provider.g.dart';

/// A nudge entry from a Nazim.
class NudgeEntry {
  final String id;
  final String message;
  final String senderName;
  final DateTime createdAt;
  final bool isRead;

  const NudgeEntry({
    required this.id,
    required this.message,
    required this.senderName,
    required this.createdAt,
    required this.isRead,
  });

  factory NudgeEntry.fromJson(Map<String, dynamic> json) {
    return NudgeEntry(
      id: json['id'] as String,
      message: json['message'] as String,
      senderName: json['sender_name'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      isRead: json['is_read'] as bool? ?? false,
    );
  }
}

/// Fetches nudges where current user is the target.
@riverpod
Future<List<NudgeEntry>> myNudges(MyNudgesRef ref) async {
  if (currentUserId == null) return [];
  
  final res = await supabase
      .from('nazim_nudges')
      .select('*')
      .eq('target_id', currentUserId!)
      .eq('is_read', false)
      .order('created_at', ascending: false);

  return (res as List).map((row) => NudgeEntry.fromJson(row as Map<String, dynamic>)).toList();
}

/// Nudge actions.
@riverpod
class NudgeActions extends _$NudgeActions {
  @override
  void build() {}

  /// Sends a nudge.
  Future<void> send(String target, String message) async {
    await supabase.from('nazim_nudges').insert({
      'target_id': target,
      'message': message,
    });
  }

  /// Marks a nudge as read.
  Future<void> markRead(String id) async {
    await supabase.from('nazim_nudges').update({'is_read': true}).eq('id', id);
    // Trigger refresh of myNudges
    ref.invalidate(myNudgesProvider);
  }
}
