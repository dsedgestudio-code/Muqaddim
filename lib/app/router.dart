import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/auth/login_screen.dart';
import '../features/auth/onboarding/announcement_screen.dart';
import '../features/auth/onboarding/find_circle_screen.dart';
import '../features/auth/onboarding/find_halqa_screen.dart';
import '../features/auth/onboarding/hadith_screen.dart';
import '../features/auth/onboarding/register_account_screen.dart';
import '../features/auth/onboarding/register_name_screen.dart';
import '../features/auth/onboarding/welcome_screen.dart';
import '../features/bazm/add_pocket_member_screen.dart';
import '../features/bazm/bazm_dashboard.dart';
import '../features/bazm/bazm_expense_review.dart';
import '../features/bazm/bazm_more_screen.dart';
import '../features/bazm/bazm_pocket_detail.dart';
import '../features/bazm/bazm_pockets_screen.dart';
import '../features/circle/circle_dashboard.dart';
import '../features/circle/circle_join_requests_screen.dart';
import '../features/circle/circle_more_screen.dart';
import '../features/circle/circle_members_screen.dart';
import '../features/circle/circle_prayers_screen.dart';
import '../features/circle/circle_promotion_requests_screen.dart';
import '../features/circle/circle_programs_screen.dart';
import '../features/circle/circle_wall_screen.dart';
import '../features/nazim/budgets_screen.dart';
import '../features/nazim/add_nazim_screen.dart';
import '../features/nazim/audit_log_screen.dart';
import '../features/nazim/hand_over_screen.dart';
import '../features/nazim/nudge_composer_screen.dart';
import '../features/nazim/org_settings_screen.dart';
import '../features/nazim/weekly_challenge_screen.dart';
import '../features/nazim/problem_reports_screen.dart';
import '../features/nazim/circle_detail_screen.dart';
import '../features/nazim/heatmap_screen.dart';
import '../features/nazim/nazim_finance_screen.dart';
import '../features/nazim/nazim_library_screen.dart';
import '../features/nazim/nazim_bazm_screen.dart';
import '../features/nazim/declare_season_screen.dart';
import '../features/nazim/nazim_bazms_screen.dart';
import '../features/nazim/waiting_screen.dart';
import '../features/nazim/nazim_circles_screen.dart';
import '../features/nazim/nazim_dashboard.dart';
import '../features/nazim/nazim_members_screen.dart';
import '../features/nazim/circle_wall_view_screen.dart';
import '../features/nazim/circle_walls_screen.dart';
import '../features/nazim/flagged_expenses_screen.dart';
import '../features/nazim/nazim_more_screen.dart';
import '../features/nazim/nazim_programs_screen.dart';
import '../features/nazim/nazim_statements_screen.dart';
import '../features/nazim/nazim_wall_screen.dart';
import '../features/nazim/pocket_detail_screen.dart';
import '../features/finance/collection_screen.dart';
import '../features/finance/expense_detail_screen.dart';
import '../features/finance/finance_breakdown_screen.dart';
import '../features/finance/finance_budgets_screen.dart';
import '../features/finance/finance_charts_screen.dart';
import '../features/finance/finance_statement_screen.dart';
import '../features/finance/muawein_history_screen.dart';
import '../features/finance/finance_dashboard.dart';
import '../features/finance/finance_expenses_screen.dart';
import '../features/finance/finance_more_screen.dart';
import '../features/finance/month_close_screen.dart';
import '../features/finance/markaz_screen.dart';
import '../features/finance/zakat_screen.dart';
import '../features/finance/manage_collection_people.dart';
import '../features/library/book_detail_screen.dart';
import '../features/library/books_screen.dart';
import '../features/library/library_dashboard.dart';
import '../features/library/library_more_screen.dart';
import '../features/library/book_requests_screen.dart';
import '../features/library/loans_screen.dart';
import '../features/library/stock_screen.dart';
import '../features/member/member_honours_screen.dart';
import '../features/member/member_dashboard.dart';
import '../features/member/member_more_screen.dart';
import '../features/member/member_profile_screen.dart';
import '../features/member/member_wall_screen.dart';
import '../features/nazim/role_assignment_screen.dart';
import '../features/pocket/attendance_screen.dart';
import '../features/pocket/pocket_dashboard.dart';
import '../features/pocket/pocket_expenses_screen.dart';
import '../features/pocket/pocket_members_screen.dart';
import '../features/pocket/pocket_more_screen.dart';
import '../features/pocket/pocket_programs_screen.dart';
import '../features/pocket/pocket_wall_screen.dart';
import '../features/rudad/nazim_rudad_screen.dart';
import '../features/rudad/rudad_calibration_screen.dart';
import '../features/rudad/rudad_screen.dart';
import '../features/shared/prayer_history_screen.dart';
import '../features/shared/report_problem_screen.dart';
import '../core/islamic_calendar.dart';
import '../features/shared/office_orientation.dart';
import '../features/shared/season_greeting.dart';
import '../features/shared/year_in_review_screen.dart';
import '../features/shared/role_placeholder_screen.dart';
import '../features/shared/role_shell.dart';
import '../features/shared/leaderboard_screen.dart';
import '../features/shared/my_budget_screen.dart';
import '../features/shared/search_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/shared/tasks_screen.dart';
import '../features/utilities/islamic_date_screen.dart';
import '../features/utilities/prayer_times_screen.dart';
import '../features/utilities/qibla_screen.dart';
import '../features/utilities/utilities_screen.dart';
import '../features/guest/guest_dashboard.dart';
import '../features/ilaqa/ilaqa_dashboard.dart';
import '../features/shared/catalogue_screen.dart';
import '../features/waiting/waiting_dashboard.dart';
import '../models/profile.dart';
import '../providers/auth_provider.dart';
import '../features/shared/notifications_screen.dart';
import '../features/ilaqa/ilaqa_halqas_screen.dart';
import '../features/ilaqa/ilaqa_nazims_screen.dart';
import '../features/ilaqa/ilaqa_more_screen.dart';

part 'router.g.dart';

/// Route roots, one per role. Also the guard boundary: a signed-in user may
/// only enter their own root plus the shared routes in [_sharedPrefixes].
abstract final class Routes {
  /// The first two and a half seconds — S1.1. Held by the guard until the
  /// animation finishes, then unreachable for the rest of the process.
  static const splash = '/splash';

  static const login = '/login';
  static const onboarding = '/onboarding';
  static const waiting = '/waiting';

  /// The guest's home. Signed up, no circle wanted, never asked for one.
  static const guest = '/guest';

  /// The Nazim-e-Ilaqa. One screen, deliberately — see [IlaqaDashboard].
  static const ilaqa = '/ilaqa';

