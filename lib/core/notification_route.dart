import '../app/router.dart';
import '../models/profile.dart';

/// Where a tapped notification should take this reader, or null to stay put.
///
/// ── WHY THIS IS A PURE FUNCTION ───────────────────────────────────────────
///
/// Every input is data: the message payload and the profile. Keeping it out of
/// `PushService` (which is static and has no profile) and out of `App` (which
/// cannot be tested without pumping the whole app) means the one part with
/// real decisions in it can be checked directly — including the cases that are
/// hardest to reach by hand, like a Rufqa tapping a Rudad reminder they should
/// never have received.
///
/// ── ⚠️ NULL IS A REAL ANSWER, NOT A GAP ───────────────────────────────────
///
/// Returning null opens the app and stops there, which is what tapping did for
/// every notification before this existed. That is the RIGHT outcome for a
/// type this role has no screen for.
///
/// Guessing would be worse than nothing. `isRouteAllowed` confines a profile
/// to its own dashboard root, so a wrong guess is not a slightly-off landing —
/// it is a redirect straight back to the dashboard, which reads as a
/// notification that does not work. bugv2 FEAT-B-01 was exactly that shape,
/// from exactly that kind of guess.
String? notificationRoute(Map<String, dynamic> data, Profile profile) {
  // FCM stringifies every value in a data payload, so `type` arrives as text
  // whatever the database column held.
  final type = data['type']?.toString();
  if (type == null || type.isEmpty) return null;

  switch (type) {
    // The year's private flashback. Shared by every role — the RPC behind it
    // reads `auth.uid()` — and it carries the year so a notification kept
    // since January still opens the year it was about.
    case 'year_in_review':
      final year = data['year']?.toString();
      return year == null || year.isEmpty
          ? Routes.yearInReview
          : '${Routes.yearInReview}?year=$year';

    // A report somebody filed for the Nazim to read. Nobody else has the
    // screen, and `isRouteAllowed` would refuse them the path.
    case 'problem_report':
      return profile.isNazim ? '${Routes.nazim}/problem-reports' : null;

    // The monthly Rudad. Three roles FILE one and each files it on their own
    // root; the Nazim RECEIVES them, which is a different screen. A Finance or
    // Library Rufqa files none — for them this is null rather than a guess.
    // The monthly Rudad. Three roles FILE one and each files it on their own
    // root; the Nazim RECEIVES them, which is a different screen. A Finance or
    // Library Rufqa files none — for them this is null rather than a guess.
    case 'rudad_reminder':
    case 'rudad_submitted':
      if (profile.isNazim) return '${Routes.nazim}/rudad';
      if (profile.isCircleIncharge) return '${Routes.circle}/rudad';
      if (profile.isBazmIncharge) return '${Routes.bazm}/rudad';
      if (profile.isPocketIncharge) return '${Routes.pocket}/rudad';
      return null;

    // Wall posts and RSVPs land on the wall the reader actually has.
    case 'wall_post':
    case 'wall_rsvp':
      if (profile.isNazim) return '${Routes.nazim}/wall';
      if (profile.isCircleIncharge) return '${Routes.circle}/wall';
      if (profile.isPocketIncharge) return '${Routes.pocket}/wall';
      if (profile.isMember) return '${Routes.member}/wall';
      return null;

    case 'circle_approved':
      if (profile.isCircleIncharge) return Routes.circle;
      return dashboardFor(profile);

    case 'member_transfer':
      if (profile.isNazim) return '${Routes.nazim}/members';
      if (profile.isCircleIncharge) return '${Routes.circle}/members';
      return null;

    case 'budget_extension':
      if (profile.isNazim) return '${Routes.nazim}/budgets';
      if (profile.isFinanceRoofka) return '${Routes.finance}/budgets';
      return null;

    // ⚠️ A NUDGE HAS NO SCREEN, AND THAT IS DELIBERATE. It is delivered as a
    // banner across the top of whatever the person is looking at — see
    // `RoleShell` — so the right destination is their own dashboard, where the
    // banner is waiting. Sending them anywhere else would navigate PAST it.
    case 'nudge':
      return dashboardFor(profile);

    // A recipient replied to a nudge. The Nazim opens the nudge screen to see
    // the replies.
    case 'nudge_reply':
      return profile.isNazim ? '${Routes.nazim}/nudge' : null;

    default:
      return null;
  }
}
