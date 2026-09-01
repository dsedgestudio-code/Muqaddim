import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// The write queue behind CLAUDE.md rule 13 and BUILD_15.
///
/// ⚠️ THIS CLASS EXISTED AND NOTHING CALLED IT. `enqueue` had zero callers, so
/// `syncPending` drained an always-empty box, `pendingCount` was always 0, and
/// the offline banner promised a sync that could not happen. Writes now come
/// through [insertOrQueue], which is the only entry point a screen should use.
class OfflineQueueService {
  static const String _boxName = 'pending';

  static Box<String> get _box => Hive.box<String>(_boxName);

  /// Insert now, or save it for when the network is back.
  ///
  /// Returns true when the row reached Supabase, false when it was queued.
  ///
  /// ⚠️ ONLY TRANSPORT FAILURES ARE QUEUED. A [PostgrestException] means the
  /// server looked at the row and said no — an RLS refusal, a constraint, a bad
  /// column. Queueing that would retry it forever while telling the user it
  /// saved, which is data loss wearing a success message. Those rethrow.
  static Future<bool> insertOrQueue(
      String table, Map<String, dynamic> data) async {
    try {
      await supabase.from(table).insert(data);
      return true;
    } on PostgrestException {
      rethrow;
    } on AuthException {
      rethrow;
    } catch (_) {
      // ClientException, SocketException, TimeoutException — the request never
      // got an answer, so retrying it later is safe and correct.
      await enqueue(action: 'insert', table: table, data: data);
      return false;
    }
  }

  /// [insertOrQueue] for several rows of one table, queued individually so a
  /// single bad row cannot block the rest on replay.
  static Future<bool> insertAllOrQueue(
      String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return true;
    try {
      await supabase.from(table).insert(rows);
      return true;
    } on PostgrestException {
      rethrow;
    } on AuthException {
      rethrow;
    } catch (_) {
      for (final row in rows) {
        await enqueue(action: 'insert', table: table, data: row);
      }
      return false;
    }
  }

  /// Queue an operation without trying the network first.
  static Future<void> enqueue({
    required String action,
    required String table,
    required Map<String, dynamic> data,
  }) async {
    if (!Hive.isBoxOpen(_boxName)) return;

    // A plain timestamp key collided when two rows were queued in the same
    // millisecond — attendance queues one row per member in a tight loop, so
    // this was not hypothetical. The counter makes the key unique.
    //
    // ⚠️ ZERO-PADDED. The keys are sorted as STRINGS on replay, so an unpadded
    // counter puts `...-10` before `...-9` inside a single millisecond — which
    // is exactly the tight-loop case above.
    final seq = _box.length.toString().padLeft(6, '0');
    final key = '${DateTime.now().toIso8601String()}-$seq';

    await _box.put(
      key,
      jsonEncode({
        'action': action,
        'table': table,
        'data': data,
        // ⚠️ WHO QUEUED THIS. THE QUEUE OUTLIVES THE SESSION THAT FILLED IT.
        //
        // Signing out does not clear the box, and this app expects shared
        // phones — a pocket has one device, and dormant accounts exist. So:
        // A works offline, signs out, B signs in, the network returns, and
        // `syncPending` POSTed A's rows using B's bearer token. Either RLS
        // refused them and they were silently dropped, or they landed
        // attributed to A but authored by B.
        //
        // Stamping the uid here is what lets the replay refuse rows that are
        // not the current user's. Null when signed out, which replays for
        // nobody until somebody claims them.
        'uid': currentUserId,
      }),
    );
  }

  /// Replay everything queued, oldest first.
  ///
  /// A row that fails on a transport error stays queued for the next attempt. A
  /// row the SERVER rejects is dropped: it will be rejected identically forever,
  /// and a queue that never empties blocks every later write behind it.
  /// Guards against overlapping drains. `ConnectivityService` fires on every
  /// transition, and a flapping connection (a train, a lift) produced two
  /// concurrent replays that both read the same keys and both inserted them
  /// before either deleted — duplicate rows from a queue whose whole job is not
  /// to lose or repeat anything.
  static bool _draining = false;

