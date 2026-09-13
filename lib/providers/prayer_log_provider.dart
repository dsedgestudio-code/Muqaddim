import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import 'auth_provider.dart';
import 'member_provider.dart';

part 'prayer_log_provider.g.dart';

/// The five daily prayers, in order.
///
/// Order is not cosmetic — the check-in row reads left to right through the
/// day, so a member's eye lands on the next one without reading the labels.
enum Prayer {
  fajr('fajr', 'Fajr'),
  dhuhr('dhuhr', 'Dhuhr'),
  asr('asr', 'Asr'),
  maghrib('maghrib', 'Maghrib'),
  isha('isha', 'Isha');

  /// The value stored in `prayer_log.prayer`.
  final String value;
  final String label;

  const Prayer(this.value, this.label);
}

/// Which of today's prayers this person has logged.
///
/// ⚠️ THEIR OWN, ALWAYS. `prayer_select_own` is still the only SELECT policy
/// on `prayer_log`, so this query cannot return anybody else's rows however it
/// is called.
///
/// It used to add "no In-Charge policy, no Nazim policy", and that is no longer
/// the whole truth: patch 165 gave the In-Charge and the Nazim a way in. It is
/// a DEFINER FUNCTION (`prayer_month`), not a policy — the table itself is
/// still own-rows-only, which is why this provider is unaffected.
/// Today's set with one prayer ticked or unticked.
///
/// A plain function so the arithmetic behind the optimistic update can be
/// tested without a container or a network — the rollback depends on this
/// being exactly reversible, and that is worth asserting rather than assuming.
/// Returns a NEW set: mutating the one held in `state` would not notify.
Set<String> nextPrayerSet(
  Set<String> current,
  String prayer, {
  required bool prayed,
}) {
  final next = {...current};
  if (prayed) {
    next.add(prayer);
  } else {
    next.remove(prayer);
  }
  return next;
}

@riverpod
class TodaysPrayers extends _$TodaysPrayers {
  @override
  Future<Set<String>> build() async {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    if (me == null) return const {};

    final today = DateTime.now().toIso8601String().split('T').first;
    final data = await supabase
        .from('prayer_log')
        .select('prayer')
        .eq('user_id', me.id)
        .eq('prayed_on', today);

    return {
      for (final r in (data as List).cast<Map<String, dynamic>>())
        r['prayer'] as String,
    };
  }

  /// Move the tick now, reconcile after — SUGGESTIONS 3C-6.
  ///
  /// ⚠️ THIS IS THE MOST REPEATED INTERACTION IN THE APP: five times a day,
  /// every day, on the cheapest Android sold. It used to cost TWO sequential
  /// round trips before the checkbox moved — the `upsert`, then
  /// `award_prayer_achievements` — and then a third to re-read what the user
  /// had just told it. On a bad connection the tick simply did not respond,
  /// which reads as the app ignoring you.
  ///
  /// The rollback is the whole safety story: a failed write puts the previous
  /// set straight back and rethrows, so the caller still shows its error and
  /// the tick returns to where it honestly was. A prayer log that silently
  /// keeps a tick the server rejected would be worse than a slow one.
  void applyLocally(String prayer, {required bool prayed}) {
    final current = state.valueOrNull;
    // Null means the day has not loaded yet. The chips are disabled in that
    // state, so there is nothing to move and nothing to roll back.
    if (current == null) return;
    state = AsyncData(nextPrayerSet(current, prayer, prayed: prayed));
  }

  /// Put back what was there before an optimistic change that failed.
  void restore(Set<String> previous) => state = AsyncData(previous);
}

/// Consecutive days with all five logged.
///
/// Computed in Postgres by `my_prayer_streak()` rather than here, because the
/// "today does not break it" rule is fiddly enough that two implementations
/// would eventually disagree — and the one that matters is the one the badge
/// award reads.
@riverpod
Future<int> prayerStreak(PrayerStreakRef ref) async {
  final me = ref.watch(currentProfileProvider).valueOrNull;
  if (me == null) return 0;
  final result = await supabase.rpc('my_prayer_streak');
  return (result as num?)?.toInt() ?? 0;
}

