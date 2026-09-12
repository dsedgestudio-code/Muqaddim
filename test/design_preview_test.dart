@Tags(['preview'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:muqaddim/app/theme.dart';

import 'support/preview_fonts.dart';
import 'package:muqaddim/core/money.dart';
import 'package:muqaddim/features/auth/login_screen.dart';
import 'package:muqaddim/features/shared/catalogue_screen.dart';
import 'package:muqaddim/models/book.dart';
import 'package:muqaddim/providers/library_provider.dart';
import 'package:muqaddim/features/finance/finance_dashboard.dart';
import 'package:muqaddim/features/finance/year_strip.dart';
import 'package:muqaddim/core/leaderboard_period.dart';
import 'package:muqaddim/features/member/member_profile_screen.dart';
import 'package:muqaddim/features/shared/office_orientation.dart';
import 'package:muqaddim/models/office_overview.dart';
import 'package:muqaddim/providers/office_overview_provider.dart';
import 'package:muqaddim/features/shared/year_in_review_screen.dart';
import 'package:muqaddim/models/year_in_review.dart';
import 'package:muqaddim/providers/year_in_review_provider.dart';
import 'package:muqaddim/widgets/avatar.dart';
import 'package:muqaddim/widgets/icon_medallion.dart';
import 'package:muqaddim/widgets/medal_badge.dart';
import 'package:muqaddim/widgets/member_streak_card.dart';
import 'package:muqaddim/features/shared/leaderboard_screen.dart';
import 'package:muqaddim/models/leaderboard_standing.dart';
import 'package:muqaddim/providers/finance_attention_provider.dart';
import 'package:muqaddim/providers/finance_provider.dart';
import 'package:muqaddim/features/auth/onboarding/onboarding_state.dart';
import 'package:muqaddim/widgets/activity_row.dart';
import 'package:muqaddim/widgets/app_card.dart';
import 'package:muqaddim/widgets/app_header.dart';
import 'package:muqaddim/widgets/empty_state.dart';
import 'package:muqaddim/widgets/error_state.dart';
import 'package:muqaddim/widgets/primary_button.dart';
import 'package:muqaddim/widgets/shimmer_list.dart';
import 'package:muqaddim/widgets/status_badge.dart';
import 'package:muqaddim/widgets/cockpit_grid.dart';
import 'package:muqaddim/widgets/dashboard_header.dart';
import 'package:muqaddim/widgets/daily_hadith_card.dart';
import 'package:muqaddim/widgets/progress_card.dart';
import 'package:muqaddim/widgets/section_header.dart';

/// Renders the dashboard design system to a PNG so it can be LOOKED at.
///
/// Not a correctness test — it asserts nothing about behaviour. It exists
/// because a design system is the one kind of code you cannot review by
/// reading it, and `flutter test --update-goldens` is the cheapest way to get
/// a real frame out of Flutter without a device.
///
/// Tagged `preview` so it is excluded from ordinary runs:
///   flutter test --update-goldens --tags preview

/// ⚠️ THE CLOCK IS PINNED, AND IT HAD TO BE.
///
/// `DashboardHeader` draws a prayer strip with the next prayer lit, read off
/// `DateTime.now()`. Six goldens contain that header, so all six went red the
/// moment the wall clock crossed a prayer time — a suite that fails on its own
/// overnight, on nobody's change. The damage is not the red: it is that the
/// only way to clear it is `--update-goldens`, which teaches everyone to
/// re-baseline without looking, and that is how a real visual regression gets
/// waved through.
///
/// Mid-morning, deliberately: between Fajr and Dhuhr, so the lit pip is a
/// middle one and the strip renders with slots on both sides of it.
final previewClock = DateTime(2026, 8, 30, 10, 30);

void main() {
  secondaryPreview();
  financePreview();
  financeChartsPreview();
  memberLadderPreview();
  leaderboardPreview();
  statesPreview();
  authPreview();
  onboardingPreview();
  cataloguePreview();
  hadithPreview();
  profilePreview();
  yearInReviewPreview();
  officeOrientationPreview();
  // Shared with every other file that writes a golden — see
  // `test/support/preview_fonts.dart` for why it is not inlined here any more.
  setUpAll(loadPreviewFonts);

  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('dashboard system — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                DashboardHeader(
                  name: 'Nazim',
                  subtitle: 'Nazim  ·  12 Rufqa  ·  128 members',
                  now: previewClock,
                ),
                ProgressCard(
                  value: 0.84,
                  title: 'Organization',
                  subtitle: '21 of 25 Rudad submitted  ·  4 outstanding',
                  onTap: () {},
                ),
                const SectionHeader(title: 'Quick Cockpit'),
                CockpitGrid(
                  crossAxisCount: 3,
                  cards: [
                    CockpitCardData(
                      label: 'Circle\nReports',
                      icon: Icons.donut_large_rounded,
                      accentColor: colorRed,
                      isAlert: true,
                      statusBadge: '3 due',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Finance\n& Aanat',
                      icon: Icons.account_balance_wallet_rounded,
                      statusBadge: '142k',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Program\nAttendance',
                      icon: Icons.event_available_rounded,
                      statusBadge: '12 held',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Library\n& Books',
                      icon: Icons.menu_book_rounded,
                      statusBadge: '5 out',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Member\nHub',
                      icon: Icons.people_alt_rounded,
                      statusBadge: '128 act',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Circles\n& Bazm',
                      icon: Icons.account_tree_rounded,
                      statusBadge: '5c·20p',
                      onTap: () {},
                    ),
                  ],
                ),
                const SectionHeader(title: 'Recent Activities'),
                const ActivityRow(
                  actor: 'Muhammad Adil',
                  description: 'Gulshan Circle Rudad submitted',
                  timestamp: '2:00 PM',
                ),
                const ActivityRow(
                  actor: 'Bilal Ahmed',
                  description: 'Pocket 4 programme logged — 23 attended',
                  timestamp: '2:23 PM',
                ),
                const ActivityRow(
                  actor: 'Usman Tariq',
                  description: 'Expense of PKR 4,500 sent to Finance',
                  timestamp: 'Yesterday',
                ),
              ],
            ),
          ),
        ),
      )));

      // Settle the entry animations and the ring tween.
      await tester.pumpAndSettle(const Duration(seconds: 2));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/dashboard_$name.png'),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SECONDARY-SCREEN SYSTEM
