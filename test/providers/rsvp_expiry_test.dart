import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/providers/wall_provider.dart';

WallPost _post({DateTime? heldOn}) => WallPost(
      id: 'p1',
      content: 'Monthly gathering',
      imageUrl: null,
      authorId: 'u1',
      authorName: 'In-Charge',
      authorAvatarUrl: null,
      postedAt: DateTime(2026, 1, 1),
      editedAt: null,
      asksRsvp: true,
      programId: 'prog1',
      programName: 'Monthly gathering',
      programHeldOn: heldOn,
    );

/// An invitation to a gathering that has happened — BUILD_18 item 10a.
///
/// ⚠️ THE OWNER FOUND THIS BY TAPPING AROUND. He opened the wall, scrolled to
/// old posts and tapped "I'll be there" at random — and every tap recorded a
/// real answer against a gathering already held, into the shared tally the
/// In-Charge reads as expected attendance.
///
/// It had been reported as "anyone can edit another person's confirmation",
/// which sent two investigations after an RLS bug that does not exist: the
/// database refuses a member every route to somebody else's row, proven live.
/// The actual harm was that the app let *anyone* pollute a count that everybody
/// sees, on an invitation that should have closed.
void main() {
  final today = DateTime.now();

  test('a gathering held today is still open all day', () {
    // Somebody deciding at noon whether they can make the evening is the
    // normal case, not an edge case.
    expect(_post(heldOn: today).invitationClosed, isFalse);
  });

  test('a gathering held yesterday is closed', () {
    expect(
      _post(heldOn: today.subtract(const Duration(days: 1))).invitationClosed,
      isTrue,
    );
  });

  test('a future gathering is open', () {
    expect(
      _post(heldOn: today.add(const Duration(days: 7))).invitationClosed,
      isFalse,
    );
  });

  test('the comparison is by DAY, not by instant', () {
    // A programme dated today at 00:00 must not read as "past" merely because
    // the clock is now 14:00. `held_on` is a DATE column, so it always parses
    // to midnight — comparing instants would close every invitation the moment
    // its own day began.
    final midnightToday = DateTime(today.year, today.month, today.day);
    expect(_post(heldOn: midnightToday).invitationClosed, isFalse,
        reason: 'comparing instants rather than days closes an invitation on '
            'the morning of the gathering it is inviting people to');
  });

  test('an ordinary announcement never expires', () {
    // No programme attached — "Aanat is due on the 5th" with an RSVP box is a
    // standing question, and nothing about it becomes stale on a date.
    expect(_post().invitationClosed, isFalse);
  });
}