  /// The notification inbox. Pushed from the bell in [DashboardHeader], which
  /// is the one surface every role shares — see [NotificationBell].
  static const notifications = '/notifications';

  static const nazim = '/nazim';
  static const circle = '/circle';
  static const bazm = '/bazm';
  static const pocket = '/pocket';
  static const member = '/member';
  static const finance = '/finance';
  static const library = '/library';

  static const utilities = '/utilities';
  static const search = '/search';
  static const tasks = '/tasks';

  /// The catalogue, shared by every signed-in person. 103 opened it.
  static const books = '/books';

  /// Your own profile. Shared, not under `/member`.
  ///
  /// It lived at `/member/profile`, which made it unreachable for anybody whose
  /// dashboard is not `/member` — including the newly registered member on
  /// `/waiting`, whose profile picture and phone number are among the few
  /// things they CAN set while their request is pending. Editing your own name
  /// is not a member-role capability; `profiles` grants exactly
  /// `(full_name, phone, avatar_url)` on your own row and nothing else.
  static const profile = '/profile';

  /// Your own honours. Shared, and NOT under `/member` — SUGGESTIONS S9.2.
  ///
  /// A Circle In-Charge attends the programmes they run and earns the same
  /// badges for it, but `/member/honours` was refused to them by the guard, so
  /// the only role that could see its own record was the one without a
  /// responsibility. Everything on the screen is the viewer's own.
  static const honours = '/honours';

  /// The three boards. Shared, and NOT under `/member` — same reasoning as
  /// [honours] just above: the Circles board is org-wide and every member can
  /// see where their own circle stands on it, but so can the Circle In-Charge
  /// who runs that circle, the Bazm In-Charge whose pockets are the other
  /// board, and Finance. Nesting this under `/member` would refuse it to
  /// every one of them via `isRouteAllowed`, exactly as `/member/honours` once
  /// did to everybody who was not a plain member.
  static const leaderboard = '/leaderboard';

  /// Shared by every role. See `ReportProblemScreen` for why it is not
  /// scoped to the people who could plausibly fix something.
  static const reportProblem = '/report-problem';

  /// Your own prayer record, a month at a time. Shared: every role prays.
  static const prayers = '/prayers';

  /// The year-end ceremony. Shared: every role has a year.
  static const yearInReview = '/year-in-review';

  /// The orientation shown once on taking an office. Shared for the same
  /// reason as the year: `my_office_overview()` reads `auth.uid()`, so the
  /// route cannot open anybody's seat but the caller's own.
  static const officeOrientation = '/office-orientation';

  /// The once-a-season greeting. Takes the season as a path segment so the
  /// screen is reachable and testable without a provider behind it.
  static const seasonGreeting = '/season-greeting';
}

/// Reachable by any signed-in user regardless of role.
const _sharedPrefixes = <String>[
  Routes.utilities,
  Routes.waiting,
  Routes.guest,
  Routes.profile,
  // BUILD_16 §1. Shared because every role searches, and safe because the
  // search providers scope their own results by role — see search_provider.
  Routes.search,
  // BUILD_16 §4. Shared for the same reason: `tasks_select` scopes what comes
  // back, so a member reaching this path sees only their own.
  Routes.tasks,
  // 103 — a book is not a privilege of membership.
  Routes.books,
  // S9.2 — your own badges are yours whatever you hold.
  Routes.honours,
  // Circles and pockets are org-wide boards, not a member privilege — see
  // Routes.leaderboard.
  Routes.leaderboard,
  // ⚠️ THESE TWO WERE REGISTERED AS SHARED AND NEVER LISTED HERE, WHICH MADE
  // BOTH OF THEM DEAD BUTTONS FOR EVERY ROLE INCLUDING THE NAZIM.
  //
  // `isRouteAllowed` admits a profile to its own `dashboardFor` root and to
  // this list, and nothing else. A top-level route absent from both is refused
  // to EVERYONE — the redirect quietly returns them to their dashboard, so the
  // tile looks like it works and goes home.
  //
  // Report a problem is a tile in `SharedMoreTiles`, which all seven More
  // screens render, so it was dead on every screen in the app. The year in
  // review is opened by tapping its notification, which is the only way it is
  // ever reached — a ceremony nobody could get into.
  //
  // Found by `test/core/notification_route_test.dart`, which checks every
  // destination it can produce against the guard rather than only against the
  // route table. Both halves existed; the guard was the half nobody asked.
  Routes.reportProblem,
  Routes.yearInReview,
  // ⚠️ AND THE SAME FAULT AGAIN, A THIRD TIME, ON 2026-09-15. The notification
  // inbox is opened from a cockpit tile that EVERY role's dashboard renders,
  // and it was absent from this list — so the tile drew, took the tap, and the
  // redirect returned every single user to their own dashboard. Reported from
  // a device within minutes of installing.
  //
  // The two above were found by a test. This one was not, because that test
  // checks the destinations a NOTIFICATION can produce, and nothing had ever
  // taught it about a route reached from a tile. Adding a top-level route is
  // two edits, and the second one is this line.
  Routes.notifications,
  // Six of the seven offices are not the Nazim, so a guard that admitted only
  // `dashboardFor` roots would refuse this to almost everybody it is FOR.
  Routes.officeOrientation,
  // Ramadan belongs to everybody, so this is allowed to every role for the
  // same reason the orientation is: a guard that admitted only `dashboardFor`
  // roots would refuse the greeting to almost everybody it is for.
  Routes.seasonGreeting,
  Routes.prayers,
];