// ═══════════════════════════════════════════════════════════════════════════
//
// The dashboards had a preview and the other ~60 screens did not, which is a
// large part of why they drifted: the pieces they are built from were never
// looked at, only read. This renders the shared vocabulary those screens
// actually use — the app bar, the standard row, the inputs, the chips, the
// buttons, the skeleton, and the two states every list can land in.
void secondaryPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('secondary system — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2600);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppHeader(
              title: 'Books',
              subtitle: '3 titles  ·  1 on loan',
              bottom: HeaderSearchField(
                  hint: 'Search by title or author', onChanged: (_) {}),
              bottomHeight: HeaderSearchField.height,
              actions: [
                IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.ios_share_rounded)),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {},
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Book'),
            ),
            body: ListView(
              padding: const EdgeInsets.only(bottom: spaceXL),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Wrap(spacing: spaceSmall, children: [
                    const Chip(label: Text('All')),
                    Chip(
                      label: const Text('On loan'),
                      backgroundColor: context.accent.withValues(alpha: 0.16),
                    ),
                    const Chip(label: Text('PDF')),
                  ]),
                ),
                const SectionHeader(
                    title: 'Catalogue', actionLabel: 'View all'),
                AppCard(
                  title: 'Tafheem-ul-Quran, Volume 1',
                  subtitle: 'Syed Abul A\'la Maududi  ·  3 of 5 available',
                  accentStripeColor: colorPrimary,
                  onTap: () {},
                ),
                AppCard(
                  title: 'Islami Nizam-e-Zindagi',
                  subtitle: 'Overdue since 12 Rajab  ·  Bilal Ahmed',
                  isAlert: true,
                  trailing: const StatusBadge(status: BadgeStatus.overdue),
                  onTap: () {},
                ),
                AppCard(
                  title: 'Khilafat-o-Malookiyat',
                  subtitle: 'Syed Abul A\'la Maududi',
                  trailingText: 'PKR 1,250',
                  onTap: () {},
                ),
                const SectionHeader(title: 'Loading', tight: true),
                const SizedBox(height: 190, child: ShimmerList(itemCount: 2)),
                const SectionHeader(title: 'Actions', tight: true),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Column(children: [
                    PrimaryButton(
                        label: 'Add Book',
                        icon: Icons.add_rounded,
                        onPressed: () {}),
                    const SizedBox(height: spaceMedium),
                    const PrimaryButton(label: 'Saving', isLoading: true),
                    const SizedBox(height: spaceMedium),
                    OutlinedButton(
                        onPressed: () {}, child: const Text('Export CSV')),
                  ]),
                ),
              ],
            ),
          ),
        ),
      )));

      // NOT pumpAndSettle: the skeleton shimmer and the loading button repeat
      // forever by design, so nothing ever settles. Pump a fixed number of
      // frames instead, landing mid-shimmer where the sweep is visible.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/secondary_$name.png'),
      );
    });
  }
}

/// The two states every list screen can land in, on their own frame.
///
/// Separate from [secondaryPreview] because they are full-height compositions:
/// stacked under the row samples they simply fell off the bottom of the
/// capture, which is a good reminder that a preview only proves what is
/// actually inside the frame.
void statesPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('states — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 1800);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: EmptyState(
                    illustration: EmptyStateArt.books,
                    title: 'No books yet',
                    subtitle: 'Add the first title to start the catalogue.',
                    action: SizedBox(
                      width: 220,
                      child: PrimaryButton(
                        label: 'Add Book',
                        icon: Icons.add_rounded,
                        onPressed: () {},
                      ),
                    ),
                  ),
                ),
                Divider(color: context.hairline, height: 1),
                Expanded(
                  child: ErrorState.fromError(
                      Exception('failed host lookup'), () {}),
                ),
              ],
            ),
          ),
        ),
      )));

      await tester.pumpAndSettle(const Duration(seconds: 2));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/states_$name.png'),
      );
    });
  }
}

/// The sign-in screen, which is the first thing anyone ever sees and was the
/// last screen in the app with no gradient on it.
void authPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('login — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2200);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: mode,
          debugShowCheckedModeBanner: false,
          home: const LoginScreen(),
        ),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/login_$name.png'),
      );
    });
  }
}