@riverpod
class PrayerActions extends _$PrayerActions {
  @override
  void build() {}

  /// Tick or untick one of today's prayers.
  ///
  /// Unticking is deliberately allowed — a checkbox you cannot uncheck is a
  /// trap, and an honest correction has to be possible or the record stops
  /// being honest.
  ///
  /// ⚠️ `ignoreDuplicates: true` IS LOAD-BEARING — this is not a normal upsert.
  ///
  /// A plain `.upsert()` compiles to `INSERT ... ON CONFLICT DO UPDATE`, which
  /// requires the UPDATE privilege on every column it sends. For THIS call
  /// there is nothing to update — the row's identity is (user, day, prayer)
  /// and all three are in the payload — so the only honest resolutions are
  /// "insert it" and "it is already there".
  ///
  /// ⚠️ THIS COMMENT USED TO SAY UPDATE IS REVOKED OUTRIGHT, AND SAID "DO NOT"
  /// GRANT IT. Patch 165 granted exactly `UPDATE (mode)` and nothing else,
  /// because a row now carries HOW a prayer was prayed and a man who tapped on
  /// his way out then reached the mosque had no way to correct it. The date,
  /// the prayer and the owner remain unwritable, so the warning still holds for
  /// everything it was actually protecting — see [setMode].
  ///
  /// `ignoreDuplicates` maps to `ON CONFLICT DO NOTHING`, which needs INSERT
  /// alone — so a double tap is the same statement made twice rather than an
  /// error, and the table stays append-and-delete only.
  Future<void> setPrayer(Prayer prayer, {required bool prayed}) async {
    final me = currentUserId;
    if (me == null) return;

    final today = DateTime.now().toIso8601String().split('T').first;

    // The tick moves here, before the network is touched at all. Everything
    // after this point is reconciliation.
    final todays = ref.read(todaysPrayersProvider.notifier);
    final before = ref.read(todaysPrayersProvider).valueOrNull;
    todays.applyLocally(prayer.value, prayed: prayed);

    try {
      await _write(me, today, prayer, prayed: prayed);
    } catch (_) {
      // Put the tick back where it honestly was, then let the caller say so.
      if (before != null) todays.restore(before);
      rethrow;
    }

    // ⚠️ `todaysPrayersProvider` IS DELIBERATELY NOT INVALIDATED. The local
    // set is already correct — re-reading it would repaint the same value and
    // flash the chip through its loading state for nothing. The two below are
    // server-computed and genuinely need a fresh answer.
    ref.invalidate(prayerStreakProvider);
    ref.invalidate(myAchievementsProvider);
  }

  Future<void> _write(
    String me,
    String today,
    Prayer prayer, {
    required bool prayed,
  }) async {
    if (prayed) {
      await supabase.from('prayer_log').upsert({
        'user_id': me,
        'prayed_on': today,
        'prayer': prayer.value,
      }, ignoreDuplicates: true);
      // Badges are granted server-side; `member_achievements` has no client
      // write path at all. Called after the write so a newly completed day is
      // recognised the moment it completes rather than on the next launch.
      await supabase.rpc('award_prayer_achievements');
    } else {
      await supabase
          .from('prayer_log')
          .delete()
          .eq('user_id', me)
          .eq('prayed_on', today)
          .eq('prayer', prayer.value);
    }
  }