  /// Whether a replay is running right now — SUGGESTIONS S2.2.
  ///
  /// A `ValueNotifier` rather than exposing [_draining], because the point is
  /// for the offline banner to REBUILD when it changes: a plain static bool
  /// would be read once and never looked at again. Deliberately not a Riverpod
  /// provider — this service is initialised before `runApp` and has no
  /// container to reach for.
  ///
  /// The banner uses it to stay on screen through the drain instead of sliding
  /// away the instant the network returns, which is the moment the work is
  /// actually happening.
  static final ValueNotifier<bool> syncing = ValueNotifier(false);

  static Future<void> syncPending() async {
    if (!Hive.isBoxOpen(_boxName)) return;
    if (_box.isEmpty) return;
    if (_draining) return;

    final me = currentUserId;
    // Nobody is signed in, so nothing can be replayed as anyone. Wait.
    if (me == null) return;

    _draining = true;
    syncing.value = true;
    try {
      final keys = _box.keys.toList()..sort((a, b) => '$a'.compareTo('$b'));

      for (final key in keys) {
        final value = _box.get(key);
        if (value == null) continue;

        try {
          final payload = jsonDecode(value) as Map<String, dynamic>;
          final owner = payload['uid'] as String?;

          // ⚠️ ONLY THE PERSON WHO QUEUED IT MAY REPLAY IT.
          //
          // The queue survives sign-out and this app expects shared phones, so
          // without this the next person to sign in replayed the previous
          // person's work under their own token. Rows belonging to somebody
          // else are LEFT IN PLACE, not dropped — they are that person's work
          // and they replay when that person signs back in.
          //
          // A row queued before this field existed has a null owner. Those are
          // replayed by whoever is here, which is the old behaviour and the
          // only thing that can be done with them.
          if (owner != null && owner != me) continue;

          final action = payload['action'] as String;
          final table = payload['table'] as String;
          final data = (payload['data'] as Map).cast<String, dynamic>();

          switch (action) {
            case 'insert':
              await supabase.from(table).insert(data);
            case 'update':
              final id = data.remove('id');
              // A queued update with no id used to throw on the cast, get
              // swallowed by the catch below, and `return` — wedging this row
              // at the head of the queue forever and blocking every later
              // write behind it. It can never land, so drop it.
              if (id == null) {
                await _box.delete(key);
                continue;
              }
              await supabase.from(table).update(data).eq('id', id);
            case 'delete':
              final id = data['id'];
              if (id == null) {
                await _box.delete(key);
                continue;
              }
              await supabase.from(table).delete().eq('id', id);
          }
          await _box.delete(key);
        } on PostgrestException catch (e) {
          // ⚠️ NOT EVERY PostgrestException IS PERMANENT, AND THE EXCEPTION IS
          // THE ONE THAT MATTERS MOST.
          //
          // This used to delete the row for ANY PostgrestException, reasoning
          // that the server "will say no again". True for a constraint
          // violation. FALSE for an expired JWT: PostgREST answers 401 with
          // `PGRST301`, which arrives here and not as an `AuthException` — so a
          // session that lapsed while offline dropped the ENTIRE QUEUE on the
          // first reconnect, silently, after telling the user it had saved.
          //
          // Auth and connection errors are retried; a genuine refusal is
          // dropped, because a queue that never empties blocks every later
          // write behind it.
          if (_isRetryable(e)) return;
          await _box.delete(key);
        } catch (_) {
          // Still offline. Stop here so replay order is preserved.
          return;
        }
      }
    } finally {
      _draining = false;
      // In `finally` with the flag: every `return` inside the loop above is a
      // stop, not a completion, and each one must still take the banner down.
      syncing.value = false;
    }
  }

  /// Whether the server's refusal is worth trying again.
  ///
  /// `PGRST301` is an expired or missing JWT — the token refreshes and the row
  /// lands next time. `PGRST000`/`PGRST001` are connection and schema-cache
  /// failures on PostgREST's own side. Everything else (constraint violations,
  /// RLS refusals, unknown columns) is permanent and dropping it is correct.
  static bool _isRetryable(PostgrestException e) {
    const retryable = {'PGRST301', 'PGRST000', 'PGRST001'};
    if (retryable.contains(e.code)) return true;
    // Some gateways surface auth failures with the HTTP status in `code`.
    return e.code == '401' || e.code == '503' || e.code == '504';
  }

  /// Number of pending operations.
  static int get pendingCount =>
      Hive.isBoxOpen(_boxName) ? _box.length : 0;

}
