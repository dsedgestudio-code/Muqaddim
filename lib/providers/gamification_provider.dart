import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';
import '../models/achievement.dart';
import '../models/member_engagement.dart';
import 'auth_provider.dart';
import '../core/provider_cache.dart';

part 'gamification_provider.g.dart';

/// The signed-in user's own streak and points.
///
/// Returns null when they have no engagement row yet — that is the normal
/// state for someone who has never been marked present, not an error.
///
/// `necki_points` is readable here because it is the caller's OWN row.
/// CLAUDE.md rule 21 still applies to display: never show points publicly; the
/// leaderboard shows rank and streak only.
@riverpod
class GamificationNotifier extends _$GamificationNotifier {
  @override
  Future<MemberEngagement?> build() async {
    // Survives a tab switch — see `cacheFor`.
    cacheFor(ref);
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return null;

    final data = await supabase
        .from('member_engagement')
        .select('*')
        .eq('entity_type', 'profile')
        .eq('entity_id', profile.id)
        .maybeSingle();

    return data == null ? null : MemberEngagement.fromJson(data);
  }
}

/// The achievement catalogue. Seeded via SQL and read-only to clients.
@riverpod
Future<List<Achievement>> achievements(AchievementsRef ref) async {
  final data = await supabase.from('achievements').select('*').order('points');
  return (data as List)
      .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Queue of achievements waiting to be celebrated.
///
/// CLAUDE.md rule 8: ONE animation at a time, never simultaneous. The UI plays
/// `state.first`, then calls [dequeue] when the animation completes — so a
/// member who earns three at once sees three celebrations in sequence rather
/// than three overlapping widgets.
///
/// This is client-side presentation state only; it is not persisted.
@riverpod
class AchievementQueueNotifier extends _$AchievementQueueNotifier {
  @override
  List<Achievement> build() => const [];

  /// Ignores an achievement already queued, so a rebuild cannot double-show it.
  void enqueue(Achievement achievement) {
    if (state.any((a) => a.id == achievement.id)) return;
    state = [...state, achievement];
  }

  void enqueueAll(Iterable<Achievement> items) {
    for (final a in items) {
      enqueue(a);
    }
  }

  /// Call when the current celebration finishes.
  void dequeue() {
    if (state.isEmpty) return;
    state = state.sublist(1);
  }

  void clear() => state = const [];

  /// The one currently being shown, if any.
  Achievement? get current => state.isEmpty ? null : state.first;
}