/// Where a profile belongs.
///
/// Order mirrors [AppBottomNav.itemsFor] — Nazim outranks everything, and the
/// In-Charge flags are mutually exclusive at the database level
/// (`one_incharge_role`), so at most one can match after the first.
String dashboardFor(Profile profile) {
  // ⚠️ SEATED, NOT MERELY RANKED. A Nazim who has handed his halqa over
  // keeps the rank and runs nothing: is_nazim_of() is false for him, so
  // every sealed policy returns him no rows. Sending him to /nazim would
  // draw the whole dashboard as empty lists and permission errors instead
  // of asking him the one question that places him again. He falls through
  // to the waiting screen below, which is where that question lives.
  // The tier above every Nazim. First, because he outranks all of them and
  // holds none of the flags below.
  // ⚠️ ABOVE isIlaqaHead, AND THE ORDER IS THE POINT. While he holds a
  // halqa's seat he IS its Nazim, so he gets the Nazim application. Below the
  // ilaqa branch he would be sent straight back to the board he just left.
  if (profile.isActingNazim) return Routes.nazim;
  if (profile.isIlaqaHead) return Routes.ilaqa;
  if (profile.isSeatedNazim) return Routes.nazim;
  if (profile.isCircleIncharge) return Routes.circle;
  if (profile.isBazmIncharge) return Routes.bazm;
  if (profile.isPocketIncharge) return Routes.pocket;
  if (profile.isFinanceRoofka) return Routes.finance;
  if (profile.isLibraryRoofka) return Routes.library;

  // ⚠️ GUEST IS TESTED BEFORE THE UNPLACED CHECK, AND MUST STAY THERE.
  //
  // A guest has no circle and no pocket by definition, so the check below
  // would park every one of them on the waiting screen — waiting for an
  // approval of a request they deliberately never made, forever. This is the
  // same shape as the bug that stranded approved members on `/waiting`, and it
  // would be permanent rather than temporary.
  if (profile.isGuest) return Routes.guest;

  // ⚠️ NOT YET PLACED → THE WAITING SCREEN, and the reasoning has moved twice.
  //
  // Originally `/waiting` was a dead end: no nav, nothing to do, no way to join
  // anything, and it still said "your In-Charge will approve your request"
  // after the request had been REJECTED. That is why an earlier pass sent
  // unplaced members to `/member` instead, with a status band on the dashboard.
  //
  // The owner's call is that waiting deserves its own screen — it should read
  // as a waiting room, not as a locked door. So this routes back to `/waiting`,
  // and the screen itself now has to earn it: the request's real status,
  // a way to pick a circle (or pick a different one after a rejection), and
  // everything that works with no membership and no signal — Hadith, prayer
  // times, Qibla, the Hijri date, their own profile. See [WaitingDashboard].
  //
  // Pocket members are placed too: they have no circle, but they belong
  // somewhere, so they get the member dashboard.
  if (profile.circleId == null && profile.pocketId == null) {
    return Routes.waiting;
  }
  return Routes.member;
}

/// True when [location] is inside the area this profile may use.
///
/// ⚠️ ADDED — BUILD_05's redirect only distinguishes signed-in from signed-out,
/// yet its own acceptance criteria require that Nazim cannot open `/circle`,
/// Circle IC cannot open `/bazm` or `/pocket`, and Finance cannot open any of
/// them. Without this, typing a path or following a stale deep link walked
/// straight into another role's screens.
///
/// This is defence in depth, not the defence. RLS is what actually stops the
/// data being read; this stops the app rendering a screen it has no business
/// showing — which would otherwise appear as a page of permission errors.
bool isRouteAllowed(Profile profile, String location) {
  for (final p in _sharedPrefixes) {
    if (_isUnder(location, p)) return true;
  }
  // The two pickers, for the same reason the redirect exempts them: an unplaced
  // member's dashboard is `/waiting`, so without this the guard refuses the one
  // screen that would place them.
  //
  // ⚠️ THE HALQA PICKER IS THE FIRST OF THE TWO AND NOT OPTIONAL. Until a
  // profile has a halqa the restrictive seal refuses it everything, so the
  // circle picker below lists nothing at all. See patch 160.
  if (location == '${Routes.onboarding}/halqa') return true;
  if (location == '${Routes.onboarding}/circle') return true;
  return _isUnder(location, dashboardFor(profile));
}

/// True when [location] is [root] itself or a path segment below it.
///
/// A bare `startsWith` would let `/circles` through the `/circle` guard, and
/// `/memberships` through `/member`. No such route exists today, which is
/// exactly why this is worth fixing now rather than after someone adds one.
bool _isUnder(String location, String root) =>
    location == root || location.startsWith('$root/');

/// The navigator every drill-down is pushed onto.
///
/// ⚠️ THE TABS EACH HAVE THEIR OWN NAVIGATOR NOW, AND A DRILL-DOWN MUST NOT
/// USE IT. A route nested inside a `StatefulShellBranch` pushes onto that
/// branch's navigator, which leaves the floating nav capsule sitting on top of
/// it — and none of those screens pad for the capsule, so their last row would
/// disappear underneath it. Naming the root navigator explicitly, and pointing
/// every non-tab route at it with `parentNavigatorKey`, keeps them covering the
/// whole screen exactly as they did when every route was top-level.
final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

