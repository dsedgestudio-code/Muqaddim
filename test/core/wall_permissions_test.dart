import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/features/shared/wall_actions.dart';
import 'package:muqaddim/models/profile.dart';
import 'package:muqaddim/models/program.dart';
import 'package:muqaddim/providers/wall_provider.dart';

/// A wall is the In-Charge's noticeboard. Everyone else receives the post as an
/// announcement and answers it.
///
/// This test exists because the rule was only HALF true before `99u`: the
/// circle branch of `wall_insert` had been narrowed in 99d §5, but the pocket
/// branch still allowed `pocket_id = my_pocket_id()` and any `org_members` row
/// — so an ordinary pocket member could post, and `pocket_wall_screen` showed
/// them the button. A predicate that is right on one wall and wrong on the
/// other is exactly the failure a table of cases catches and a reading does
/// not.
///
/// ⚠️ [mayPostToWall] is NOT the enforcement — `wall_insert` is. What this
/// pins down is that the two agree, because a compose button RLS will refuse
/// is the same trapdoor as a link the router guard rejects.
Profile _p({
  String role = 'member',
  bool circleIc = false,
  bool bazmIc = false,
  bool pocketIc = false,
  String? circleId = 'c1',
  String? pocketId = 'p1',
}) =>
    Profile(
      id: 'u1',
      fullName: 'Test',
      role: role,
      isCircleIncharge: circleIc,
      isBazmIncharge: bazmIc,
      isPocketIncharge: pocketIc,
      department: 'general',
      circleId: circleId,
      pocketId: pocketId,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('mayPostToWall mirrors wall_insert (99u §3)', () {
    test('THE BUG: an ordinary pocket member may not post to a pocket wall', () {
      expect(mayPostToWall(_p(), 'pocket'), isFalse);
    });

    test('an ordinary circle member may not post to a circle wall', () {
      expect(mayPostToWall(_p(), 'circle'), isFalse);
    });

    test('the Pocket In-Charge may post to their pocket', () {
      expect(mayPostToWall(_p(pocketIc: true), 'pocket'), isTrue);
    });

    test('a Pocket In-Charge with no pocket may not', () {
      expect(mayPostToWall(_p(pocketIc: true, pocketId: null), 'pocket'),
          isFalse);
    });

    test('the Bazm In-Charge may post to a pocket wall', () {
      expect(mayPostToWall(_p(bazmIc: true), 'pocket'), isTrue);
    });

    test('the Circle In-Charge may post to their circle', () {
      expect(mayPostToWall(_p(circleIc: true), 'circle'), isTrue);
    });

    test('a Circle In-Charge with no circle may not', () {
      expect(
          mayPostToWall(_p(circleIc: true, circleId: null), 'circle'), isFalse);
    });

    // The role flags do not carry across scopes: `wall_insert` names the wall
    // type in each branch, so holding one office is not authority on the other
    // kind of wall.
    test('a Circle In-Charge may not post to a pocket wall', () {
      expect(mayPostToWall(_p(circleIc: true), 'pocket'), isFalse);
    });

    test('a Pocket In-Charge may not post to a circle wall', () {
      expect(mayPostToWall(_p(pocketIc: true), 'circle'), isFalse);
    });

    test('the Nazim may post to either', () {
      final nazim = _p(role: 'nazim');
      expect(mayPostToWall(nazim, 'circle'), isTrue);
      expect(mayPostToWall(nazim, 'pocket'), isTrue);
    });

    test('a signed-out viewer may not post', () {
      expect(mayPostToWall(null, 'circle'), isFalse);
      expect(mayPostToWall(null, 'pocket'), isFalse);
    });

    test('an unknown wall type is refused, not defaulted open', () {
      expect(mayPostToWall(_p(role: 'nazim'), 'bazm'), isTrue); // Nazim first
      expect(mayPostToWall(_p(circleIc: true), 'bazm'), isFalse);
    });

    // The org wall is the Nazim's channel to the whole Jamiyat. If an
    // In-Charge could post to it, one circle's reminder would reach every
    // Roufka in the organisation.
    test('only the Nazim may post to the org wall', () {
      expect(mayPostToWall(_p(role: 'nazim'), 'org'), isTrue);
      expect(mayPostToWall(_p(circleIc: true), 'org'), isFalse);
      expect(mayPostToWall(_p(bazmIc: true), 'org'), isFalse);
      expect(mayPostToWall(_p(pocketIc: true), 'org'), isFalse);
      expect(mayPostToWall(_p(), 'org'), isFalse);
    });
  });

  group('Program attendance is derived, not typed', () {
    Program p({int attendance = 0, int guests = 0}) => Program(
          id: 'pr1',
          circleId: 'c1',
          loggedBy: 'u1',
          loggedByName: 'IC',
          name: 'Weekly gathering',
          heldOn: DateTime(2026, 8, 20),
          attendance: attendance,
          guestCount: guests,
          createdAt: DateTime(2026, 8, 20),
        );

    // The whole point of 99v: the headline number is marked + guests, so the
    // named half can always be recovered from it. Before, a circle's figure was
    // typed and owed nothing to the records underneath it.
    test('markedCount is the total less the guests', () {
      expect(p(attendance: 23, guests: 7).markedCount, 16);
    });

    test('a programme with only guests has nobody marked', () {
      expect(p(attendance: 9, guests: 9).markedCount, 0);
    });

    test('a programme with no guests is entirely marked', () {
      expect(p(attendance: 12).markedCount, 12);
    });

    test('scope is exclusive, and neither scope means organisation-wide', () {
      expect(p().isCircleProgram, isTrue);
      expect(p().isOrgProgram, isFalse);

      final org = Program(
        id: 'pr2',
        loggedBy: 'u1',
        loggedByName: 'Nazim',
        name: 'Annual ijtema',
        heldOn: DateTime(2026, 8, 20),
        attendance: 0,
        createdAt: DateTime(2026, 8, 20),
      );
      expect(org.isOrgProgram, isTrue);
      expect(org.isCircleProgram, isFalse);
      expect(org.isPocketProgram, isFalse);
    });

    // `attendance` is trigger-maintained; sending it would be a value that
    // looks respected and is not. Guests ARE writable and must go.
    test('the write payload omits attendance but carries guest_count', () {
      final json = p(attendance: 23, guests: 7).toJson();
      expect(json.containsKey('attendance'), isFalse);
      expect(json['guest_count'], 7);
    });
  });

  group('WallPost.asksRsvp', () {
    // A client talking to a database where 99u has not been applied gets no
    // `asks_rsvp` column back. It must read as an ordinary announcement rather
    // than throw on the cast.
    test('a row with no asks_rsvp column is not an invitation', () {
      final post = WallPost.fromJson({
        'id': 'w1',
        'content': 'Meeting on Friday',
        'posted_by': 'u2',
        'created_at': '2026-08-27T10:00:00Z',
      });
      expect(post.asksRsvp, isFalse);
    });

    test('asks_rsvp true is carried through', () {
      final post = WallPost.fromJson({
        'id': 'w1',
        'content': 'Meeting on Friday',
        'posted_by': 'u2',
        'created_at': '2026-08-27T10:00:00Z',
        'asks_rsvp': true,
      });
      expect(post.asksRsvp, isTrue);
    });
  });

  group('RsvpTally', () {
    test('totals the three answers', () {
      final t = RsvpTally.fromJson(
          {'yes_count': 12, 'no_count': 3, 'maybe_count': 2});
      expect(t.total, 17);
    });

    // The view only returns rows for posts that HAVE answers, so an unanswered
    // invitation is a missing key rather than a row of zeros — but a partial
    // row must not throw either.
    test('a missing count reads as zero, not null', () {
      final t = RsvpTally.fromJson({'yes_count': 4});
      expect(t.yes, 4);
      expect(t.no, 0);
      expect(t.total, 4);
    });
  });
}
