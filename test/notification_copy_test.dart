import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Notification copy says what happened, and never leaves a placeholder in it.
///
/// ── ⚠️ THE FAILURE THIS GUARDS AGAINST ────────────────────────────────────
///
/// Owner, 2026-09-14: *"most of the feature that had the notifications have
/// template message instead of proper messages."*
///
/// Two faults, thirteen places. Titles were the CATEGORY — "Rudad submitted",
/// "Transfer accepted", "Budget extension requested" — which spends the one
/// line a lock screen guarantees on something the reader already knows. And
/// every message that needed a name carried a fallback for when the lookup
/// failed: `'Someone'`, `'Somebody'`, `'They'`, `'An in-charge'`,
/// `'Your In-Charge'`, `'Your wall'`. When one of those fires, the message
/// reads as broken software rather than as a notice from the organisation.
///
/// Patch 196 rewrote all thirteen. This holds the line, because notification
/// copy is written in SQL that nothing else in the suite reads, and the next
/// person to add a notification will copy the nearest existing one.
///
/// ⚠️ IT ONLY POLICES NEW WORK. Patches up to 195 are history and are left
/// alone — rewriting an applied patch is how a migration history stops
/// describing what was actually run. Anything numbered above 195 is held to
/// the rule.
void main() {
  /// The functions that write a notification. A new one belongs in this list.
  const writers = <String>[
    'trigger_wall_notify',
    'trigger_rudad_notify',
    'remind_missing_rudad',
    'request_budget_extension',
    'decide_budget_extension',
    'approve_join_request',
    'request_member_transfer',
    'accept_member_transfer',
    'decline_member_transfer',
    'move_member',
    'trigger_problem_report_notify',
    'trigger_nudge_notify',
    'announce_year_in_review',
  ];

  /// Fallbacks that read as a bug rather than as a sentence.
  ///
  /// The cure is never a better placeholder — it is writing the sentence so
  /// the missing piece is not required. "Ahmed Raza posted:" with a name,
  /// "A new post:" without one.
  const banned = <String>[
    "'Someone'",
    "'Somebody'",
    "'They'",
    "'An in-charge'",
    "'Your In-Charge'",
    "'Your wall'",
    "'a new group'",
    "'another group'",
    "'the new group'",
  ];

  final dir = Directory('supabase');

  /// A patch's SQL with its own verification block removed.
  ///
  /// ⚠️ THE GUARD INSIDE A PATCH QUOTES THE THING IT FORBIDS. 196 §8 asserts
  /// that no `'Someone'` and no `'Jamiyat'` survived, which it can only do by
  /// naming them — and a scanner that reads those as offences flags the one
  /// part of the file doing the same job as this test.
  /// Comments go too: a patch explains what it removed by naming it, and so
  /// does this file. Copy never lives in a comment, so nothing is lost.
  String body(File f) {
    final withoutVerify = f
        .readAsStringSync()
        .replaceAll(RegExp(r'DO \$verify\$.*?\$verify\$;', dotAll: true), '');
    return const LineSplitter()
        .convert(withoutVerify)
        .where((l) => !l.trimLeft().startsWith('--'))
        .join('\n');
  }

  /// Every patch numbered above [after], newest last.
  List<File> patchesAfter(int after) {
    final rx = RegExp(r'^(\d+)_');
    final out = <(int, File)>[];
    for (final f in dir.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      if (!name.endsWith('.sql')) continue;
      final m = rx.firstMatch(name);
      if (m == null) continue;
      final n = int.parse(m.group(1)!);
      if (n > after) out.add((n, f));
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final e in out) e.$2];
  }

  test('patch 196 is present and rewrites every notification writer', () {
    final f = File('supabase/196_a_notification_says_what_happened.sql');
    expect(f.existsSync(), isTrue,
        reason: 'the rewrite patch is the thing this file guards');

    final sql = body(f);
    for (final fn in writers) {
      expect(sql, matches(RegExp('FUNCTION (public[.])?$fn')),
          reason: '$fn writes a notification and 196 has to carry its copy. '
              'If it moved to a later patch, move it in `writers` too.');
    }
  });

  test('⚠️ no placeholder fallback survives in a patch after 195', () {
    for (final file in patchesAfter(195)) {
      final sql = body(file);
      // Only files that actually write notifications are in scope.
      if (!sql.contains('notify_user') &&
          !sql.contains('in_app_notifications')) {
        continue;
      }
      for (final placeholder in banned) {
        expect(sql, isNot(contains(placeholder)),
            reason: '${file.uri.pathSegments.last} contains $placeholder. '
                'Write the sentence so the missing value is not needed '
                'rather than filling the hole with a word.');
      }
    }
  });

  test('⚠️ Jamiat, never Jamiyat, in anything a member reads', () {
    // The same rule the package id broke on the same day. Here it was a
    // notification TITLE: `v_where := 'Jamiyat'` for every org-wide post.
    for (final file in patchesAfter(195)) {
      final sql = body(file);
      final offending = <String>[];
      for (final line in const LineSplitter().convert(sql)) {
        final code = line.trimLeft();
        if (code.startsWith('--')) continue; // a comment may quote the old bug
        if (code.toLowerCase().contains('jamiyat')) offending.add(line.trim());
      }
      expect(offending, isEmpty,
          reason: '${file.uri.pathSegments.last} spells it Jamiyat in code');
    }
  });

  test('a title is never only the type name', () {
    // The exact strings 196 replaced. Any of them reappearing in a later
    // patch means somebody copied the old shape back in.
    const categoryTitles = <String>[
      "'Rudad submitted'",
      "'Rudad due'",
      "'Budget extension requested'",
      "'Budget extension approved'",
      "'Budget extension declined'",
      "'Transfer accepted'",
      "'Transfer declined'",
      "'You have moved'",
      "'A problem was reported'",
    ];

    for (final file in patchesAfter(195)) {
      final sql = body(file);
      if (!sql.contains('notify_user') &&
          !sql.contains('in_app_notifications')) {
        continue;
      }
      for (final title in categoryTitles) {
        // ⚠️ `COALESCE(… , 'You have moved')` is allowed: as a FALLBACK behind
        // a named title it is a whole sentence, not a category label. Only a
        // bare title argument is the defect.
        final bare = RegExp(
            r'notify_user\(\s*[^,]+,\s*' + RegExp.escape(title) + r'\s*,');
        expect(bare.hasMatch(sql), isFalse,
            reason: '${file.uri.pathSegments.last} uses $title as the whole '
                'title. Put the specific noun in it — whose, which, when.');
      }
    }
  });
}
