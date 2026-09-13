import 'package:hive/hive.dart';

import 'supabase_service.dart';

/// A short private note against one Hijri day.
///
/// The owner's ask, 2026-09-13: "select the date and add a note or something.
/// Small, not big."
///
/// ── ON THE DEVICE, NOT IN THE DATABASE ────────────────────────────────────
/// Deliberately Hive. A note in Postgres means a table, a policy, a realtime
/// subscription and a sync path, and none of that was asked for. The cost is
/// real and worth saying plainly: these notes do not follow the person to a
/// second phone and are gone if the app is reinstalled. If they should
/// survive that, this becomes a table and this file becomes its cache.
///
/// ── ⚠️ THE KEY CARRIES THE UID, AND THAT IS NOT OPTIONAL ──────────────────
/// The prayer screen already shipped this exact bug: `adhan_Fajr` in the
/// device-wide `settings` box with no user id anywhere in the key, so on a
/// shared phone — which is every device during testing, and a pocket's one
/// handset in the field — one person's choices were everybody's. Signing out
/// does not clear the box. A note is more private than an alarm preference,
/// not less, so it gets the same treatment: no uid, no read and no write.
abstract final class DayNotes {
  static Box get _box => Hive.box('settings');

  /// `hijrinote.<uid>.<year>-<month>-<day>`. Null when nobody is signed in.
  ///
  /// ⚠️ FAILS CLOSED, AND `currentUserId` CAN THROW. It reaches through
  /// `Supabase.instance.client`, which raises rather than returning null if
  /// the client is not up. Every outcome that is not a real uid has to end in
  /// the same place — no key — because the alternative is a note written
  /// under a guessable key that the next person to hold this phone can read.
  /// "I could not tell whose note this is" and "there is no note" must behave
  /// identically here.
  static String? _key(int year, int month, int day) {
    String? uid;
    try {
      uid = currentUserId;
    } catch (_) {
      return null;
    }
    return uid == null ? null : 'hijrinote.$uid.$year-$month-$day';
  }

  /// The note on that Hijri day, or null if there is none.
  static String? read(int year, int month, int day) {
    final k = _key(year, month, day);
    if (k == null) return null;
    final v = _box.get(k) as String?;
    return (v == null || v.trim().isEmpty) ? null : v;
  }

  /// Save a note, or clear it when [note] is empty.
  ///
  /// Empty deletes rather than storing `''`, so [read] and [hasNote] cannot
  /// disagree about whether a day carries anything.
  static Future<void> write(
    int year,
    int month,
    int day,
    String note,
  ) async {
    final k = _key(year, month, day);
    if (k == null) return;
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      await _box.delete(k);
    } else {
      await _box.put(k, trimmed);
    }
  }

  static bool hasNote(int year, int month, int day) =>
      read(year, month, day) != null;
}
