# BUILD_05 — Auth: Login + Onboarding

Read BUILD_00 (theme) and BUILD_04 (widgets) before building this.
Reference files: design_refs/ folder. design_ref_09.jpg for geometric pattern usage.

---

## Router: app/router.dart

The router is the access control enforcement layer. Build this first.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../providers/auth_provider.dart';
import '../models/profile.dart';
// ... screen imports

part 'router.g.dart';

@riverpod
GoRouter router(RouterRef ref) {
  final profileAsync = ref.watch(currentProfileProvider);

  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      final profile = profileAsync.valueOrNull;
      final isLoginRoute = state.matchedLocation.startsWith('/login') ||
                           state.matchedLocation.startsWith('/onboarding');

      // Not logged in → login
      if (profile == null && !isLoginRoute) return '/login';
      // Logged in + on login → redirect to role dashboard
      if (profile != null && isLoginRoute) return _dashboardFor(profile);

      return null; // no redirect
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const WelcomeScreen(),
        routes: [
          GoRoute(path: 'name', builder: (_, __) => const RegisterNameScreen()),
          GoRoute(path: 'hadith', builder: (_, __) => const HadithScreen()),
          GoRoute(path: 'account', builder: (_, __) => const RegisterAccountScreen()),
          GoRoute(path: 'circle', builder: (_, __) => const FindCircleScreen()),
          GoRoute(path: 'done', builder: (_, __) => const AnnouncementScreen()),
        ],
      ),
      GoRoute(path: '/waiting', builder: (_, __) => const WaitingDashboard()),

      // Nazim routes
      GoRoute(path: '/nazim', builder: (_, __) => const NazimDashboard(),
        routes: [
          GoRoute(path: 'circles', builder: (_, __) => const NazimCirclesScreen()),
          GoRoute(path: 'circles/:id', builder: (ctx, state) =>
            CircleDetailScreen(circleId: state.pathParameters['id']!)),
          GoRoute(path: 'bazm', builder: (_, __) => const NazimBazmScreen()),
          GoRoute(path: 'bazm/:id', builder: (ctx, state) =>
            PocketDetailScreen(pocketId: state.pathParameters['id']!)),
          GoRoute(path: 'members', builder: (_, __) => const NazimMembersScreen()),
          GoRoute(path: 'finance', builder: (_, __) => const NazimFinanceScreen()),
          GoRoute(path: 'library', builder: (_, __) => const NazimLibraryScreen()),
          GoRoute(path: 'roles', builder: (_, __) => const RoleAssignmentScreen()),
          GoRoute(path: 'heatmap', builder: (_, __) => const HeatmapScreen()),
        ],
      ),

      // Circle IC routes
      GoRoute(path: '/circle', builder: (_, __) => const CircleDashboard(),
        routes: [
          GoRoute(path: 'members', builder: (_, __) => const CircleMembersScreen()),
          GoRoute(path: 'programs', builder: (_, __) => const CircleProgramsScreen()),
          GoRoute(path: 'requests', builder: (_, __) => const CircleJoinRequestsScreen()),
          GoRoute(path: 'rudad', builder: (_, __) => const RudadListScreen()),
          GoRoute(path: 'rudad/canvas', builder: (_, __) => const RudadCanvasScreen()),
          GoRoute(path: 'wall', builder: (_, __) => const CircleWallScreen()),
        ],
      ),

      // Bazm IC routes
      GoRoute(path: '/bazm', builder: (_, __) => const BazmDashboard(),
        routes: [
          GoRoute(path: 'pockets', builder: (_, __) => const BazmPocketsScreen()),
          GoRoute(path: 'pockets/:id', builder: (ctx, state) =>
            BazmPocketDetail(pocketId: state.pathParameters['id']!)),
          GoRoute(path: 'members/add', builder: (_, __) => const AddPocketMemberScreen()),
          GoRoute(path: 'expenses', builder: (_, __) => const BazmExpenseReview()),
          GoRoute(path: 'rudad', builder: (_, __) => const BazmRudadScreen()),
        ],
      ),

      // Pocket IC routes
      GoRoute(path: '/pocket', builder: (_, __) => const PocketDashboard(),
        routes: [
          GoRoute(path: 'members', builder: (_, __) => const PocketMembersScreen()),
          GoRoute(path: 'programs', builder: (_, __) => const PocketProgramsScreen()),
          GoRoute(path: 'attendance/:id', builder: (ctx, state) =>
            AttendanceScreen(programId: state.pathParameters['id']!)),
          GoRoute(path: 'rudad', builder: (_, __) => const PocketRudadScreen()),
          GoRoute(path: 'rudad/canvas', builder: (_, __) => const RudadCanvasScreen()),
          GoRoute(path: 'wall', builder: (_, __) => const PocketWallScreen()),
        ],
      ),

      // Member routes
      GoRoute(path: '/member', builder: (_, __) => const MemberDashboard(),
        routes: [
          GoRoute(path: 'profile', builder: (_, __) => const MemberProfileScreen()),
          GoRoute(path: 'wall', builder: (_, __) => const MemberWallScreen()),
        ],
      ),

      // Finance routes
      GoRoute(path: '/finance', builder: (_, __) => const FinanceDashboard(),
        routes: [
          GoRoute(path: 'donations', builder: (_, __) => const DonationsScreen()),
          GoRoute(path: 'expenses', builder: (_, __) => const ExpensesScreen()),
          GoRoute(path: 'reports', builder: (_, __) => const FinanceReportsScreen()),
          GoRoute(path: 'types', builder: (_, __) => const DonationTypesScreen()),
        ],
      ),

      // Library routes
      GoRoute(path: '/library', builder: (_, __) => const LibraryDashboard(),
        routes: [
          GoRoute(path: 'books', builder: (_, __) => const BooksScreen()),
          GoRoute(path: 'books/:id', builder: (ctx, state) =>
            BookDetailScreen(bookId: state.pathParameters['id']!)),
          GoRoute(path: 'loans', builder: (_, __) => const LoansScreen()),
        ],
      ),

      // Utilities (accessible to all roles via More tab)
      GoRoute(path: '/utilities', builder: (_, __) => const UtilitiesScreen(),
        routes: [
          GoRoute(path: 'prayer', builder: (_, __) => const PrayerTimesScreen()),
          GoRoute(path: 'qibla', builder: (_, __) => const QiblaScreen()),
          GoRoute(path: 'date', builder: (_, __) => const IslamicDateScreen()),
        ],
      ),
    ],
  );
}

