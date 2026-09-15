import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A notification never crosses into another halqa.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST ────────────────────────────────────
///
/// Owner, 2026-09-14: *"every tenant is different with their own halqa, ilaqa,
/// circle, pockets, bazm — nothing should get mixed and every tenant will be
/// isolated except the library part."*
///
/// Isolation is enforced by a RESTRICTIVE `halqa_seal` policy on 46 tables,
/// routed through `can_see_halqa()`. **That is not what protects the code this
/// file watches.** Every notification writer is `SECURITY DEFINER`, which runs
/// as the owner and bypasses row-level security completely. A definer function
/// has to scope itself, and on 2026-09-14 four of them did not:
///
///   · `trigger_rudad_notify`          picked a Nazim with `LIMIT 1` from the
///                                     whole `profiles` table
///   · `request_budget_extension`      looped every Nazim in the database, and
///                                     the message carries the amounts
///   · `trigger_problem_report_notify` sent the report text to every Nazim
///   · `announce_year_in_review`       announced to every account everywhere
///
/// ⚠️ NONE OF IT WAS VISIBLE. One halqa is live, so every unfiltered query
/// returned the right answer by accident. It was proved by creating a second
/// halqa inside a transaction, firing a real problem report, watching the
/// other halqa's Nazim receive it, and rolling the whole thing back. Patch 197
/// closed it.
///
/// ── ⚠️ IT READS THE LAST DEFINITION, THE WAY POSTGRES DOES ────────────────
///
/// `CREATE OR REPLACE` means the newest patch to define a function is the one
/// that runs. 196 still carries the four unscoped bodies and always will —
/// rewriting an applied patch is how a migration history stops describing what
/// was actually run. So this resolves each function to its LAST definition in
/// apply order and judges only that, which is the same thing the database is
/// doing.
void main() {
  /// A notification writer may skip a halqa filter only for a reason, and the
  /// reason is recorded here rather than in somebody's memory.
  const exempt = <String, String>{
    'notify_user':
        'the shared primitive — it is handed one user_id and writes one row',
    'decide_budget_extension':
        'notifies r.requested_by, one already-identified person',
    'approve_join_request':
        'notifies the requester, one already-identified person',
    'remind_missing_rudad':
        'reminds each In-Charge about their OWN report. Reaching every tenant '
            'at once is correct here, not a leak — nobody learns anything '
            'about anybody else',
    'trigger_nudge_notify':
        'delegates its audience to nudge_audience(), which is itself scoped '
            'by p.halqa_id = my_halqa_id()',
  };

  /// Apply order, as [[muqaddim-sql-patch-order]] records it: `00_schema` →
  /// `99_final_patch` → `99a…99z` → `100…`. Sorting on the numeric prefix and
  /// then the letter suffix reproduces it.
  List<File> sqlInApplyOrder() {
    final rx = RegExp(r'^(\d+)([a-z]*)_');
    final out = <(int, String, File)>[];
    for (final f in Directory('supabase').listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      // DATABASE.sql is a dump of the result, not a step in it.
      if (!name.endsWith('.sql') || name == 'DATABASE.sql') continue;
      final m = rx.firstMatch(name);
      if (m == null) continue;
      out.add((int.parse(m.group(1)!), m.group(2)!, f));
    }
    out.sort((a, b) {
      final n = a.$1.compareTo(b.$1);
      return n != 0 ? n : a.$2.compareTo(b.$2);
    });
    return [for (final e in out) e.$3];
  }

  /// Every `CREATE OR REPLACE FUNCTION` block in [sql], as name -> body.
  ///
  /// Bodies are dollar-quoted with varying tags (`$$`, `$fn$`, `$rq$`), so the
  /// tag that opens a body is the one looked for to close it.
  Map<String, String> functions(String sql) {
    final out = <String, String>{};
    final head = RegExp(
      r'CREATE\s+OR\s+REPLACE\s+FUNCTION\s+(?:public\.)?(\w+)',
      caseSensitive: false,
    );
    for (final m in head.allMatches(sql)) {
      final tagM = RegExp(r'\$(\w*)\$').firstMatch(sql.substring(m.end));
      if (tagM == null) continue;
      final open = m.end + tagM.end;
      final close = sql.indexOf(tagM.group(0)!, open);
      if (close < 0) continue;
      out[m.group(1)!] = sql.substring(open, close);
    }
    return out;
  }

  /// What each function looks like after every patch has been applied.
  ({Map<String, String> body, Map<String, String> from}) live() {
    final body = <String, String>{};
    final from = <String, String>{};
    for (final f in sqlInApplyOrder()) {
      final name = f.uri.pathSegments.last;
      for (final e in functions(f.readAsStringSync()).entries) {
        body[e.key] = e.value;
        from[e.key] = name;
      }
    }
    return (body: body, from: from);
  }

  bool writesNotification(String body) =>
      body.contains('in_app_notifications') || body.contains('notify_user');

  /// Statements inside [body] that choose WHO to notify, and are not scoped.
  ///
  /// ⚠️ "THE FUNCTION MENTIONS HALQA SOMEWHERE" IS NOT ENOUGH, and the first
  /// draft of this file proved it: deleting the filter off the audience query
  /// still left `NEW.halqa_id` in a neighbouring line, and the guard passed a
  /// patch that leaked. So each statement is judged on its own.
  ///
  /// A statement that reads `profiles` is fine when it either:
  ///   · names a halqa, or
  ///   · resolves ONE row by id — a name lookup, not an audience, or
  ///   · filters on `circle_id`, `pocket_id` or `bazm_id`, which are
  ///     themselves tenant-unique keys, so matching one cannot cross a halqa.
  List<String> unscopedAudiences(String body) {
    final comment = RegExp('--[^\n]*');
    final spaces = RegExp(r'\s+');
    final fromProfiles = RegExp(r'FROM\s+profiles', caseSensitive: false);
    final singleRow = RegExp(r'where\s+\w*\.?id\s*=');

    final out = <String>[];
    for (final raw in body.split(';')) {
      final flat =
          raw.replaceAll(comment, ' ').replaceAll(spaces, ' ').trim();
      if (!fromProfiles.hasMatch(flat)) continue;

      final low = flat.toLowerCase();
      if (low.contains('halqa')) continue;
      if (singleRow.hasMatch(low)) continue;
      if (low.contains('circle_id') ||
          low.contains('pocket_id') ||
          low.contains('bazm_id')) {
        continue;
      }
      out.add(flat.length > 120 ? '${flat.substring(0, 120)}…' : flat);
    }
    return out;
  }

  test('patch 197 is present and scopes all four audiences', () {
    final f = File('supabase/197_a_notification_stays_inside_its_halqa.sql');
    expect(f.existsSync(), isTrue);

    final fns = functions(f.readAsStringSync());
    for (final fn in const [
      'trigger_rudad_notify',
      'request_budget_extension',
      'trigger_problem_report_notify',
      'announce_year_in_review',
    ]) {
      expect(fns.containsKey(fn), isTrue, reason: '197 must define $fn');
      expect(fns[fn]!.toLowerCase(), contains('halqa'),
          reason: '$fn picks who to notify and must say which halqa');
    }
  });

  test('⚠️ every live notification writer is halqa-scoped', () {
    final l = live();
    final unscoped = <String>[];

    for (final e in l.body.entries) {
      if (!writesNotification(e.value)) continue;
      if (exempt.containsKey(e.key)) continue;
      for (final st in unscopedAudiences(e.value)) {
        unscoped.add('${e.key} (${l.from[e.key]}): $st');
      }
    }

    expect(unscoped, isEmpty,
        reason: 'SECURITY DEFINER bypasses the halqa_seal, so a function that '
            'chooses recipients has to name the halqa itself. Either filter '
            'it, or add it to `exempt` with the reason it cannot leak.');
  });

  test('the exemption list stays honest', () {
    // An exemption for a function nobody defines any more is a rule nobody is
    // reading. This keeps the list a description rather than a wish.
    final l = live();
    for (final name in exempt.keys) {
      expect(l.body.keys, contains(name),
          reason: '$name is exempted but no patch defines it — drop the entry');
    }
  });

  test('the four fixed functions really do resolve to 197', () {
    // ⚠️ THE ORDERING IS THE WHOLE ARGUMENT. If `sqlInApplyOrder` ever sorted
    // 197 before 196, the test above would read the old bodies, pass for the
    // wrong reason, and stop guarding anything.
    final l = live();
    for (final fn in const [
      'trigger_rudad_notify',
      'request_budget_extension',
      'trigger_problem_report_notify',
      'announce_year_in_review',
    ]) {
      expect(l.from[fn], '197_a_notification_stays_inside_its_halqa.sql',
          reason: '$fn must resolve to the newest patch that defines it');
    }
  });
}