/// The register flow's shared chrome. All six onboarding screens wear
/// OnboardingScaffold, so this one frame covers the whole flow.
void onboardingPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('onboarding — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 1800);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => OnboardingScaffold(
            step: 3,
            bottom: PrimaryButton(label: 'Continue', onPressed: () {}),
            child: ListView(
              children: [
                const SizedBox(height: spaceLarge),
                Text('What should we call you?',
                    style: AppTextStyles.displayLarge
                        .copyWith(color: context.textPrimary)),
                const SizedBox(height: spaceSmall),
                Text(
                  'Your circle In-Charge will see this name on the roster.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textSecondary),
                ),
                const SizedBox(height: spaceLarge),
                const TextField(
                  decoration: InputDecoration(
                    labelText: 'Full name',
                    hintText: 'Muhammad Adil',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/onboarding_$name.png'),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// FINANCE
// ═══════════════════════════════════════════════════════════════════════════
//
// The Finance dashboard was rebuilt around a different idea — position, then
// what needs you, rather than seven stacked bands of totals. That is a claim
// about how a screen READS, and a claim about reading can only be checked by
// looking.
//
// These are the REAL widgets, not a reconstruction. `FinancePositionCard` and
// `FinanceAttentionRow` are public precisely so this preview renders what
// ships; a preview of a copy would go green while the real screen drifted.
void financePreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('finance — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      const summary = MonthlySummary(
        year: 2026,
        month: 8,
        aanat: 48200,
        fund: 12500,
        zaatiAanat: 9300,
        zakatReceived: 24000,
        expenses: 51400,
        zakatSubmitted: 24000,
        markaz: 15000,
      );

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                DashboardHeader(
                  name: 'Adil',
                  subtitle: 'Finance · August 2026',
                  now: previewClock,
                ),

                // The blocking alert, in its above-the-fold treatment.
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                      spaceScreen, spaceStandard, spaceScreen, 0),
                  child: FinanceAttentionRow(
                    alert: true,
                    item: AttentionItem(
                      label: 'Pocket expenses submitted',
                      detail: '4 still with the Bazm In-Charge. Closing now '
                          'would lock them out of this month permanently.',
                      icon: Icons.pending_actions_rounded,
                      level: AttentionLevel.blocking,
                    ),
                  ),
                ),

                const FinancePositionCard(summary: summary, closed: false),

                const SectionHeader(title: 'Ledgers'),
                CockpitGrid(
                  crossAxisCount: 2,
                  cards: [
                    CockpitCardData(
                      label: 'Collection',
                      subtitle: pkr(70000),
                      icon: Icons.volunteer_activism_rounded,
                      statusBadge: 'Inflow',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Expenses',
                      subtitle: pkr(51400),
                      icon: Icons.receipt_long_rounded,
                      statusBadge: 'Outflow',
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'By Circle',
                      subtitle: 'Who brings in, who spends',
                      icon: Icons.donut_small_rounded,
                      onTap: () {},
                    ),
                    CockpitCardData(
                      label: 'Zakat',
                      subtitle: pkr(24000),
                      icon: Icons.shield_moon_rounded,
                      statusBadge: 'Held',
                      onTap: () {},
                    ),
                  ],
                ),

                const SectionHeader(title: 'Needs you', isAlert: true),
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                      spaceScreen, 0, spaceScreen, spaceSmall),
                  child: FinanceAttentionRow(
                    item: AttentionItem(
                      label: 'Markaz submitted',
                      detail: 'No submission recorded for August.',
                      icon: Icons.account_balance_rounded,
                      level: AttentionLevel.warning,
                      route: '/finance/markaz',
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                      spaceScreen, 0, spaceScreen, spaceSmall),
                  child: FinanceAttentionRow(
                    item: AttentionItem(
                      label: 'Aanat still outstanding',
                      detail:
                          '10 of 28 Muawineen have not contributed for August.',
                      icon: Icons.volunteer_activism_rounded,
                      level: AttentionLevel.info,
                      route: '/finance/collection',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/finance_$name.png'),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// FINANCE — YEAR STRIP + BUDGET RING
// ═══════════════════════════════════════════════════════════════════════════
//
// Two claims that can only be checked by looking: that twelve paired bars read
// as a year rather than as noise, and that a ring past 100% still reads as
// over rather than as nearly-done.
//
// The strip's month data is deliberately uneven — a quiet March, a heavy
// August, an empty December — because a strip of twelve equal bars would look
// fine no matter what the geometry did.
void financeChartsPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('finance charts — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 1900);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      const flows = [
        MonthFlow(month: 1, inflow: 62000, outflow: 41000),
        MonthFlow(month: 2, inflow: 58000, outflow: 52000),
        MonthFlow(month: 3, inflow: 12000, outflow: 9000),
        MonthFlow(month: 4, inflow: 71000, outflow: 44000),
        MonthFlow(month: 5, inflow: 66000, outflow: 71000),
        MonthFlow(month: 6, inflow: 59000, outflow: 38000),
        MonthFlow(month: 7, inflow: 81000, outflow: 55000),
        MonthFlow(month: 8, inflow: 94000, outflow: 90400),
        MonthFlow(month: 9, inflow: 44000, outflow: 39000),
        MonthFlow(month: 10, inflow: 51000, outflow: 33000),
        MonthFlow(month: 11, inflow: 38000, outflow: 47000),
        MonthFlow(month: 12, inflow: 0, outflow: 0),
      ];

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            body: ListView(
              padding: const EdgeInsets.only(top: spaceLarge),
              children: [
                const SectionHeader(title: 'The year'),
                const YearStrip(months: flows, selected: 8),
                const SectionHeader(title: 'Budget — under'),
                Padding(
                  padding: const EdgeInsets.all(spaceScreen),
                  child: Row(children: [
                    ProgressRing(value: 0.62, color: context.accent, size: 88),
                    const SizedBox(width: spaceStandard),
                    Text('PKR 62,000 spent\nPKR 38,000 left of 100,000',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary)),
                  ]),
                ),
                const SectionHeader(title: 'Budget — over', isAlert: true),
                Padding(
                  padding: const EdgeInsets.all(spaceScreen),
                  child: Row(children: [
                    // 1.4 — the arc must fill once and stop, and the number
                    // must still say 140%.
                    const ProgressRing(value: 1.4, color: colorRed, size: 88),
                    const SizedBox(width: spaceStandard),
                    Text('PKR 140,000 spent\nPKR 40,000 over 100,000',
                        style:
                            AppTextStyles.bodyMedium.copyWith(color: colorRed)),
                  ]),
                ),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/finance_charts_$name.png'),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// MEMBER — the revamped progress card and its ladder
// ═══════════════════════════════════════════════════════════════════════════
//
// The claim being checked: a member on ZERO sees a ladder worth climbing, and
// a member mid-way sees how far the next rung is. The old card rendered the
// tiers only once one was already reached, so the person who most needed the
// ladder — a new member — saw nothing at all.
//
// Both states are rendered together because the empty one is the state every
// member starts in and the one that was never looked at.
void memberLadderPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('member ladder — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 1700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            body: ListView(
              padding: const EdgeInsets.only(top: spaceLarge),
              children: const [
                SectionHeader(title: 'Brand new member'),
                MemberStreakCard(streak: 0, longest: 0),
                SectionHeader(title: 'Seven in a row'),
                MemberStreakCard(streak: 7, longest: 9),
                SectionHeader(title: 'Every tier earned'),
                MemberStreakCard(streak: 61, longest: 61),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/member_ladder_$name.png'),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// LEADERBOARD — gradient header card, segmented control, ranked + building
// ═══════════════════════════════════════════════════════════════════════════
//
// Renders `LeaderboardHeaderCard` and `LeaderboardRow` directly with fixture
// data rather than the full `LeaderboardScreen` — the same choice
// `memberLadderPreview` makes for `MemberStreakCard` just above. The screen
// itself is wired to three Supabase RPCs through `currentProfileProvider` and
// the three board providers; standing those up would mean faking a signed-in
// session for a screenshot. The two widgets below carry the entire visual
// claim being checked — the gradient card and the ranked-vs-building row —
// and are real production widgets, not a re-typed approximation of them.
//
// ⚠️ THIS IS A TRANSCRIPT OF LIVE DATA, NOT INVENTED — captured 2026-09-04
// by calling `leaderboard_circles()`, `leaderboard_pockets()` and
// `leaderboard_members()` as a seeded member of CIRCLE NOOR (viewer: Waqas
// Ahmed). Every name, streak and consistency figure below is a value one of
// those RPCs actually returned that day, not a plausible-looking number
// picked for the screenshot — the owner's instruction was explicit: no fake
// data, real data only. Two fields are the exception, and neither is
// user-facing: `entityId` is a placeholder slug standing in for the real
// opaque UUID (no widget below ever renders it), and `prevRankPosition` was
// not part of the query the owner ran, so every row carries `null` there —
// harmless, because nothing in this file reads it yet (grep `lib/` for
// `prevRankPosition` before adding anything that would).
//
// To refresh: sign in as a seeded member, call the three RPCs again, and
// replace the literals below with whatever comes back — the shape of the
// output, not just the numbers. Two things this transcript happens to
// contain that a hand-picked fixture would be tempted to smooth away:
//   - a genuine RANK() tie: on the members board, Adeel Rashid and Junaid
//     Baig both sit at rank_position 2, and the row after them is 4, not 3.
//     That gap is `RANK()` behaving correctly, not a bug to "fix" away.
//   - a genuine unranked circle: CIRCLE TAQWA has is_ranked: false (below
//     the 3-member floor) and belongs in the BUILDING section with no rank
//     number.
//
// Two goldens, not one, because no single board shows everything this
// transcript demonstrates. `LeaderboardStanding.isRanked` is hardcoded true
// on every member row (see the model's own doc comment), so a BUILDING row
// can never occur on the members board — only circles and pockets ever go
// unranked. And `streak` is a real measured number only on the members
// board; circles and pockets hardcode it to 0. So:
//   - CIRCLES: the header card, the ranked list, and the one real BUILDING
//     row (CIRCLE TAQWA).
//   - MEMBERS: the tie, and real streak badges instead of hardcoded zeros.
void leaderboardPreview() {
  // CIRCLE NOOR — Waqas Ahmed's own circle, rank 2 of 4.
  const ownCircle = LeaderboardStanding(
    rankPosition: 2,
    prevRankPosition: null,
    entityId: 'circle-noor',
    displayName: 'CIRCLE NOOR',
    avatarUrl: null,
    streak: 0,
    consistency: 0.6000,
    isRanked: true,
    isMine: true,
  );

  // `leaderboard_circles()` — 4 rows, captured live.
  const circles = [
    LeaderboardStanding(
      rankPosition: 1,
      prevRankPosition: null,
      entityId: 'circle-jama',
      displayName: 'CIRCLE JAMA',
      avatarUrl: null,
      streak: 0,
      consistency: 1.0000,
      isRanked: true,
      isMine: false,
    ),
    // Matches the header card's own standing above — the same circle, the
    // same position, so the two bands of this golden agree with each other.
    ownCircle,
    LeaderboardStanding(
      rankPosition: 3,
      prevRankPosition: null,
      entityId: 'circle-firdaus',
      displayName: 'CIRCLE FIRDAUS',
      avatarUrl: null,
      streak: 0,
      consistency: 0.2500,
      isRanked: true,
      isMine: false,
    ),
  ];

  const building = [
    // Real below-the-floor circle: CIRCLE TAQWA has 2 active members
    // against a 3-member ranking floor. rank_position is null here — not
    // whatever `RANK()` artefact the RPC actually emitted for it — because
    // `LeaderboardStanding` forces that regardless of isRanked, same as
    // `fromJson` does for a real row (Spec §4: no rank number, ever).
    LeaderboardStanding(
      rankPosition: null,
      prevRankPosition: null,
      entityId: 'circle-taqwa',
      displayName: 'CIRCLE TAQWA',
      avatarUrl: null,
      streak: 0,
      consistency: 0.0000,
      isRanked: false,
      isMine: false,
    ),
  ];

  // `leaderboard_members()` — 5 rows, CIRCLE NOOR's own roster. Contains the
  // genuine RANK() tie described above: two rows share rank_position 2, and
  // the next is 4.
  const members = [
    LeaderboardStanding(
      rankPosition: 1,
      prevRankPosition: null,
      entityId: 'member-tariq-farooq',
      displayName: 'Tariq Farooq',
      avatarUrl: null,
      streak: 4,
      consistency: 0,
      isRanked: true,
      isMine: false,
    ),
    LeaderboardStanding(
      rankPosition: 2,
      prevRankPosition: null,
      entityId: 'member-adeel-rashid',
      displayName: 'Adeel Rashid',
      avatarUrl: null,
      streak: 3,
      consistency: 0,
      isRanked: true,
      isMine: false,
    ),
    // The tie: same rank_position 2 as the row above.
    LeaderboardStanding(
      rankPosition: 2,
      prevRankPosition: null,
      entityId: 'member-junaid-baig',
      displayName: 'Junaid Baig',
      avatarUrl: null,
      streak: 3,
      consistency: 0,
      isRanked: true,
      isMine: false,
    ),
    // rank_position jumps to 4, not 3 — RANK() skips over the tied slot.
    LeaderboardStanding(
      rankPosition: 4,
      prevRankPosition: null,
      entityId: 'member-zubair-malik',
      displayName: 'Zubair Malik',
      avatarUrl: null,
      streak: 2,
      consistency: 0,
      isRanked: true,
      isMine: false,
    ),
    LeaderboardStanding(
      rankPosition: 5,
      prevRankPosition: null,
      entityId: 'member-waqas-ahmed',
      displayName: 'Waqas Ahmed',
      avatarUrl: null,
      streak: 1,
      consistency: 0,
      isRanked: true,
      isMine: true,
    ),
  ];

  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    // ⚠️ REDESIGNED (BUILD_23). The owner rejected the previous version — a
    // gradient card and a flat list of rows — as generic. This scene now
    // renders the real app bar, the podium, and the ornamental close, in
    // addition to the widgets it always rendered, so the golden actually
    // shows the redesign rather than the layout it replaced.
    testWidgets('leaderboard — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      // ⚠️ THE COUNTDOWN LINE READS THE CLOCK. `previewClock` is the SAME
      // pinned instant `DashboardHeader` uses everywhere else in this file —
      // see the note on it above `main()`. Computed here with the exact
      // function the real screen calls, so this golden and the real
      // countdown can never quietly drift apart from each other. Shown here
      // because CIRCLES is a sealed board — see `LeaderboardScreen.build`'s
      // own comment for why MEMBERS (below) never shows this line.
      final daysLeft = daysUntilNextLeaderboardReveal(previewClock);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            // The real, solid, flat app bar — not the gradient `AppHeader`
            // every other screen wears. See `LeaderboardAppBar`'s own doc
            // comment for why this screen departs from that.
            appBar: LeaderboardAppBar(onHonours: () {}),
            body: ListView(
              padding: const EdgeInsets.only(top: spaceLarge, bottom: spaceXL),
              children: [
                const LeaderboardHeaderCard(standing: ownCircle, board: LeaderboardBoard.circles),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceMedium, spaceScreen, 0),
                  // The real widget, not a re-typed Row — see its own doc
                  // comment on why it is public.
                  child: LeaderboardCountdownLine(daysLeft: daysLeft),
                ),
                LeaderboardTabs(
                  selected: LeaderboardBoard.circles,
                  onSelected: (_) {},
                ),
                // All 3 ranked circles fit on the podium itself — this
                // transcript has no 4th-place-and-below circle, so
                // `RankProgressHeader` is demonstrated in the MEMBERS scene
                // below instead, where a real one exists.
                const LeaderboardPodium(
                    standings: circles, board: LeaderboardBoard.circles),
                const SectionHeader(title: 'Building'),
                const LeaderboardListCard(
                    rows: building, board: LeaderboardBoard.circles),
                const LeaderboardClosingOrnament(),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/leaderboard_$name.png'),
      );
    });

    // The MEMBERS board — the only one of the three where a tie and a real
    // (non-zero, non-hardcoded) streak badge can appear together, and the one
    // with a genuine 4th-and-5th place to demonstrate `RankProgressHeader`
    // and the card list beneath the podium. No countdown line and no header
    // card here, matching what the real MEMBERS board never shows (see
    // `LeaderboardScreen.build`'s own comment on why the countdown is hidden
    // on this board specifically).
    testWidgets('leaderboard members — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2000);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            body: ListView(
              padding: const EdgeInsets.only(top: spaceLarge, bottom: spaceXL),
              children: [
                LeaderboardTabs(
                  selected: LeaderboardBoard.members,
                  onSelected: (_) {},
                ),
                // Tariq (1), Adeel (2) and Junaid (2) — the genuine tie, on
                // the podium itself. Each disc shows its OWN rank_position,
                // so the tie renders as two discs both reading "2", honestly.
                LeaderboardPodium(
                  standings: members.take(3).toList(),
                  board: LeaderboardBoard.members,
                ),
                const RankProgressHeader(),
                // Zubair (4th — RANK() skips 3 after the tie) and Waqas
                // (5th, the viewer).
                LeaderboardListCard(
                    rows: members.skip(3).toList(),
                    board: LeaderboardBoard.members),
                const LeaderboardClosingOrnament(),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/leaderboard_members_$name.png'),
      );
    });
  }
}

/// The catalogue, with a deliberately awkward shelf.
///
/// The demo rows are not a tidy sample. They are chosen to break the layout if
/// it can be broken: a title long enough to wrap twice, Urdu and Arabic script
/// next to Latin, a book with no author, one fully lent out, and a PDF whose
/// file has not been uploaded — every card state on one screen, because the
/// point of a preview is to look at the ones you would not have thought to try.
class _DemoBooks extends BooksNotifier {
  @override
  Future<List<Book>> build() async => [
        for (final j in const [
          {
            'id': '1',
            'title': 'Riyad as-Salihin',
            'author': 'Imam an-Nawawi',
            'format': 'pdf',
            'pdf_url': 'https://example.org/riyad.pdf',
            'total_copies': 1,
          },
          {
            'id': '2',
            'title': 'تفسیر ابن کثیر — جلد اول',
            'author': 'ابن کثیر',
            'format': 'pdf',
            'pdf_url': 'https://example.org/tafsir.pdf',
            'total_copies': 1,
          },
          {
            'id': '3',
            'title': 'The Sealed Nectar: Biography of the Noble Prophet, '
                'peace be upon him',
            'author': 'Safi-ur-Rahman al-Mubarakpuri',
            'format': 'physical',
            'total_copies': 3,
            'copies_on_loan': 1,
            'copies_available': 2,
          },
          {
            'id': '4',
            'title': 'Fortress of the Muslim',
            'format': 'pdf',
            'pdf_url': 'https://example.org/hisnul.pdf',
            'total_copies': 1,
          },
          {
            'id': '5',
            'title': 'ACCA F3 — Financial Accounting',
            'author': 'Study text',
            'format': 'physical',
            'total_copies': 2,
            'copies_on_loan': 2,
            'copies_available': 0,
          },
          {
            'id': '6',
            'title': 'Islami Jamiat Talaba — Dastoor',
            'author': null,
            'format': 'pdf',
            'total_copies': 1,
          },
          {
            'id': '7',
            'title': 'Sahih al-Bukhari',
            'author': 'Muhammad al-Bukhari',
            'format': 'physical',
            'total_copies': 5,
            'copies_on_loan': 0,
            'copies_available': 5,
          },
        ])
          Book.fromJson(Map<String, dynamic>.from(j)),
      ];
}

void cataloguePreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('catalogue — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2200);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        overrides: [booksNotifierProvider.overrideWith(_DemoBooks.new)],
        child: MaterialApp(
          theme: buildAppTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: mode,
          debugShowCheckedModeBanner: false,
          // A MEMBER's view — `canBorrow: true` — so the physical rows show
          // their live count and the Borrow action. The guest's view differs
          // only in that those two disappear; nothing is hidden from them.
          home: const CatalogueScreen(canBorrow: true),
        ),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/catalogue_$name.png'),
      );
    });
  }
}