  /// Record HOW a prayer was prayed — alone, in congregation, or qaza.
  ///
  /// ⚠️ UPDATE-THEN-INSERT, NOT AN UPSERT, AND THE GRANTS ARE WHY. PostgREST's
  /// upsert compiles to `ON CONFLICT DO UPDATE SET` every column it was given,
  /// and `authenticated` holds `UPDATE (mode)` on this table and nothing else
  /// — patch 165 deliberately kept the date, the prayer and the owner
  /// unwritable. So an upsert would be refused on a row that already exists,
  /// which is exactly the case this method is for.
  ///
  /// Ticking a prayer normally leaves `mode` at its default, 'individual'.
  /// This is the correction for a man who tapped on the way out and then
  /// reached the mosque.
  Future<void> setMode(Prayer prayer, PrayerMode mode) async {
    final me = currentUserId;
    if (me == null) return;
    final today = DateTime.now().toIso8601String().split('T').first;

    final changed = await supabase
        .from('prayer_log')
        .update({'mode': mode.value})
        .eq('user_id', me)
        .eq('prayed_on', today)
        .eq('prayer', prayer.value)
        .select('prayer');

    if (changed.isEmpty) {
      // Not logged yet — recording the mode also records the prayer.
      await supabase.from('prayer_log').insert({
        'user_id': me,
        'prayed_on': today,
        'prayer': prayer.value,
        'mode': mode.value,
      });
      ref
          .read(todaysPrayersProvider.notifier)
          .applyLocally(prayer.value, prayed: true);
    }

    // ⚠️ QAZA SCORES NOTHING, so switching to or from it changes the standing.
    ref.invalidate(prayerStreakProvider);
    ref.invalidate(myAchievementsProvider);
  }
}

/// Re-check the tracks the database does not watch continuously.
///
/// Attendance badges are granted by `recalculate_engagement()` on every
/// attendance insert, so they are always current. Books and prayers are not
/// watched by a trigger, so somebody who just returned a book would otherwise
/// wait until their next prayer tick to see the badge.
///
/// One RPC rather than one per track: `refresh_my_achievements` (101 §3a) knows
/// which routines exist, so adding a track later is a SQL change and not a Dart
/// one.
@riverpod
class HonoursActions extends _$HonoursActions {
  @override
  void build() {}

  Future<void> refresh() async {
    await supabase.rpc('refresh_my_achievements');
    ref.invalidate(myAchievementsProvider);
  }
}

/// Members whose prayer logging has gone quiet — the In-Charge's follow-up list.
///
/// ⚠️ AGGREGATE ONLY, BY DESIGN. `circle_prayer_support()` returns a count of
/// days and a last date; it cannot return which prayer or which day, and its
/// verification block in 99z §6 fails if anyone widens it.
///
/// "Has not logged for eleven days" invites a phone call. "Missed Fajr on
/// Tuesday" invites something else, and a member who believes the second is
/// possible will log what looks good rather than what happened.
@riverpod
Future<List<PrayerSupportRow>> circlePrayerSupport(
    CirclePrayerSupportRef ref) async {
  final data = await supabase.rpc('circle_prayer_support');
  return (data as List)
      .cast<Map<String, dynamic>>()
      .map(PrayerSupportRow.fromJson)
      .toList();
}

class PrayerSupportRow {
  final String memberId;
  final String fullName;
  final String? phone;

  /// Days logged in the last thirty. Never which ones.
  final int daysLogged;
  final DateTime? lastLogged;

  const PrayerSupportRow({
    required this.memberId,
    required this.fullName,
    required this.phone,
    required this.daysLogged,
    required this.lastLogged,
  });

  factory PrayerSupportRow.fromJson(Map<String, dynamic> j) => PrayerSupportRow(
        memberId: j['member_id'] as String,
        fullName: j['full_name'] as String? ?? 'Member',
        phone: j['phone'] as String?,
        daysLogged: (j['days_logged'] as num?)?.toInt() ?? 0,
        lastLogged: j['last_logged'] == null
            ? null
            : DateTime.parse(j['last_logged'] as String),
      );
}

// ═══════════════════════════════════════════════════════════════════════════
// The month grid — patch 165. See LEADERBOARD.md.
// ═══════════════════════════════════════════════════════════════════════════

