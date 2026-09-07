@Tags(['integration'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// What each role may and may not reach.
///
/// ⚠️ THE HALF THAT MATTERS IS THE REFUSALS. Every check below that expects a
/// 4xx or an empty list is proving something is UNREACHABLE, and every bug
/// that has reached the owner's device was a scoping failure. A suite that
/// only proves features work would have passed while none of them did.
///
/// Read-only except where noted, and every write cleans up after itself.
void main() {
  Future<Session?> role(String r) => Session.forRole(r);

  void needs(String r, String name, Future<void> Function(Session s) body) {
    test(name, () async {
      final s = await role(r);
      if (s == null) {
        markTestSkipped('no $r account in .env.local');
        return;
      }
      await body(s);
    });
  }

  group('the catalogue is open, the shelf is not (103)', () {
    needs('member', 'a member can read the catalogue', (s) async {
      // ⚠️ THE TEST SEEDS ITS OWN BOOK, AND HAS TO.
      //
      // `books` is EMPTY in this project: library uploads wrote to a bucket
      // whose name PostgREST could not address, so nothing was ever shelved
      // until patch 143 fixed the name. Against an empty table this check was
      // failing on its premise, not on the permission it names.
      //
      // Reading production content would be no better. PostgREST answers 200
      // with `[]` whether the rows are absent or RLS hid them, so the ONLY way
      // to tell "a member may read" from "there was nothing to read" is to put
      // a known row there and go looking for that row specifically.
      final librarian = await role('library');
      if (librarian == null) {
        markTestSkipped('no library account to shelve a book with');
        return;
      }
      final created = await librarian.post(
          'books', {'title': 'integration probe — catalogue read'},
          returning: true);
      expect(created.statusCode, 201, reason: created.body);
      final id = (jsonDecode(created.body) as List).first['id'] as String;
      addTearDown(() => librarian.delete('books?id=eq.$id'));

      expect(await s.rows('books_availability?select=id&id=eq.$id'), isNotEmpty,
          reason: 'A book the librarian just shelved is invisible to a '
              'member. 103 opened the catalogue to everyone; if that SELECT '
              'policy went missing the whole library is dark.');
    });

    needs('member', 'a member CANNOT write a book', (s) async {
      final r = await s.post('books', {'title': 'integration probe'});
      expect(r.statusCode, greaterThanOrEqualTo(400),
          reason: '103 split a FOR ALL policy into three write policies. If '
              'one went missing, members can write the catalogue.');
    });
  });

  group('walls', () {
    /// `PGRST201`. `wall_post_responses` holds foreign keys to both
    /// `wall_posts` and `profiles` with those two columns as its primary key,
    /// so PostgREST sees two paths and refuses the WHOLE query. Every wall in
    /// the app went dark, and one tab stayed dark for weeks after the fix
    /// because its query lived in a screen file.
    needs('member', 'the hinted embed works and the bare one still does not',
        (s) async {
      final hinted = await s.get(
          'wall_posts?select=*,profiles!wall_posts_posted_by_fkey(full_name)&limit=3');
      expect(hinted.statusCode, 200);

      final bare =
          await s.get('wall_posts?select=*,profiles(full_name)&limit=3');
      expect(bare.statusCode, 300,
          reason: 'if this ever returns 200 the ambiguity is gone and the FK '
              'hints could be simplified — until then they are load-bearing');
      expect(bare.body, contains('PGRST201'));
    });

    /// The bug the owner watched happen on screen. `.upsert()` compiles to
    /// `ON CONFLICT DO UPDATE SET` every payload column, and `99u` grants
    /// UPDATE on `response` alone — so even a FIRST answer was refused.
    needs('member', 'answer, change the answer, withdraw', (s) async {
      final posts =
          await s.rows('wall_posts?select=id,asks_rsvp&asks_rsvp=is.true&limit=1');
      if (posts.isEmpty) {
        markTestSkipped('no post asking for an RSVP is visible to this member');
        return;
      }
      final postId = posts.first['id'] as String;

      Future<void> cleanup() =>
          s.delete('wall_post_responses?post_id=eq.$postId&user_id=eq.${s.uid}');
      await cleanup();
      addTearDown(cleanup);

      final first = await s.post('wall_post_responses',
          {'post_id': postId, 'user_id': s.uid, 'response': 'yes'});
      expect(first.statusCode, 201,
          reason: 'the FIRST answer is what used to fail with 42501');

      // Changing an answer clashes on the primary key and falls back to
      // updating the one column the grant allows.
      final clash = await s.post('wall_post_responses',
          {'post_id': postId, 'user_id': s.uid, 'response': 'late'});
      expect(clash.statusCode, 409);

      final update = await s.patch(
          'wall_post_responses?post_id=eq.$postId&user_id=eq.${s.uid}',
          {'response': 'late'});
      expect(update.statusCode, anyOf(200, 204));

      final withdraw = await s
          .delete('wall_post_responses?post_id=eq.$postId&user_id=eq.${s.uid}');
      expect(withdraw.statusCode, anyOf(200, 204));
    });

    /// A member may answer. A member may not POST — `99u` narrowed the pocket
    /// wall after it let anyone post, and `mayPostToWall()` mirrors it.
    needs('member', 'a member CANNOT post to a wall', (s) async {
      final r = await s.post('wall_posts', {
        'posted_by': s.uid,
        'wall_type': 'circle',
        'content': 'integration probe',
      });
      expect(r.statusCode, greaterThanOrEqualTo(400));
    });
  });

  group('privacy rules that have a check in the SQL', () {
    /// `99z` §6 fails the patch if a second SELECT policy appears on
    /// `prayer_log`. This is the same rule asked of the running database.
    needs('member', 'prayer is own-rows-only, and ticks are append-only',
        (s) async {
      final today = DateTime.now().toIso8601String().split('T').first;

      Future<void> cleanup() => s.delete(
          'prayer_log?user_id=eq.${s.uid}&prayed_on=eq.$today&prayer=eq.fajr');
      await cleanup();
      addTearDown(cleanup);

      final tick = await s.post('prayer_log',
          {'user_id': s.uid, 'prayer': 'fajr', 'prayed_on': today});
      expect(tick.statusCode, anyOf(201, 409),
          reason: 'a tick is an insert; UPDATE is deliberately revoked');

      final mine = await s.rows('prayer_log?select=user_id&limit=50');
      expect(mine.every((r) => r['user_id'] == s.uid), isTrue,
          reason: 'a second SELECT policy on prayer_log would leak another '
              "member's prayers — 99z §6 exists to prevent exactly this");

      final untick = await s.delete(
          'prayer_log?user_id=eq.${s.uid}&prayed_on=eq.$today&prayer=eq.fajr');
      expect(untick.statusCode, anyOf(200, 204));
    });

    /// Rule 16. The Nazim receives NOTHING from this table — deliberately, so
    /// that approving into a circle stays the In-Charge's decision.
    needs('nazim', 'the Nazim cannot read join requests', (s) async {
      expect(await s.rows('circle_join_requests?select=id'), isEmpty);
    });

    /// Rule 21. `necki_points` is private, and the view does not expose it.
    /// ⚠️ RE-AIMED IN PATCH 164. This asked `circle_leaderboard()`, which has
    /// been deleted — a duplicate member ranking that nothing rendered. Asking
    /// a function the app does not use proved nothing about the board a member
    /// actually opens, so it now asks all three of the real ones.
    needs('member', 'no board carries a points column', (s) async {
      var checked = 0;
      for (final fn in const [
        'leaderboard_members',
        'leaderboard_circles',
        'leaderboard_pockets',
      ]) {
        final rows = await s.rpc(fn) as List;
        if (rows.isEmpty) continue;
        expect((rows.first as Map).keys, isNot(contains('necki_points')),
            reason: '$fn leaks necki_points — CLAUDE.md rule 21');
        checked++;
      }
      if (checked == 0) {
        markTestSkipped('no board returned a row for this member');
      }
    });
  });

  group('placement', () {
    /// The lockout. `approve()` used to insert an `org_members` row and mark
    /// the request approved without setting `profiles.circle_id` — and it
    /// could not, because clients are granted three columns on `profiles`.
    /// Approved members sat on `/waiting` forever.
    needs('circle', 'every approved request has a placed member', (s) async {
      final approved = await s
          .rows('circle_join_requests?select=requester_id&status=eq.approved');
      if (approved.isEmpty) {
        markTestSkipped('no approved requests in this project');
        return;
      }

      final ids = approved.map((r) => r['requester_id']).join(',');
      final profiles =
          await s.rows('profiles?select=id,circle_id&id=in.($ids)');

      final stranded =
          profiles.where((p) => p['circle_id'] == null).map((p) => p['id']);
      expect(stranded, isEmpty,
          reason: 'these profiles were approved but never placed — they are '
              'stuck on /waiting and the app will not say why');
    });

    /// `108`. Moving somebody between circles used to update `profiles` and
    /// leave their `org_members` row behind, so the old circle's roster still
    /// listed them, the new one did not, and attendance counted them into the
    /// wrong circle's Rudad.
    ///
    /// Found because the owner made `roofka2` Circle In-Charge of makki and
    /// their roster row still said jama.
    needs('nazim', 'no roster row contradicts its own profile', (s) async {
      final members = await s.rows(
          'org_members_view?select=full_name,profile_id,circle_id,pocket_id&profile_id=not.is.null');
      if (members.isEmpty) {
        markTestSkipped('no account-holding members on any roster');
        return;
      }

      final ids = members.map((m) => m['profile_id']).join(',');
      final profiles =
          await s.rows('profiles?select=id,circle_id,pocket_id&id=in.($ids)');
      final byId = {for (final p in profiles) p['id']: p};

      // ⚠️ ONLY UNAMBIGUOUS PLACEMENTS, matching `108` §2 exactly.
      //
      // A profile carrying BOTH a circle and a pocket cannot be judged from
      // here: it is correct for a Pocket In-Charge, who belongs to the circle
      // their pocket sits in, and a leftover for anybody else — because
      // `assign_role()` writes `COALESCE(p_pocket_id, pocket_id)` and so can
      // never clear a scope once it is set. Flagging those would make this
      // test permanently red over data that is not wrong.
      final drifted = <String>[];
      for (final m in members) {
        final p = byId[m['profile_id']];
        if (p == null) continue;

        final hasCircle = p['circle_id'] != null;
        final hasPocket = p['pocket_id'] != null;
        if (hasCircle && hasPocket) continue; // ambiguous — 108 §3.2a lists it

        if (hasPocket && m['pocket_id'] != p['pocket_id']) {
          drifted.add('${m['full_name']} (pocket)');
        } else if (hasCircle && m['circle_id'] != p['circle_id']) {
          drifted.add('${m['full_name']} (circle)');
        }
      }

      expect(drifted, isEmpty,
          reason: 'these people are on one roster and their profile says '
              'another. Attendance and rank counts follow the roster, so they '
              "are being counted into the wrong circle's Rudad.");
    });
  });

  group('markaz is not an expense (105)', () {
    needs('finance', 'a Markaz expense is redirected, not stored twice',
        (s) async {
      const marker = 'integration probe — markaz redirect';

      // ⚠️ NOT A HARDCODED MONTH. This test named 2026-8, and the moment that
      // month was closed on the live database it started failing with
      // "Month 2026-8 is closed" — a red test that says nothing about the
      // thing under test, which is patch 105's redirect. A month nobody has
      // reached yet cannot have been closed by anybody.
      final open = DateTime(DateTime.now().year + 1, 1, 15);
      final openDate =
          '${open.year}-${open.month.toString().padLeft(2, '0')}-15';

      Future<void> cleanup() async {
        await s.delete(
            'markaz_submissions?description=eq.${Uri.encodeComponent(marker)}');
        await s
            .delete('expenses?description=eq.${Uri.encodeComponent(marker)}');
      }

      await cleanup();
      addTearDown(cleanup);

      final r = await s.post(
        'expenses',
        {
          'expense_source': 'finance_direct',
          'logged_by': s.uid,
          'amount': 1,
          'description': marker,
          'category': 'Markaz',
          'year': open.year,
          'month': open.month,
          'expense_date': openDate,
          'submitted_to_finance': true,
        },
        returning: true,
      );
      expect(r.statusCode, 201, reason: r.body);

      // ⚠️ ZERO ROWS RETURNED. The BEFORE trigger returns NULL, so no expense
      // row exists. `.single()` treats that as a fault and throws PGRST116 —
      // which is why `logDirectExpense` uses `.maybeSingle()`.
      expect((jsonDecode(r.body) as List), isEmpty);

      expect(
          await s.rows(
              'expenses?select=id&description=eq.${Uri.encodeComponent(marker)}'),
          isEmpty,
          reason: 'a Markaz row left in expenses AND in markaz_submissions is '
              'money subtracted twice from the carry-forward');

      expect(
          await s.rows(
              'markaz_submissions?select=amount&description=eq.${Uri.encodeComponent(marker)}'),
          hasLength(1));
    });
  });

  // ── BUILD_18 item 10a ─────────────────────────────────────────────────────
  //
  // The owner reported being able to edit somebody else's RSVP answer. Two
  // passes over `wall_provider.respond()` found no code path that writes
  // another person's row — it filters on `user_id = me` and the column grant
  // allows only `response`. So either the report is about the UI showing a
  // shared-looking control, or `wall_rsvp_update` on the LIVE database is not
  // what the file says it is. Reading the file again cannot tell the two
  // apart; only the database can.
  //
  // ⚠️ THIS TEST PROVES A REFUSAL, so it must fail loudly if the row it aims
  // at does not exist — a PATCH that matches nothing returns 204 and would
  // otherwise read as "correctly refused".
  group('an RSVP belongs to the person who gave it (10a)', () {
    needs('member', "a member cannot rewrite somebody else's answer", (s) async {
      final others = await s.rows(
          'wall_post_responses?select=post_id,user_id,response'
          '&user_id=neq.${s.uid}&limit=1');

      if (others.isEmpty) {
        markTestSkipped(
            'nobody else has answered a post this member can see — nothing to '
            'attempt, and a green tick here would be meaningless');
        return;
      }

      final row = others.first;
      final was = row['response'] as String;
      final flipped = was == 'no' ? 'yes' : 'no';

      final target = 'post_id=eq.${row['post_id']}'
          '&user_id=eq.${row['user_id']}';

      Future<List<dynamic>> current() =>
          s.rows('wall_post_responses?select=response&$target');

      // ⚠️ ALL THREE ROUTES, NOT JUST UPDATE. The first version of this test
      // tried `PATCH` alone and passed, and item 10a was closed on it — while
      // the owner went on reporting the bug. A policy set can be right for one
      // verb and wrong for another, and the app's own `respond()` reaches this
      // table by insert, by update AND by delete.
      final patched = await s.patch(
          'wall_post_responses?$target', {'response': flipped});
      expect((await current()).first['response'], was,
          reason: "another member's answer was REWRITTEN. HTTP "
              '${patched.statusCode}');

      // A crafted insert under somebody else's id. `wall_rsvp_insert` has
      // WITH CHECK (user_id = auth.uid()), so this must be refused outright
      // rather than silently upserting over them.
      final inserted = await s.post('wall_post_responses', {
        'post_id': row['post_id'],
        'user_id': row['user_id'],
        'response': flipped,
      });
      expect(inserted.statusCode, greaterThanOrEqualTo(400),
          reason: "a member inserted an answer AS somebody else. HTTP "
              '${inserted.statusCode}');
      expect((await current()).first['response'], was,
          reason: "another member's answer changed via insert");

      // Withdrawing somebody else's answer is the same harm as changing it —
      // they vanish from the In-Charge's count without ever saying so.
      final deleted = await s.delete('wall_post_responses?$target');
      expect(await current(), isNotEmpty,
          reason: "another member's answer was DELETED. HTTP "
              '${deleted.statusCode}');
    });
  });
}