/// The header and the hadith together, which is the only way to judge either.
///
/// The card floats UP into the header's bottom edge, so neither widget is
/// right on its own — the join is the design, and a screenshot of the card
/// alone would show a shadow with nothing above it to explain the lift.
void hadithPreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('hadith — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 1400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: mode,
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                DashboardHeader(
                  name: 'New User',
                  subtitle: 'Your request is with circle Jama',
                  showAvatar: true,
                  now: previewClock,
                ),
                const DailyHadithCard(hadiths: [
                  {
                    'category': 'general',
                    'english_meaning':
                        'The believers most complete in faith are those best '
                            'in character, and the best of you are those best to '
                            'their families.',
                    'urdu_meaning':
                        'اہلِ ایمان میں سب سے کامل وہ ہیں جن کے اخلاق اچھے ہوں۔',
                    'narrator': 'Abu Hurairah',
                    'collection': 'Tirmidhi',
                    'reference': '1162',
                  },
                ]),
                const SectionHeader(title: 'Yours already'),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/hadith_$name.png'),
      );
    });
  }
}

/// The member's own profile — rebuilt on 2026-09-06 against the owner's
/// reference, which replaced a flat column of label/value rows with grouped
/// cards, leading icons and a strip of stat tiles.
///
/// ⚠️ THE REAL WIDGETS, NOT AN APPROXIMATION. `ProfileGroupCard`,
/// `ProfileDetailRow` and `ProfileStatTile` are public for exactly this — see
/// the note on `ProfileGroupCard`. The screen itself cannot be pumped here: it
/// is a `ConsumerStatefulWidget` reading Supabase-backed providers, so this
/// composes its parts with fixture data the same way the leaderboard scenes do.
void profilePreview() {
  for (final (name, mode) in [
    ('light', ThemeMode.light),
    ('dark', ThemeMode.dark)
  ]) {
    testWidgets('profile — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        theme: buildAppTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.pageSurface,
            appBar: const AppHeader(title: 'My Profile'),
            body: ListView(
              padding: const EdgeInsets.only(bottom: spaceXL),
              children: [
                const SizedBox(height: spaceLarge),
                const Center(
                  child: Avatar(
                      url: null,
                      name: 'Waqas Ahmed',
                      size: MedallionSize.large),
                ),
                const SizedBox(height: spaceMedium),
                Center(
                  child: Text('Waqas Ahmed',
                      style: AppTextStyles.headlineLarge
                          .copyWith(color: context.textPrimary)),
                ),
                const SectionHeader(title: 'Your details'),
                ProfileGroupCard(children: [
                  ProfileDetailRow(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: '+92 300 1234567',
                    onTap: () {},
                  ),
                  const ProfileDetailRow(
                    icon: Icons.groups_outlined,
                    label: 'Circle',
                    value: 'Gulshan Circle',
                  ),
                  const ProfileDetailRow(
                    icon: Icons.event_outlined,
                    label: 'Joined',
                    value: '14/3/2026',
                  ),
                ]),
                const SectionHeader(title: 'Attendance'),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ProfileStatTile(
                            icon: Icons.local_fire_department_rounded,
                            value: '29',
                            label: 'In a row',
                            tint: colorStreak,
                          ),
                        ),
                        SizedBox(width: spaceMedium),
                        Expanded(
                          child: ProfileStatTile(
                            icon: Icons.trending_up_rounded,
                            value: '31',
                            label: 'Best run',
                          ),
                        ),
                        SizedBox(width: spaceMedium),
                        Expanded(
                          child: ProfileStatTile(
                            icon: Icons.groups_2_outlined,
                            value: '142',
                            label: 'Attended',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionHeader(title: 'Medals'),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: spaceScreen),
                  // A mixed holding — one gold and two silvers — which is the
                  // case the per-tier count exists for.
                  child: MedalRow(
                    counts: [(medal: 1, count: 1), (medal: 2, count: 2)],
                    showLabels: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      )));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/profile_$name.png'),
      );
    });
  }
}