String _dashboardFor(Profile profile) {
  if (profile.isNazim)          return '/nazim';
  if (profile.isCircleIncharge) return '/circle';
  if (profile.isBazmIncharge)   return '/bazm';
  if (profile.isPocketIncharge) return '/pocket';
  if (profile.isFinanceRoofka)  return '/finance';
  if (profile.isLibraryRoofka)  return '/library';
  if (profile.circleId != null || profile.pocketId != null) return '/member';
  return '/waiting';
}
```

---

## Login Screen (features/auth/login_screen.dart)

Clean, minimal. Geometric pattern at 15% opacity. Jamiyat logo centred.

Layout:
```
[Logo — centred, 80px]
[App name: "Muqaddim" — displayLarge, navy]
[Subtitle: "Islami Jamiyat Talaba" — bodyMedium, grey]

[spacer]

[Email field]
[Password field — with show/hide toggle]
[PrimaryButton: "Sign In"]

[TextButton: "New member? Register"]
```

Behaviour:
- On submit: call `supabase.auth.signInWithPassword()`
- On success: router redirect handles navigation automatically (auth state change)
- On error: show error snackbar (wrong credentials, network error)
- "New member? Register" → `/onboarding`

---

## Onboarding: 6-Screen Flow (features/auth/onboarding/)

All onboarding screens share: geometric pattern at 25-35% opacity, progress indicator at top.

### Screen 1: Welcome (welcome_screen.dart)
- Large Islamic greeting in Arabic + transliteration
- "Welcome to Muqaddim" subtitle
- Brief description of the app
- [Get Started] → `/onboarding/name`

### Screen 2: Register Name (register_name_screen.dart)
- "What's your name?"
- Full name text field
- [Continue] → saves to local state, → `/onboarding/hadith`

### Screen 3: Hadith (hadith_screen.dart)
- Shows a single inspiring Hadith (from hadiths.json, index 0)
- No input — just read
- [Continue] → `/onboarding/account`

### Screen 4: Register Account (register_account_screen.dart)
- Email field
- Password field + confirm password field
- [Create Account] → calls `supabase.auth.signUp()` with full_name in metadata
- On success → `/onboarding/circle`

### Screen 5: Find Circle (find_circle_screen.dart)
- "Which circle would you like to join?"
- Searchable list of circles (fetched from `circles` table — all authenticated users can read)
- Tap a circle → sends join request to that circle → `/onboarding/done`
- "I'll do this later" → skip → `/waiting`

### Screen 6: Announcement (announcement_screen.dart)
- "Your request has been sent!"
- "The Circle In-Charge will review your request"
- Shows any active announcements targeting 'all'
- [Go to dashboard] → `/waiting`

---

## Waiting Dashboard (features/waiting/waiting_dashboard.dart)

Shown to users who have registered but not yet been approved into a circle.
Also shown to pocket members who don't have an active circle join request.

Layout:
- Geometric pattern at 20% opacity
- Hero-style card: "Assalamu Alaikum, [name]"
- Status: "Membership Pending" with explanation
- Daily Hadith card
- Prayer times widget
- Qibla shortcut
- Logout button

---

## Acceptance Criteria

- [ ] Router redirects to correct dashboard per role — test all 7 roles
- [ ] Nazim CANNOT access `/circle`, `/bazm`, `/pocket`, or any `/finance`, `/library` sub-routes
  (Nazim has separate `/nazim/finance` and `/nazim/library` views)
- [ ] Circle IC CANNOT access `/bazm` or `/pocket` routes
- [ ] Finance Roofka CANNOT access `/circle`, `/bazm`, `/pocket`, `/nazim`
- [ ] Login error shows snackbar — not a screen crash
- [ ] Unauthenticated user accessing any protected route → redirected to `/login`
- [ ] Already logged-in user opening app → goes to dashboard directly, no login screen