/// How a prayer was prayed. Absence of a row is the fourth state, and it has
/// no enum value because it is not a record — it is the lack of one.
enum PrayerMode {
  individual('individual', 'Alone'),
  congregation('congregation', 'In congregation'),
  qaza('qaza', 'Qaza');

  /// The value stored in `prayer_log.mode`.
  final String value;
  final String label;

  const PrayerMode(this.value, this.label);

  static PrayerMode from(String? v) =>
      values.firstWhere((m) => m.value == v, orElse: () => individual);

  /// ⚠️ QAZA SCORES NOTHING. Owner's decision — it is a record of a prayer made
  /// up late, not a credit, which is why it is red on the grid and absent from
  /// `member_scores()`. Alone and in congregation score identically.
  bool get counts => this != qaza;
}

/// One person's month, as `prayer_month()` returns it.
///
/// ⚠️ NOT A QUERY. `prayer_log` is sealed and own-rows-only; the RPC is the
/// only way anybody reads somebody else's, and it decides for itself whether
/// the caller may. A `select()` here would return the caller's own rows no
/// matter whose id was asked for — a confidently wrong answer.
@riverpod
Future<Map<DateTime, Map<String, PrayerMode>>> prayerMonth(
  PrayerMonthRef ref, {
  required String profileId,
  required int year,
  required int month,
}) async {
  final rows = await supabase.rpc('prayer_month', params: {
    'p_profile': profileId,
    'p_year': year,
    'p_month': month,
  }) as List;

  final out = <DateTime, Map<String, PrayerMode>>{};
  for (final r in rows.cast<Map<String, dynamic>>()) {
    final day = DateTime.parse(r['prayed_on'] as String);
    out.putIfAbsent(DateTime(day.year, day.month, day.day), () => {})[
        r['prayer'] as String] = PrayerMode.from(r['mode'] as String?);
  }
  return out;
}

/// Whether this person has ticked today's fast.
///
/// ── ⚠️ A SIXTH TICK, AND DELIBERATELY NOT A SIXTH `Prayer` ────────────────
///
/// The owner's decision, asked rather than assumed: a fast is recorded beside
/// the five prayers, with the same privacy, and stays out of every leaderboard
/// exactly as prayer does (CLAUDE.md — prayer is never ranked).
///
/// It is its own table and its own provider for the reason patch 195 records:
/// `member_scores()` counts rows in `prayer_log`, so a sixth kind of row there
/// would have put fasting into the leaderboard silently, through a function
/// nobody would think to re-read.
@riverpod
class TodaysFast extends _$TodaysFast {
  @override
  Future<bool> build() async {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    if (me == null) return false;

    final today = DateTime.now().toIso8601String().split('T').first;
    final rows = await supabase
        .from('fast_log')
        .select('fasted_on')
        .eq('user_id', me.id)
        .eq('fasted_on', today);
    return (rows as List).isNotEmpty;
  }

  /// Tick or untick today.
  ///
  /// Optimistic, like the prayer chips: the tick moves before the network is
  /// touched and goes back where it honestly was if the write fails.
  Future<void> setFasted(bool fasted) async {
    final me = currentUserId;
    if (me == null) return;

    final before = state.valueOrNull ?? false;
    state = AsyncData(fasted);

    final today = DateTime.now().toIso8601String().split('T').first;
    try {
      if (fasted) {
        // ⚠️ `ignoreDuplicates`, SO A DOUBLE TAP IS THE SAME STATEMENT TWICE
        // RATHER THAN AN ERROR. The primary key is (user_id, fasted_on), and
        // the table is append-and-delete only — there is no update path to
        // fall back on.
        await supabase.from('fast_log').upsert(
          {'user_id': me, 'fasted_on': today},
          ignoreDuplicates: true,
        );
      } else {
        await supabase
            .from('fast_log')
            .delete()
            .eq('user_id', me)
            .eq('fasted_on', today);
      }
    } catch (_) {
      state = AsyncData(before);
      rethrow;
    }
  }
}