/// The year-end ceremony — the private slideshow a member gets when a year
/// turns.
///
/// ⚠️ THE REAL SCREEN, with its provider overridden. `YearInReviewScreen` reads
/// `myYearInReviewProvider`, which calls an RPC — so this supplies a fixture
/// through a `ProviderScope` override rather than rebuilding the slides by
/// hand. Composing an approximation of a ceremony would be reviewing something
/// nobody will ever see.
void yearInReviewPreview() {
  final fixture = YearInReview(
    year: 2026,
    joinedOn: DateTime(2026, 3, 14),
    joinedThisYear: true,
    gatherings: 41,
    firstGathering: DateTime(2026, 3, 21),
    lastGathering: DateTime(2026, 12, 19),
    busiestMonth: 10,
    prayers: 1284,
    fajr: 231,
    prayerDays: 302,
    books: 6,
    achievements: 9,
    bestStreak: 31,
    medals: const {1: 1, 2: 2},
    moments: [
      YearMoment(
          kind: 'joined', on: DateTime(2026, 3, 14), label: 'You joined Muqaddim'),
      YearMoment(
          kind: 'first',
          on: DateTime(2026, 3, 21),
          label: 'Your first gathering of the year'),
      YearMoment(
          kind: 'achievement',
          on: DateTime(2026, 5, 2),
          label: 'Ten gatherings in a row'),
      YearMoment(
          kind: 'book',
          on: DateTime(2026, 6, 9),
          label: 'You borrowed Tafheem-ul-Quran'),
      YearMoment(
          kind: 'medal',
          on: DateTime(2026, 8, 30),
          label: 'Silver — second on the board',
          medal: 2),
      YearMoment(
          kind: 'medal',
          on: DateTime(2026, 11, 9),
          label: 'Gold — first on the board',
          medal: 1),
    ],
  );

  // ⚠️ THE SCREEN WAS REBUILT FROM THE GROUND UP, so these captures were too.
  // It is no longer a plate over notes and no longer scrolls: it is a numbered
  // sequence on an arc, advanced by a vertical fling. Captures that dragged a
  // CustomScrollView would now be filing the same opening frame under four
  // different names.
  for (final at in [0, 2]) {
    testWidgets('year in review — chapter ${at + 1}', (tester) async {
      tester.view.physicalSize = const Size(1170, 2000);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        overrides: [myYearInReviewProvider(2026).overrideWith((ref) => fixture)],
        child: MaterialApp(
          theme: buildAppTheme(),
          debugShowCheckedModeBanner: false,
          home: const YearInReviewScreen(year: 2026),
        ),
      ));
      await tester.pumpAndSettle();

      for (var i = 0; i < at; i++) {
        await tester.fling(
            find.byType(MaterialApp), const Offset(0, -160), 700);
        await tester.pumpAndSettle();
      }

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/year_in_review_ch${at + 1}.png'),
      );
    });
  }

  // ⚠️ A QUIET YEAR IS A SHORT SEQUENCE, NOT AN EMPTY ONE. Chapters are only
  // written where a figure exists, so this proves the arc still reads with two
  // stops rather than five.
  testWidgets('year in review — a quiet year', (tester) async {
    tester.view.physicalSize = const Size(1170, 2000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final thin = YearInReview(
      year: 2026,
      joinedOn: DateTime(2026, 11, 2),
      joinedThisYear: true,
      gatherings: 1,
      firstGathering: DateTime(2026, 11, 9),
      lastGathering: DateTime(2026, 11, 9),
      busiestMonth: 11,
      prayers: 20,
      fajr: 0,
      prayerDays: 0,
      books: 0,
      achievements: 0,
      bestStreak: 0,
      medals: const {},
      moments: const [],
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [myYearInReviewProvider(2026).overrideWith((ref) => thin)],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const YearInReviewScreen(year: 2026),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview/year_in_review_quiet.png'),
    );
  });

  // 320dp at 1.6 text scale is this project's binding constraint.
  testWidgets('year in review — 320dp at 1.6 text scale', (tester) async {
    tester.view.physicalSize = const Size(960, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [myYearInReviewProvider(2026).overrideWith((ref) => fixture)],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: YearInReviewScreen(year: 2026),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview/year_in_review_tight.png'),
    );
  });

}

