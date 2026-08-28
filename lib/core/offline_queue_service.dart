import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_exceptions.dart';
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
    // A plain timestamp key collided when two rows were queued in the same
    // millisecond — attendance queues one row per member in a tight loop, so
    // this was not hypothetical. The counter makes the key unique and keeps it
    // sortable, which is what preserves replay order.
    final key = '${DateTime.now().toIso8601String()}-${_box.length}';
    await _box.put(key, jsonEncode({'action': action, 'table': table, 'data': data}));
  }

  /// Replay everything queued, oldest first.
  ///
  /// A row that fails on a transport error stays queued for the next attempt. A
  /// row the SERVER rejects is dropped: it will be rejected identically forever,
  /// and a queue that never empties blocks every later write behind it.
  static Future<void> syncPending() async {
    if (!Hive.isBoxOpen(_boxName)) return;
    if (_box.isEmpty) return;

    final keys = _box.keys.toList()..sort((a, b) => '$a'.compareTo('$b'));

    for (final key in keys) {
      final value = _box.get(key);
      if (value == null) continue;

      try {
        final payload = jsonDecode(value) as Map<String, dynamic>;
        final action = payload['action'] as String;
        final table = payload['table'] as String;
        final data = (payload['data'] as Map).cast<String, dynamic>();

        switch (action) {
          case 'insert':
            await supabase.from(table).insert(data);
          case 'update':
            final id = data.remove('id');
            await supabase.from(table).update(data).eq('id', id as Object);
          case 'delete':
            await supabase.from(table).delete().eq('id', data['id'] as Object);
        }
        await _box.delete(key);
      } on PostgrestException {
        // Server said no, and will say no again. Drop it rather than wedge the
        // queue behind a row that can never land.
        await _box.delete(key);
      } catch (_) {
        // Still offline. Stop here so replay order is preserved.
        return;
      }
    }
  }

  /// Number of pending operations.
  static int get pendingCount =>
      Hive.isBoxOpen(_boxName) ? _box.length : 0;

  /// Clears the queue, primarily for testing.
  static Future<void> clear() async {
    if (!Hive.isBoxOpen(_boxName)) return;
    await _box.clear();
  }

  /// Thrown by callers that cannot degrade gracefully, so the UI can say why.
  static const offline = OfflineException();
}
