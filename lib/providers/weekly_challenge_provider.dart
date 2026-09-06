import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/weekly_challenge.dart';

part 'weekly_challenge_provider.g.dart';

/// This week's challenge, with the caller's own progress.
///
/// ⚠️ THE TABLE WAS DENY-ALL FROM THE DAY IT WAS CREATED. `00_schema.sql`
/// enabled RLS on `weekly_challenges` and left both policies commented out, so
/// no client role could read or write a row — and nothing in `lib/` ever
/// referenced it. Patch 142 supplied the policies, dropped `reward_points`
/// (rule 21) and added the RPC this reads.
///
/// Null is an ordinary state, not an error: most weeks may not have a
/// challenge, and a screen that shows nothing then is correct.
@riverpod
Future<WeeklyChallenge?> currentWeeklyChallenge(Ref ref) async {
  final rows = await supabase.rpc('current_weekly_challenge') as List;
  if (rows.isEmpty) return null;
  return WeeklyChallenge.fromJson(rows.first as Map<String, dynamic>);
}

/// Every challenge, newest first — the Nazim's own list.
///
/// ⚠️ NOT THE RPC. `current_weekly_challenge()` answers "what am I doing this
/// week" and returns at most one row; this is the editor's view, which must
/// show the weeks either side of today so the Nazim can see what they already
/// set before setting another. It carries no `progress`, because progress is
/// per-reader and a list of everyone else's would mean nothing.
@riverpod
Future<List<Map<String, dynamic>>> allWeeklyChallenges(Ref ref) async {
  final data = await supabase
      .from('weekly_challenges')
      .select('id, title, description, target, week_start, week_end')
      .order('week_start', ascending: false)
      .limit(50);
  return (data as List).cast<Map<String, dynamic>>();
}

@riverpod
class WeeklyChallengeActions extends _$WeeklyChallengeActions {
  @override
  void build() {}

  /// Create or replace a challenge. Nazim only — `wc_write_nazim` checks
  /// `is_nazim()`.
  ///
  /// ⚠️ AN OVERLAPPING WEEK IS REFUSED BY THE DATABASE, not by this method.
  /// `wc_no_overlap` is an EXCLUDE constraint on the date range, so two live
  /// challenges are impossible rather than merely discouraged — which matters
  /// because `current_weekly_challenge()` would otherwise pick one of them
  /// arbitrarily and show half the organisation a different goal.
  Future<void> save({
    String? id,
    required String title,
    String? description,
    required int target,
    required DateTime weekStart,
    required DateTime weekEnd,
  }) async {
    final row = {
      'title': title,
      'description': description,
      'target': target,
      'week_start': _date(weekStart),
      'week_end': _date(weekEnd),
      if (id == null) 'created_by': currentUserId,
    };

    if (id == null) {
      await supabase.from('weekly_challenges').insert(row);
    } else {
      await supabase.from('weekly_challenges').update(row).eq('id', id);
    }
    _refresh();
  }

  Future<void> remove(String id) async {
    await supabase.from('weekly_challenges').delete().eq('id', id);
    _refresh();
  }

  void _refresh() {
    ref.invalidate(currentWeeklyChallengeProvider);
    ref.invalidate(allWeeklyChallengesProvider);
  }

  /// `week_start` and `week_end` are DATE columns. Sending a full timestamp
  /// works but stores the day the UTC conversion lands on, which is a day out
  /// for anyone east of Greenwich — including everyone using this app.
  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
