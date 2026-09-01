import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/shared/role_shell.dart';
import 'package:muqaddim/models/achievement.dart';
import 'package:muqaddim/providers/member_provider.dart';

/// BUILD_18 item 23 — the same badge celebrated on every sign-in.
///
/// ⚠️ THE TESTS THIS FILE REPLACES ALL PASSED WHILE THE BUG SHIPPED, TWICE.
/// They tested `achievementsToCelebrate(seen, earnedIds)`, a pure function
/// over a set the DEVICE kept. It was correct. The bug was that the set did
/// not survive — a reinstall, cleared app data, a Hive write that never
/// flushed, or a second phone each reset it to empty, and every one of those
/// is invisible to a unit test that hands the function its inputs directly.
///
/// So the fix moved the answer to the database (`110`), and these tests check
/// the thing that is now true: an award carries its own "already celebrated"
/// flag, and the app plays exactly the ones that do not.
void main() {
  group('uncelebrated', () {
    test('plays a brand-new award', () {
      expect(_names(uncelebrated([_a('first-step', celebrated: false)])),
          ['first-step']);
    });

    test('plays nothing when every award is already celebrated', () {
      expect(
        uncelebrated([_a('a'), _a('b'), _a('c')]),
        isEmpty,
      );
    });

    test('plays only the new one among old ones', () {
      expect(
        _names(uncelebrated([_a('new', celebrated: false), _a('old')])),
        ['new'],
      );
    });

    test('a full shelf on a new device is silent', () {
      // This is the case the old code special-cased in Dart ("a fresh device
      // is not a parade") and that `110`'s backfill now settles once: awards
      // that predate the patch come back with celebrated_at set, so signing in
      // somewhere new returns a shelf that shows nothing.
      expect(uncelebrated(List.generate(11, (i) => _a('badge$i'))), isEmpty);
    });

    test('orders oldest first, because the query is newest first', () {
      // Someone who earns three at once should see them in the order they
      // actually reached them.
      expect(
        _names(uncelebrated([
          _a('third', celebrated: false),
          _a('second', celebrated: false),
          _a('first', celebrated: false),
        ])),
        ['first', 'second', 'third'],
      );
    });

    test('empty in, empty out', () {
      expect(uncelebrated(const []), isEmpty);
    });
  });

  test('an award defaults to celebrated when the column is absent', () {
    // Defensive, and it is the safe direction: a row read before `110` is
    // applied has no `celebrated_at`, and defaulting to "already shown" means
    // the failure mode is a missed celebration rather than the eleven-overlay
    // parade this whole item is about.
    expect(
      EarnedAchievement(achievement: _ach('x'), earnedAt: DateTime(2026))
          .celebrated,
      isTrue,
    );
  });
}

List<String> _names(List<EarnedAchievement> a) =>
    [for (final e in a) e.achievement.id];

EarnedAchievement _a(String id, {bool celebrated = true}) => EarnedAchievement(
      achievement: _ach(id),
      earnedAt: DateTime(2026, 8, 29),
      celebrated: celebrated,
    );

Achievement _ach(String id) => Achievement(
      id: id,
      code: id,
      name: id,
      description: null,
      icon: null,
      points: 0,
      isMajor: false,
    );
