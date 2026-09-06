@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'harness.dart';

/// Numbers the database computes, and files the app uploads.
///
/// ⚠️ THIS FILE WRITES. It creates one throwaway programme, marks one person
/// present, reads the total back, and deletes everything it made —
/// `attendance_records` is `ON DELETE CASCADE` from `programs`, so removing
/// the programme removes the marks with it. Nothing here is a figure anybody
/// would mistake for real: one programme named as a probe, no money, no
/// members, no Rudad.
void main() {
  void needs(String r, String name, Future<void> Function(Session s) body) {
    test(name, () async {
      final s = await Session.forRole(r);
      if (s == null) {
        markTestSkipped('no $r account in .env.local');
        return;
      }
      await body(s);
    });
  }

  group('attendance is derived (99v)', () {
    /// The rule: `attendance = marked records + guest_count`, forced by
    /// triggers. A `BEFORE` trigger overwrites whatever the client sends, and
    /// an `AFTER` trigger on `attendance_records` recomputes it on every mark.
    ///
    /// This is also the check behind removing the client-side write in
    /// `pocket_ic_provider` — that write counted marked members ONLY, so a
    /// gathering with guests under-reported itself into the Rudad.
    needs('pocket', 'the client cannot type an attendance figure', (s) async {
      const marker = 'integration probe — derived attendance';

      final me = (await s.rows('profiles?select=pocket_id&id=eq.${s.uid}'));
      final pocketId = me.isEmpty ? null : me.first['pocket_id'];
      if (pocketId == null) {
        markTestSkipped('this account runs no pocket');
        return;
      }

      // Sent deliberately wrong. The BEFORE trigger must discard it.
      final created = await s.post(
        'programs',
        {
          'name': marker,
          'held_on': DateTime.now().toIso8601String().split('T').first,
          'logged_by': s.uid,
          'pocket_id': pocketId,
          // Required since patch 129: 'org' (the default) with a pocket_id
          // set violates `programs_scope_matches_ids`. Omitting it is exactly
          // the bug this suite caught in the two app-side row builders.
          'scope': 'pocket',
          'attendance': 999,
          'guest_count': 2,
        },
        returning: true,
      );
      expect(created.statusCode, 201, reason: created.body);

      final programId = (jsonDecode(created.body) as List).first['id'] as String;
      addTearDown(() => s.delete('programs?id=eq.$programId'));

      var row = (await s.rows('programs?select=attendance&id=eq.$programId'))
          .first['attendance'];
      expect(row, 2,
          reason: 'the client sent 999 with 2 guests and no marks. The '
              'BEFORE trigger must have replaced it with marked + guests = 2. '
              'Anything else means programs.attendance is client-writable '
              'again and every headline figure can be typed.');

      // Mark one real person present, and let the AFTER trigger recompute.
      final members = await s
          .rows('org_members_view?select=id&pocket_id=eq.$pocketId&limit=1');
      if (members.isEmpty) {
        markTestSkipped('no members in this pocket to mark');
        return;
      }

      final marked = await s.post('attendance_records', {
        'entity_type': 'org_member',
        'entity_id': members.first['id'],
        'program_id': programId,
        'marked_by': s.uid,
      });
      expect(marked.statusCode, 201, reason: marked.body);

      row = (await s.rows('programs?select=attendance&id=eq.$programId'))
          .first['attendance'];
      expect(row, 3,
          reason: 'one mark plus two guests. If this reads 1, guest_count has '
              'been dropped from the derivation and every circle programme '
              'with guests under-reports itself into the Rudad.');
    });
  });

  group('storage', () {
    /// Uploads take BYTES. `dart:io`'s `File` is a stub on web — it compiles
    /// and throws at runtime, which is how every upload in the app broke once.
    /// This proves the bucket and its policies accept a byte upload from the
    /// role that should be able to make one.
    needs('member', 'a member can upload their own avatar and remove it',
        (s) async {
      final path = '${s.uid}/integration-probe.png';

      // A one-pixel PNG. Small enough to be free, real enough to be a file.
      final png = Uint8List.fromList(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));

      Future<void> cleanup() => http.delete(
            Uri.parse('${s.url}/storage/v1/object/avatars/$path'),
            headers: s.headers,
          );
      addTearDown(cleanup);

      final up = await http.post(
        Uri.parse('${s.url}/storage/v1/object/avatars/$path'),
        headers: {
          'apikey': s.anonKey,
          'Authorization': 'Bearer ${s.token}',
          'Content-Type': 'image/png',
          'x-upsert': 'true',
        },
        body: png,
      );
      expect(up.statusCode, anyOf(200, 201),
          reason: 'avatar upload refused: ${up.body}\n'
              'The path must lead with the uid — the storage policy compares '
              'the first folder segment against auth.uid().');
    });

    /// The mirror image, and the more important half: a member must NOT be
    /// able to write where only Finance may.
    needs('member', 'a member CANNOT write to finance-reports (106)', (s) async {
      final up = await http.post(
        Uri.parse('${s.url}/storage/v1/object/finance-reports/probe.txt'),
        headers: {
          'apikey': s.anonKey,
          'Authorization': 'Bearer ${s.token}',
          'Content-Type': 'text/plain',
        },
        body: 'probe',
      );
      expect(up.statusCode, greaterThanOrEqualTo(400),
          reason: 'the monthly statement bucket is Finance-write and '
              'Nazim/Finance-read. A member writing here would mean the '
              "organisation's books are open to everyone.");
    });
  });
}
