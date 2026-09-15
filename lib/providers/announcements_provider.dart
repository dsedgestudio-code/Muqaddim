import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/announcement.dart';
import '../core/provider_cache.dart';
import 'realtime_scope.dart';

part 'announcements_provider.g.dart';

/// Announcements the caller is actually meant to see.
///
/// No client-side targeting filter is applied here, and that is deliberate:
/// `ann_select_targeted` resolves `target` / `target_id` in the database, so a
/// circle-scoped notice never reaches another circle and a 'roofka_only' one
/// never reaches a regular member. Filtering again in Dart would duplicate that
/// logic in a second place, where it would eventually drift.
@riverpod
class AnnouncementsNotifier extends _$AnnouncementsNotifier {
  @override
  Future<List<Announcement>> build() async {
    // BUILD_16 §6 — an announcement posted now shows now. No filter: the
    // audience is decided by `target`, and RLS already limits the feed to
    // announcements this reader is allowed to see.
    refreshOnMyHalqaChange(ref, table: 'announcements');

    final data = await supabase
        .from('announcements')
        .select('*, profiles(full_name)')
        .eq('is_active', true)
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => Announcement.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Nazim only. `posted_by` must be the caller's own id.
  ///
  /// A 'circle' or 'pocket' target without a [targetId] would reach nobody —
  /// check [Announcement.needsTargetId] in the form before calling.
  Future<void> post({
    required String postedBy,
    required String title,
    required String content,
    String target = 'all',
    String? targetId,
  }) async {
    await supabase.from('announcements').insert({
      'posted_by': postedBy,
      'title': title,
      'content': content,
      'target': target,
      'target_id': targetId,
    });
    ref.invalidateSelf();
  }

  /// Retire an announcement. Deactivating keeps it out of every feed while
  /// preserving the record.
  Future<void> deactivate(String id) async {
    await supabase
        .from('announcements')
        .update({'is_active': false}).eq('id', id);
    ref.invalidateSelf();
  }

  Future<void> deleteAnnouncement(String id) async {
    await supabase.from('announcements').delete().eq('id', id);
    ref.invalidateSelf();
  }
}

/// The newest announcement, for the dashboard banner.
@riverpod
Future<Announcement?> latestAnnouncement(LatestAnnouncementRef ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final all = await ref.watch(announcementsNotifierProvider.future);
  return all.isEmpty ? null : all.first;
}