/// The orientation a new office-holder is shown once.
///
/// ⚠️ THE REAL SCREEN, with its provider overridden — same reasoning as the
/// Year in Review above. Four offices are captured because the chapters are
/// per-office: a Nazim and a Library Rufqa share a world and not a single
/// line of content, so one capture proves nothing about the other.
void officeOrientationPreview() {
  OfficeOverview office(String office, String? scope,
          {String? predecessor,
          DateTime? since,
          Map<String, Object?> figures = const {}}) =>
      OfficeOverview(
        office: office,
        scopeName: scope,
        holderName: 'Bilal Ahmed',
        predecessorName: predecessor,
        predecessorSince: since,
        figures: figures,
      );

  final scenes = <String, OfficeOverview>{
    'nazim': office('nazim', 'Halqa Paposh',
        predecessor: 'Hamza Siddiqui',
        since: DateTime(2024, 3, 1),
        figures: {
          'circles': 5,
          'pockets': 3,
          'members': 118,
          'roofka': 14,
          'programs_this_month': 9,
          'rudad_expected': 8,
          'rudad_filed': 5,
          'balance': '61985.00',
        }),
    'circle': office('circle_incharge', 'Circle Al-Badr',
        predecessor: 'Usman Tariq',
        figures: {
          'members': 24,
          'programs_this_month': 3,
          'pending_requests': 2,
        }),
    'finance': office('finance', 'the whole branch', figures: {
      'inflow_this_month': '48200.00',
      'outflow_this_month': '31750.50',
      'pocket_expenses_the_bazm_has_not_submitted': 4,
      'month_is_closed': false,
    }),
    'library': office('library', 'the catalogue',
        predecessor: 'Zaid Farooq',
        since: DateTime(2025, 8, 1),
        figures: {
          'titles': 212,
          'copies': 340,
          'on_loan': 27,
          'overdue': 3,
          'requests_waiting': 0,
        }),
  };

  for (final entry in scenes.entries) {
    // Chapter 1 is the seat and the handover; chapter 2 is the first real
    // figure. Both are captured because the two are composed differently —
    // the seat's mark is a NAME and every other mark is a NUMBER.
    for (final at in [0, 1]) {
      testWidgets('office orientation — ${entry.key}, chapter ${at + 1}',
          (tester) async {
        tester.view.physicalSize = const Size(1170, 2000);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            myOfficeOverviewProvider.overrideWith((ref) => entry.value)
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            debugShowCheckedModeBanner: false,
            home: const OfficeOrientationScreen(),
          ),
        ));
        await tester.pumpAndSettle();

        for (var i = 0; i < at; i++) {
          await tester.fling(
              find.byType(MaterialApp), const Offset(0, -160), 700);
          await tester.pumpAndSettle();
        }

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
              'preview/office_orientation_${entry.key}_ch${at + 1}.png'),
        );
      });
    }
  }

  // ⚠️ THE LAST CHAPTER CARRIES NO FIGURE, so it is the one composition the
  // captures above never photograph: a label and a sentence with no mark
  // between them, and no ghosts left below it.
  testWidgets('office orientation — what is yours now', (tester) async {
    tester.view.physicalSize = const Size(1170, 2000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        myOfficeOverviewProvider.overrideWith((ref) => scenes['circle']!)
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const OfficeOrientationScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    for (var i = 0; i < 4; i++) {
      await tester.fling(find.byType(MaterialApp), const Offset(0, -160), 700);
      await tester.pumpAndSettle();
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview/office_orientation_last.png'),
    );
  });

  // A brand-new seat with nothing behind it — the owner's "show it, minus the
  // history" case. Nothing is fabricated and no chapter carries a nought that
  // stands in for absent data.
  testWidgets('office orientation — a brand-new seat', (tester) async {
    tester.view.physicalSize = const Size(1170, 2000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        myOfficeOverviewProvider.overrideWith((ref) =>
            office('pocket_incharge', 'Pocket Al-Falah',
                figures: {'members': 6, 'programs_this_month': 0}))
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const OfficeOrientationScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview/office_orientation_new_seat.png'),
    );
  });

  // 320dp at 1.6 text scale is this project's binding constraint. The mark
  // does not scale; every word does.
  testWidgets('office orientation — 320dp at 1.6 text scale', (tester) async {
    tester.view.physicalSize = const Size(960, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        myOfficeOverviewProvider.overrideWith((ref) => scenes['nazim']!)
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: OfficeOrientationScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview/office_orientation_tight.png'),
    );
  });
}