@Riverpod(keepAlive: true)
GoRouter router(RouterRef ref) {
  // The router is built ONCE and refreshed through a listenable.
  //
  // BUILD_05 watches currentProfileProvider directly, which rebuilds the whole
  // GoRouter on every profile refresh and throws away the navigation stack —
  // so a background refresh would bounce the user back to their dashboard
  // mid-task. Reading inside `redirect` keeps the router stable.
  final refresh = _ProfileRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) {
      final loc0 = state.matchedLocation;

      // ⚠️ THE SPLASH GATE COMES FIRST — SUGGESTIONS S1.1.
      //
      // While it has not played, every route is held at `/splash`. Reading the
      // flag here rather than navigating from inside the splash screen keeps
      // every routing decision in this one function — a screen that pushes
      // itself onward is the one that fights this guard on a cold start from a
      // notification or a deep link.
      //
      // `splashCompleteProvider` is `keepAlive`, so this is true for the rest
      // of the process once the animation finishes and the gate costs nothing
      // on every later redirect.
      if (!ref.read(splashCompleteProvider)) {
        return loc0 == Routes.splash ? null : Routes.splash;
      }
      // Played already: nobody has any business sitting on it.
      //
      // ⚠️ AND IT WAITS FOR THE PROFILE, WHICH IT USED NOT TO. This branch read
      // `valueOrNull` directly. A LOADING profile has `valueOrNull == null`,
      // exactly like a signed-out one — so a signed-in person whose profile had
      // not come back by the time the splash animation finished was sent
      // straight to /login. On a cold start over a slow connection that is
      // every launch, and it is the "randomly kicked to the login screen"
      // report.
      //
      // The `isLoading` guard further down already protects every other route;
      // this branch sits ABOVE it and had its own copy of the bug. Holding on
      // the splash is the right answer — it is a waiting screen, and
      // `_ProfileRefresh` re-runs this redirect the moment the profile lands.
      if (loc0 == Routes.splash) {
        final splashAsync = ref.read(currentProfileProvider);
        if (splashAsync.isLoading) return null;
        final p = splashAsync.valueOrNull;
        if (p != null) return dashboardFor(p);

        // ⚠️ "NO PROFILE" IS NOT "NOT SIGNED IN", AND THIS LINE IS WHY THE APP
        // LOGGED PEOPLE OUT OFFLINE.
        //
        // An errored fetch has `valueOrNull == null`, exactly like a
        // signed-out one, so with no signal everybody landed on /login — where
        // they could not sign in either, because that needs the network too.
        // The session was never gone; it lives in the keystore.
        //
        // `AuthRepository.fetchCurrentProfile` now answers from
        // `ProfileCache` when the network is the thing that failed, so this
        // branch is reached only by somebody who has a session and has never
        // once fetched a profile on this install. Holding on the splash is the
        // honest answer — it says it cannot reach the server and offers to try
        // again, rather than asking for a password it cannot check.
        if (ref.read(hasSessionProvider)) return null;
        return Routes.login;
      }

      final async = ref.read(currentProfileProvider);

      // ⚠️ HOLD POSITION WHILE IT LOADS. Returning null means "no redirect" —
      // the user stays exactly where they are — and that is the only safe
      // answer here, because a loading `AsyncValue` has `valueOrNull == null`
      // and is indistinguishable from signed-out by the check below. Without
      // this line the first frame bounces through /login on the way to the
      // dashboard, and every later refresh — the resume refetch in `app.dart`
      // included — would throw a signed-in person out to /login for as long as
      // the fetch took.
      //
      // ⚠️ IT MUST STAY ABOVE THE `profile == null` BRANCH. The order is the
      // guarantee; swapping them reintroduces the bounce with the line still
      // present and looking correct.
      if (async.isLoading) return null;

      final profile = async.valueOrNull;
      final loc = state.matchedLocation;

      // ⚠️ THE CIRCLE PICKER IS NOT AN AUTH ROUTE, even though it sits under
      // `/onboarding`. It REQUIRES a session — `cjr_insert_own` needs
      // `auth.uid()` — and it is the only way an unplaced member ever joins a
      // circle. Treating it as an auth route bounced every signed-in visitor
      // straight back to their dashboard, so both buttons that lead here
      // (the waiting screen's tile, and MembershipBanner's "Find my circle")
      // were dead links that looked live.
      const circlePicker = '${Routes.onboarding}/circle';
      const halqaPicker = '${Routes.onboarding}/halqa';
      final isAuthRoute = loc != circlePicker &&
          loc != halqaPicker &&
          (loc.startsWith(Routes.login) || loc.startsWith(Routes.onboarding));

      // Signed out — or unreachable, which is not the same thing.
      //
      // ⚠️ HOLD POSITION WHEN A SESSION EXISTS. The same error state that used
      // to read as signed-out reaches here too. Staying put lets the screen
      // show its own offline state; bouncing to /login throws away a session
      // that is still perfectly good and offers a form that cannot work.
      if (profile == null) {
        if (async.hasError && ref.read(hasSessionProvider)) return null;
        return isAuthRoute ? null : Routes.login;
      }

      // ⚠️ THE HALQA COMES FIRST, AND THIS IS THE ONE PLACE THAT ENFORCES IT.
      //
      // Until a profile has a halqa the restrictive seal (patch 156) refuses it
      // every row in the app, so the circle picker lists NOTHING and a join
      // request for a circle it could not have listed is rejected outright.
      // Three separate buttons lead to that picker — the waiting screen's tile,
      // MembershipBanner, and the guest dashboard — and editing all three would
      // leave the fourth somebody adds later still broken.
      //
      // A guest reaches it too: he picked a halqa when he registered, so he
      // passes straight through, and one who somehow has none is sent to pick
      // rather than shown an empty list.
      if (loc == circlePicker && profile.halqaId == null) return halqaPicker;

      // Signed in but sitting on login/onboarding.
      if (isAuthRoute) return dashboardFor(profile);

      // Signed in and out of bounds.
      if (!isRouteAllowed(profile, loc)) return dashboardFor(profile);

      return null;
    },
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, __) => const SplashScreen(),
      ),

      GoRoute(
        path: Routes.login,
        // `extra` carries the just-registered email when Supabase returned no
        // session, so the screen can say the account exists rather than
        // silently presenting a sign-in form.
        builder: (_, state) =>
            LoginScreen(justRegistered: state.extra as String?),
      ),

      GoRoute(
        path: Routes.onboarding,
        builder: (_, __) => const WelcomeScreen(),
        routes: [
          GoRoute(path: 'name', builder: (_, __) => const RegisterNameScreen()),
          GoRoute(path: 'hadith', builder: (_, __) => const HadithScreen()),
          GoRoute(
              path: 'account',
              builder: (_, __) => const RegisterAccountScreen()),
          GoRoute(path: 'halqa', builder: (_, __) => const FindHalqaScreen()),
          GoRoute(path: 'circle', builder: (_, __) => const FindCircleScreen()),
          GoRoute(
              path: 'done',
              builder: (_, __) => const OnboardingAnnouncementScreen()),
        ],
      ),

      GoRoute(
        path: Routes.profile,
        builder: (_, __) => const MemberProfileScreen(),
      ),

      // ⚠️ OUTSIDE EVERY SHELL, ON PURPOSE. The inbox is reachable from all
      // nine dashboards and belongs to no role's nav, so it is pushed over
      // whatever the reader was looking at and pops back to it. Putting it in
      // a branch would have meant one copy per role and a tab nobody asked
      // for.
      GoRoute(
        path: Routes.notifications,
        builder: (_, __) => const NotificationsScreen(),
      ),

      // ⚠️ A SHELL NOW, AND IT USED TO BE ONE PLAIN ROUTE. The comment here
      // read "he has one screen; five tabs over one board would be four tabs
      // of empty lists", and that was true while the region tier had nothing
      // in it. The owner's instruction is that the region head gets the same
      // application as the Nazim, one rung up — so the frame is the same five
      // branches, and the board that WAS his whole application is the second
      // of them.
      //
      // The tabs that would need ilaqa-scoped SQL — programmes, Rudad,
      // finance — are not stubbed in as empty branches. See [IlaqaDashboard]
      // for why an unbuilt tier is absent rather than present and hollow.
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.ilaqa,
              builder: (_, __) => const IlaqaDashboard(),
              routes: [
                GoRoute(
                  path: 'add-nazim',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const AddNazimScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.ilaqa}/halqas',
              builder: (_, __) => const IlaqaHalqasScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.ilaqa}/leaderboard',
              builder: (_, __) => const LeaderboardScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.ilaqa}/nazims',
              builder: (_, __) => const IlaqaNazimsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.ilaqa}/more',
              builder: (_, __) => const IlaqaMoreScreen(),
            ),
          ]),
        ],
      ),

      // Your own month. Shared, like `/profile` and `/honours` — every role
      // prays, and scoping this under `/member` would refuse it to six of the
      // seven exactly as `/member/honours` once did.
      GoRoute(
        path: Routes.prayers,
        builder: (ctx, __) => PrayerHistoryScreen(
          profileId: ProviderScope.containerOf(ctx)
                  .read(currentProfileProvider)
                  .valueOrNull
                  ?.id ??
              '',
        ),
      ),

      GoRoute(
        path: Routes.waiting,
        builder: (_, __) => const WaitingDashboard(),
      ),

      GoRoute(
        path: Routes.guest,
        builder: (_, __) => const GuestDashboard(),
      ),

      // The catalogue, shared like `/profile` and `/utilities` rather than
      // living under `/library` — that root carries the Library In-Charge's
      // bottom nav and the guard keeps everyone else out of it. A reader is
      // not visiting the department; they are looking for a book.
      //
      // `canBorrow` is the ONLY thing that varies, and it changes what the
      // card offers, never what it shows: a physical book is visible to a
      // guest, worded honestly, because hiding the shelf makes the library
      // look emptier than it is.
      GoRoute(
        path: Routes.books,
        builder: (ctx, __) {
          final p = ProviderScope.containerOf(ctx)
              .read(currentProfileProvider)
              .valueOrNull;
          return CatalogueScreen(
            canBorrow: p != null && !p.isGuest && p.circleId != null,
          );
        },
      ),

      GoRoute(
        path: Routes.search,
        builder: (_, __) => const SearchScreen(),
      ),

      // ⚠️ TOP-LEVEL AND SHARED, NOT NESTED UNDER `/member` — SUGGESTIONS S9.2.
      //
      // It lived at `/member/honours`, which meant the guard refused it to
      // everybody except a member: `isRouteAllowed` tests the path against
      // `dashboardFor(profile)`, and an In-Charge's root is not `/member`. So
      // "add a My Honours tile to the In-Charge More screens" was not a tile —
      // the tile would have been a trapdoor, bouncing them to their dashboard.
      //
      // Staff attend programmes and earn badges like anyone else, and honours
      // are entirely about the viewer's own record, so the route belongs
      // alongside `/profile` rather than inside one role's subtree.
      GoRoute(
        path: Routes.honours,
        builder: (_, __) => const MemberHonoursScreen(),
      ),

      // ⚠️ TOP-LEVEL AND SHARED, NOT NESTED UNDER `/member` — same call as
      // `Routes.honours` just above, and for the same reason: the Circles
      // board is org-wide, so the Circle In-Charge who runs a circle, the
      // Bazm In-Charge whose pockets are the other board, and Finance all
      // have a legitimate reason to open it, and `isRouteAllowed` would
      // refuse `/member/leaderboard` to every one of them.
      GoRoute(
        path: Routes.reportProblem,
        builder: (_, __) => const ReportProblemScreen(),
      ),
      // ⚠️ SHARED, AND IT HAS TO BE. Every role has a year, and the RPC
      // behind it reads `auth.uid()` — there is no role in this app that
      // should be refused their own.
      //
      // `?year=` so a notification kept from January still opens the year it
      // was about, rather than whatever year it is when it is finally tapped.
      GoRoute(
        path: Routes.yearInReview,
        builder: (_, state) => YearInReviewScreen(
          year: int.tryParse(state.uri.queryParameters['year'] ?? ''),
        ),
      ),
      // Pushed by `_OfficeOrientationTrigger` in app.dart, once per office.
      // Registered as a route rather than pushed as a bare MaterialPageRoute
      // because the trigger sits ABOVE the Navigator — it wraps it — and has
      // no navigator context of its own to push into.
      GoRoute(
        path: Routes.officeOrientation,
        builder: (_, __) => const OfficeOrientationScreen(),
      ),
      GoRoute(
        // Same reasoning as the orientation above: the trigger wraps the
        // Navigator and so has no navigator context to push into.
        path: '${Routes.seasonGreeting}/:season',
        builder: (_, state) => SeasonGreetingScreen(
          season: IslamicSeason.values.firstWhere(
            (s) => s.name == state.pathParameters['season'],
            orElse: () => IslamicSeason.none,
          ),
        ),
      ),
      GoRoute(
        path: Routes.leaderboard,
        builder: (_, __) => const LeaderboardScreen(),
      ),

      GoRoute(
        path: Routes.tasks,
        builder: (_, __) => const TasksScreen(),
      ),

      // ── Role dashboards ───────────────────────────────────────────────────
      // Placeholders until BUILD_06–12 land. Each is registered now so the
      // guard above has real destinations to redirect to; swapping in the real
      // screen is a one-line change per route.
      //
      // Note there is deliberately NO route to join requests outside /circle:
      // CLAUDE.md rule 16 says Nazim never sees them, and the cleanest way to
      // guarantee that is for no such path to exist in his subtree at all.
      // ── Nazim ─────────────────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.nazim,
              builder: (_, __) => const NazimDashboard(),
              routes: [
                GoRoute(
                  path: 'bazm',
                  builder: (_, __) => const NazimBazmScreen(),
                  routes: [
                    GoRoute(
                      path: ':id',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) => PocketDetailScreen(
                          pocketId: state.pathParameters['id']!),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'wall',
                  builder: (_, __) => const NazimWallScreen(),
                ),
                // BUILD_18 item 29 — read-only, and a sibling of the Nazim's own
                // wall rather than a tab inside it: posting and looking over other
                // people's walls are different acts.
                // The Bazms themselves — create one, and place pockets under it.
                // NOT `bazm` (singular), which is the org-wide POCKETS list under a
                // misleading old name. See `NazimBazmsScreen`.
                // The Nazim FILING their own yearly report — distinct from
                // '/nazim/rudad', which is the screen for REVIEWING everybody
                // else’s. Two different jobs that share a word.
                // ⚠️ RESTORED. This route was removed on 2026-09-04 when the circle
                // and pocket forms had been surveyed and the tool looked finished.
                // The Nazim report then arrived with 185 fields whose coordinates
                // are ESTIMATES, and a calibration tool nothing can open is a
                // calibration tool that does not exist.
                GoRoute(
                  path: 'rudad-calibration',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const RudadCalibrationScreen(),
                ),
                GoRoute(
                  // Where the Nazim says the moon was sighted. Nazim-only by virtue
                  // of living under `Routes.nazim`, which `isRouteAllowed` already
                  // fences — there is no second check here because there is no
                  // second place to put one.
                  path: 'declare-season',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const DeclareSeasonScreen(),
                ),
                GoRoute(
                  // ⚠️ NO `parentNavigatorKey` HERE, UNLIKE ITS NEIGHBOURS. This
                  // screen carried the bottom nav before the shell existed and pads
                  // its list for the capsule, so it pushes onto the Dashboard
                  // branch's navigator and keeps it. The screens around it never had
                  // a nav and have no such padding, which is exactly why they go to
                  // the root navigator instead.
                  path: 'my-rudad',
                  builder: (_, __) => const RudadScreen(),
                ),
                GoRoute(
                  path: 'bazms',
                  builder: (_, __) => const NazimBazmsScreen(),
                ),
                // Who has registered and is in no circle yet. The one screen that
                // can unstick a halqa with no In-Charge in it — see waiting_screen.
                GoRoute(
                  path: 'waiting',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const WaitingScreen(),
                ),
                // ⚠️ THE SAME SCREEN THE CIRCLE IN-CHARGE HAS, AND THE DATABASE
                // ALWAYS MEANT HIM TO. `circle_prayer_support()` returns every
                // circle to the Nazim in its own WHERE clause and `prayer_month()`
                // admits him; he had no route and no tile, so he reported "I can't
                // see the namaz record of the rufqa". The screen derives its own
                // drill-down root, so it serves both without a branch inside it.
                GoRoute(
                  path: 'prayers',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const CirclePrayersScreen(),
                  routes: [
                    GoRoute(
                      path: ':id',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) => PrayerHistoryScreen(
                        profileId: state.pathParameters['id']!,
                        personName: state.extra as String?,
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'circle-walls',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const CircleWallsScreen(),
                  routes: [
                    // The overview's rows used to land on the PROMOTION screen —
                    // see `CircleWallViewScreen`'s own doc comment. A wall row goes
                    // to that wall.
                    GoRoute(
                      path: ':circleId',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) => CircleWallViewScreen(
                        circleId: state.pathParameters['circleId']!,
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'programs',
                  builder: (_, __) => const NazimProgramsScreen(),
                ),
                // An organisation-wide programme is marked from every active
                // profile — same screen as circle and pocket, different roster.
                GoRoute(
                  path: 'attendance/:programId',
                  parentNavigatorKey: _rootKey,
                  builder: (ctx, state) => AttendanceScreen(
                    programId: state.pathParameters['programId']!,
                  ),
                ),
                GoRoute(
                  path: 'heatmap',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const HeatmapScreen(),
                ),
                // BUILD_16 §2. Nazim only, and structurally so: no other role's
                // subtree contains this path, and  is is_nazim() only.
                // The Nazim end of `Routes.reportProblem`, which every role can
                // reach. Nested here rather than shared: reading everybody
                // else's reports is oversight, not a personal screen.
                // The only caller of `NudgeActions.send()`. Before this screen
                // existed the whole nudge feature — table, eleven scopes, policy,
                // provider, banner — had no way to originate a single message.
                // The write path `settings_provider.dart` has claimed to have
                // since it was written. `org_settings` appeared in the whole of
                // `lib/` exactly once before this, in a SELECT.
                // `weekly_challenges` was deny-all from the day the schema was
                // written — RLS on, both policies commented out — and no file in
                // `lib/` had ever named the table. Patch 142 opened it.
                GoRoute(
                  path: 'weekly-challenge',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const WeeklyChallengeScreen(),
                ),
                GoRoute(
                  path: 'settings',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const OrgSettingsScreen(),
                ),
                // ── The two halqa actions (HALQA.md stage 2) ────────────────────
                //
                // Both live under `/nazim`, so `isRouteAllowed` refuses them to
                // everybody else structurally rather than by hiding a tile — and
                // refuses them to a Nazim who has already handed over, whose
                // dashboard is no longer `/nazim`.
                GoRoute(
                  path: 'add-nazim',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const AddNazimScreen(),
                ),
                GoRoute(
                  path: 'hand-over',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const HandOverScreen(),
                ),
                GoRoute(
                  path: 'nudge',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const NudgeComposerScreen(),
                ),
                GoRoute(
                  path: 'problem-reports',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const ProblemReportsScreen(),
                ),
                GoRoute(
                  path: 'audit',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const AuditLogScreen(),
                ),
                GoRoute(
                  path: 'roles',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) {
                    final id = state.uri.queryParameters['profile'];
                    // Reached without a target: send them back to pick someone
                    // rather than rendering a form with nothing to assign to.
                    if (id == null) return const NazimMembersScreen();
                    return RoleAssignmentScreen(profileId: id);
                  },
                ),
                // BUILD_06's read-only overlays. They live under /nazim rather than
                // letting the Nazim into /finance and /library, because those roots
                // carry the Finance and Library bottom navs — a Nazim standing in one
                // would see tabs that lead nowhere they are allowed to go.
                //
                // Both REUSE the department's own widgets rather than copying them.
                // Two implementations of a balance is two numbers that can disagree.
                GoRoute(
                  path: 'finance',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const NazimFinanceScreen(),
                  routes: [
                    // 106. Where a filed monthly statement is read and acknowledged
                    // — the finance equivalent of `/nazim/rudad`.
                    // ⚠️ A SECOND ROUTE TO THE SAME SCREEN, ON PURPOSE. The
                    // charts live at `/finance/charts` for the Finance Roufka,
                    // and `isRouteAllowed` confines the Nazim to `/nazim` — so
                    // the one person who reads the books to judge the year could
                    // not open the page that draws it. `FinanceChartsScreen`
                    // reads org-wide providers and is not scoped to the finance
                    // role, so the same widget serves both.
                    GoRoute(
                      path: 'charts',
                      parentNavigatorKey: _rootKey,
                      builder: (_, __) => const FinanceChartsScreen(),
                    ),
                    GoRoute(
                      path: 'statements',
                      parentNavigatorKey: _rootKey,
                      builder: (_, __) => const NazimStatementsScreen(),
                    ),
                    // The one thing the Nazim may WRITE here: BUILD_06 gives them
                    // full edit access to expenses to fix what Finance missed, and
                    // `exp_update_scoped` already agrees.
                    GoRoute(
                      path: 'expenses',
                      parentNavigatorKey: _rootKey,
                      builder: (_, __) =>
                          const FinanceExpensesScreen(asOverlay: true),
                      routes: [
                        // The Nazim's own copy of the expense record. `/finance/...`
                        // is a department root the guard refuses them, so without
                        // this path a row on their side of the app could only lead
                        // somewhere they get bounced out of.
                        GoRoute(
                          path: ':id',
                          parentNavigatorKey: _rootKey,
                          builder: (_, state) => ExpenseDetailScreen(
                              expenseId: state.pathParameters['id']!),
                        ),
                      ],
                    ),
                    // BUILD_18 item 36 — the read side of "Flag for the Nazim",
                    // which had a writer and no reader.
                    GoRoute(
                      path: 'flagged',
                      parentNavigatorKey: _rootKey,
                      builder: (_, __) => const FlaggedExpensesScreen(),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'library',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const NazimLibraryScreen(),
                ),
                // Finance spec, "Budget per Circle/Pocket". The Nazim sets every
                // ceiling and decides every extension request; nobody else can.
                GoRoute(
                  path: 'budgets',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const BudgetsScreen(),
                ),
                // The Nazim receives Rudad rather than filing one, so their view is
                // bundled by month: a bundle holds every circle report, every pocket
                // report and the Bazm summary for that month.
                GoRoute(
                  path: 'rudad',
                  builder: (_, __) => const NazimRudadScreen(),
                  routes: [
                    GoRoute(
                      path: ':year/:month',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) {
                        // tryParse, not parse: these come off the URL, and a stale
                        // link or a typo threw inside the builder — which is a red
                        // screen, not a not-found. Fall back to the month list.
                        final year =
                            int.tryParse(state.pathParameters['year'] ?? '');
                        final month =
                            int.tryParse(state.pathParameters['month'] ?? '');
                        if (year == null ||
                            month == null ||
                            month < 1 ||
                            month > 12) {
                          return const NazimRudadScreen();
                        }
                        return NazimRudadBundleScreen(year: year, month: month);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.nazim}/circles',
              builder: (_, __) => const NazimCirclesScreen(),
              routes: [
                // The promotion screen: unpromoted members live here, and this
                // is the only place they can be raised to Rufqa.
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) =>
                      CircleDetailScreen(circleId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          // The Nazim's own path onto the shared board — see the member shell
          // for why the two roles that own this as a TAB cannot share one.
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.nazim}/leaderboard',
              builder: (_, __) => const LeaderboardScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.nazim}/members',
              builder: (_, __) => const NazimMembersScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.nazim}/more',
              builder: (_, __) => const NazimMoreScreen(),
            ),
          ]),
        ],
      ),
      // ── Circle In-Charge ──────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.circle,
              builder: (_, __) => const CircleDashboard(),
              routes: [
                // The In-Charge's prayer list, and one member's month. Under
                // `/circle` so the guard refuses every other role structurally
                // — the same reason join requests live here. The DATABASE is
                // what actually decides, though: `prayer_month()` admits the
                // In-Charge of the circle a person is in and nobody else, so a
                // guessed id gets 42501 rather than somebody's record.
                GoRoute(
                  path: 'prayers',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const CirclePrayersScreen(),
                  routes: [
                    GoRoute(
                      path: ':id',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) => PrayerHistoryScreen(
                        profileId: state.pathParameters['id']!,
                        personName: state.extra as String?,
                      ),
                    ),
                  ],
                ),
                // Join requests live ONLY under /circle. The route guard keeps
                // every other role out of this subtree, which is how rule 16 is
                // enforced structurally rather than by hiding a button.
                GoRoute(
                  path: 'requests',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const CircleJoinRequestsScreen(),
                ),
                // A circle could not mark attendance at all before 99v — the
                // screen was pocket-only and the In-Charge typed a headcount
                // instead. Same screen, same shape as the pocket route below.
                GoRoute(
                  path: 'attendance/:programId',
                  parentNavigatorKey: _rootKey,
                  builder: (ctx, state) => AttendanceScreen(
                    programId: state.pathParameters['programId']!,
                  ),
                ),
                GoRoute(
                  path: 'wall',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const CircleWallScreen(),
                ),
                // The receiving half of the pocket → circle promotion flow. It
                // sits under /circle because only the Circle In-Charge can
                // decide one — the Bazm In-Charge who proposed it has no route
                // here.
                GoRoute(
                  path: 'promotions',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const CirclePromotionRequestsScreen(),
                ),
                // The In-Charge side of the budget: their own ceiling, and the
                // request that asks the Nazim to raise it.
                GoRoute(
                  path: 'budget',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const MyBudgetScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.circle}/members',
              builder: (_, __) => const CircleMembersScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.circle}/programs',
              builder: (_, __) => const CircleProgramsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.circle}/rudad',
              builder: (_, __) => const RudadScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.circle}/more',
              builder: (_, __) => const CircleMoreScreen(),
            ),
          ]),
        ],
      ),
      // ── Bazm In-Charge ────────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.bazm,
              builder: (_, __) => const BazmDashboard(),
              routes: [
                // ⚠️ bugv2 FEAT-B-01 — THIS ROUTE DID NOT EXIST, AND SEARCH
                // SENT THEM TO `/pocket` INSTEAD.
                //
                // `isRouteAllowed` confines a profile to its own dashboard
                // root, and a Bazm In-Charge's is `/bazm`, so `/pocket/...`
                // was refused and the redirect bounced them home. The
                // permission was never the problem: `can_write_program`
                // admits a Bazm In-Charge for every pocket their Bazm owns and
                // for their own bazm-scoped gatherings. They simply had
                // nowhere under their own root to be sent.
                GoRoute(
                  path: 'attendance/:programId',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => AttendanceScreen(
                    programId: state.pathParameters['programId']!,
                  ),
                ),
                GoRoute(
                  path: 'members/add',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => AddPocketMemberScreen(
                    // Pre-selects the pocket when opened from its detail
                    // screen.
                    initialPocketId: state.uri.queryParameters['pocket'],
                  ),
                ),
                // The In-Charge side of the budget: their own ceiling, and the
                // request that asks the Nazim to raise it.
                GoRoute(
                  path: 'budget',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const MyBudgetScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.bazm}/pockets',
              builder: (_, __) => const BazmPocketsScreen(),
              routes: [
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) =>
                      BazmPocketDetail(pocketId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.bazm}/expenses',
              builder: (_, __) => const BazmExpenseReview(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.bazm}/rudad',
              builder: (_, __) => const RudadScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.bazm}/more',
              builder: (_, __) => const BazmMoreScreen(),
            ),
          ]),
        ],
      ),
      // ── Pocket In-Charge ──────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.pocket,
              builder: (_, __) => const PocketDashboard(),
              routes: [
                // Attendance hangs off the program, not the programs list —
                // logging a program deep-links straight here with the new id.
                GoRoute(
                  path: 'attendance/:programId',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => AttendanceScreen(
                    programId: state.pathParameters['programId']!,
                  ),
                ),
                GoRoute(
                  path: 'expenses',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const PocketExpensesScreen(),
                ),
                GoRoute(
                  path: 'wall',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const PocketWallScreen(),
                ),
                // The In-Charge side of the budget: their own ceiling, and the
                // request that asks the Nazim to raise it.
                GoRoute(
                  path: 'budget',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const MyBudgetScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.pocket}/members',
              builder: (_, __) => const PocketMembersScreen(),
              routes: [
                // The Bazm In-Charge's form, reached from the pocket side. Safe
                // to share: `om_insert_scoped` lets a Pocket In-Charge write
                // only `pocket_id = my_pocket_id()`, so the query parameter
                // cannot be edited into a way of filing someone into another
                // pocket.
                GoRoute(
                  path: 'add',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => AddPocketMemberScreen(
                    initialPocketId: state.uri.queryParameters['pocket'],
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.pocket}/programs',
              builder: (_, __) => const PocketProgramsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.pocket}/rudad',
              builder: (_, __) => const RudadScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.pocket}/more',
              builder: (_, __) => const PocketMoreScreen(),
            ),
          ]),
        ],
      ),
      // Four tabs, not five — a member has no Rudad to file and no register to
      // keep. There is deliberately no route from here to members, programs or
      // expenses; the guard refuses those paths and RLS refuses the data.
      // ── Member ────────────────────────────────────────────────────────────
      //
      // ⚠️ THE LEADERBOARD TAB HAS ITS OWN PATH HERE, and so does the Nazim's.
      // `/leaderboard` stays a shared top-level route because a Circle
      // In-Charge, a Bazm In-Charge and Finance all reach the board by pushing
      // it and need a back button out. A branch cannot be shared between two
      // shells, and the two roles that own it as a TAB sit at different tab
      // indices anyway — so each gets its own path onto the same screen.
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.member,
              builder: (_, __) => const MemberDashboard(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.member}/leaderboard',
              builder: (_, __) => const LeaderboardScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.member}/wall',
              builder: (_, __) => const MemberWallScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.member}/more',
              builder: (_, __) => const MemberMoreScreen(),
            ),
          ]),
        ],
      ),
      // Finance follows 06_SCREENS_FINANCE.md, which supersedes BUILD_11.
      // Zakat and Markaz are two of the spec's four tabs but sit under More —
      // six bottom-nav items do not fit a phone.
      // ── Finance Rufqa ─────────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.finance,
              builder: (_, __) => const FinanceDashboard(),
              routes: [
                // The monthly summary that used to sit open on the dashboard.
                // It is a document, so it is produced on request rather than
                // rendered on every app open.
                GoRoute(
                  path: 'statement',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const FinanceStatementScreen(),
                ),
                // Circle is the org's real unit — pockets roll up into it.
                // This is the axis the finance UI never had.
                GoRoute(
                  path: 'breakdown',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const FinanceBreakdownScreen(),
                ),
                GoRoute(
                  path: 'muawein/:id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => MuaweinHistoryScreen(
                      muaweinId: state.pathParameters['id']!),
                ),
                GoRoute(
                  path: 'zakat',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const ZakatScreen(),
                ),
                // Read-only for Finance: they are accountable for the books
                // and must see every ceiling, but the ceilings belong to the
                // Nazim.
                GoRoute(
                  path: 'budgets',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const FinanceBudgetsScreen(),
                ),
                // BUILD_18 items 25 and 46 — the year's shape, and the
                // ceilings that broke to produce it.
                GoRoute(
                  path: 'charts',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const FinanceChartsScreen(),
                ),
                GoRoute(
                  path: 'markaz',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const MarkazScreen(),
                ),
                GoRoute(
                  path: 'close',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const MonthCloseScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.finance}/collection',
              builder: (_, __) => const CollectionScreen(),
              routes: [
                GoRoute(
                  path: 'muawineen',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const ManageMuawineenScreen(),
                ),
                GoRoute(
                  path: 'members',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const ManageFinanceMembersScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.finance}/expenses',
              builder: (_, __) => const FinanceExpensesScreen(),
              routes: [
                // By id, not by `extra`: a detail screen reached from a
                // notification or after a process restart has no `extra`.
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => ExpenseDetailScreen(
                      expenseId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.finance}/more',
              builder: (_, __) => const FinanceMoreScreen(),
            ),
          ]),
        ],
      ),
      // ── Library In-Charge ─────────────────────────────────────────────────
      // Four tabs, four branches, four Navigators that stay alive. See
      // `RoleTabShell` for why the tabs stopped being ordinary routes.
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleTabShell(shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.library,
              builder: (_, __) => const LibraryDashboard(),
              routes: [
                // BUILD_18 items 13, 38 and 42 — the queue of readers waiting
                // on an answer, and the breakdown behind "Available Stock".
                GoRoute(
                  path: 'requests',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const BookRequestsScreen(),
                ),
                GoRoute(
                  path: 'stock',
                  parentNavigatorKey: _rootKey,
                  builder: (_, __) => const StockScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.library}/books',
              builder: (_, __) => const BooksScreen(),
              routes: [
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) =>
                      BookDetailScreen(bookId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.library}/loans',
              builder: (_, __) => const LoansScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '${Routes.library}/more',
              builder: (_, __) => const LibraryMoreScreen(),
            ),
          ]),
        ],
      ),
      // BUILD_14. Shared by every role — see `_sharedPrefixes` above, which
      // is what lets a librarian and a Nazim both reach it without a role
      // guard bouncing them home. Nothing here reads organisation data.
      GoRoute(
        path: Routes.utilities,
        builder: (_, __) => const UtilitiesScreen(),
        routes: [
          GoRoute(
            path: 'prayer',
            builder: (_, __) => const PrayerTimesScreen(),
          ),
          GoRoute(
            path: 'qibla',
            builder: (_, __) => const QiblaScreen(),
          ),
          GoRoute(
            path: 'date',
            builder: (_, __) => const IslamicDateScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (_, state) => RolePlaceholderScreen(
      roleLabel: 'Not found',
      buildStep: state.uri.toString(),
    ),
  );
}

/// Bridges the profile provider to GoRouter's [Listenable] so the router
/// re-evaluates its redirect on sign-in and sign-out without being rebuilt.
class _ProfileRefresh extends ChangeNotifier {
  late final ProviderSubscription<AsyncValue<Profile?>> _sub;
  late final ProviderSubscription<bool> _splashSub;

  _ProfileRefresh(RouterRef ref) {
    _sub = ref.listen<AsyncValue<Profile?>>(
      currentProfileProvider,
      (_, __) => notifyListeners(),
      fireImmediately: false,
    );

    // ⚠️ WITHOUT THIS THE SPLASH NEVER ENDS. `redirect` reads
    // `splashCompleteProvider` with `ref.read`, which does not subscribe — so
    // flipping the flag when the animation finishes changed nothing and
    // GoRouter had no reason to re-evaluate. The app sat on the splash
    // forever.
    //
    // `read` in `redirect` is still correct: a `watch` there would rebuild the
    // whole router and throw away the navigation stack. Re-evaluation is this
    // listenable's job, and it now has both of the things the redirect
    // actually branches on.
    _splashSub = ref.listen<bool>(
      splashCompleteProvider,
      (_, __) => notifyListeners(),
      fireImmediately: false,
    );
  }

  @override
  void dispose() {
    _sub.close();
    _splashSub.close();
    super.dispose();
  }
}
