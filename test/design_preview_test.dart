@Tags(['preview'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/core/money.dart';
import 'package:muqaddim/features/auth/login_screen.dart';
import 'package:muqaddim/features/shared/catalogue_screen.dart';
import 'package:muqaddim/models/book.dart';
import 'package:muqaddim/providers/library_provider.dart';
import 'package:muqaddim/features/finance/finance_dashboard.dart';
import 'package:muqaddim/features/finance/year_strip.dart';
import 'package:muqaddim/features/member/member_dashboard.dart';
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
  statesPreview();
  authPreview();
  onboardingPreview();
  cataloguePreview();
  hadithPreview();
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();

    // Without this every string renders as a row of black boxes and the
    // screenshot tells you nothing about the typography.
    for (final family in ['Poppins', 'Inter', 'NotoNaskhArabic']) {
      final loader = FontLoader(family);
      for (final file in Directory('assets/fonts')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains(family))) {
        loader.addFont(
            file.readAsBytes().then((b) => ByteData.view(b.buffer)));
      }
      await loader.load();
    }

    // Icons ship with the SDK, not the app, so they need finding rather than
    // listing. Without them every Icon draws as an empty square and the
    // preview cannot show whether an icon reads at 18pt.
    //
    // ⚠️ This used to guess ONE path off `Platform.resolvedExecutable` and
    // skip silently when it missed — and it always missed. Under `flutter
    // test` the resolved executable is the engine's `flutter_tester`
    // (bin/cache/artifacts/engine/<platform>), not the Dart SDK's `bin`, so
    // the font was never loaded and every preview ever rendered had hollow
    // squares where its icons should be. A silent fallback in a tool whose
    // only job is to be looked at is worse than no tool.
    //
    // So: walk up to the SDK's `cache` directory and look under it, and SHOUT
    // if it is not there rather than quietly producing a misleading picture.
    final icons = _findMaterialIcons();
    if (icons == null) {
      // Not a test failure — the preview still renders everything else, and
      // failing the run would block a design change over a missing font.
      // ignore: avoid_print
      print('⚠️  MaterialIcons font not found — icons in this preview will '
          'render as empty squares. Do not judge iconography from it.');
    } else {
      await (FontLoader('MaterialIcons')
            ..addFont(
                icons.readAsBytes().then((b) => ByteData.view(b.buffer))))
          .load();
    }
  });


  for (final (name, mode) in [('light', ThemeMode.light), ('dark', ThemeMode.dark)]) {
    testWidgets('dashboard system — $name', (tester) async {
      tester.view.physicalSize = const Size(1170, 2300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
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
                  subtitle: 'Nazim  ·  12 Roufka  ·  128 members',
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
      ));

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

      await tester.pumpWidget(MaterialApp(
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: spaceScreen),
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
                const SizedBox(
                    height: 190, child: ShimmerList(itemCount: 2)),
                const SectionHeader(title: 'Actions', tight: true),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Column(children: [
                    PrimaryButton(
                        label: 'Add Book',
                        icon: Icons.add_rounded,
                        onPressed: () {}),
                    const SizedBox(height: spaceMedium),
                    const PrimaryButton(
                        label: 'Saving', isLoading: true),
                    const SizedBox(height: spaceMedium),
                    OutlinedButton(
                        onPressed: () {}, child: const Text('Export CSV')),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ));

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

      await tester.pumpWidget(MaterialApp(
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
      ));

      await tester.pumpAndSettle(const Duration(seconds: 2));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/states_$name.png'),
      );
    });
  }
}

/// Locate the SDK's MaterialIcons font, wherever this Flutter install put it.
///
/// Walks up from the running executable looking for the `cache` directory that
/// every Flutter SDK has under `bin/`, then checks the known locations beneath
/// it. Returns null if none of them hold the font.
File? _findMaterialIcons() {
  const relative = [
    'dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf',
    'artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];

  for (Directory? dir = File(Platform.resolvedExecutable).parent;
      dir != null && dir.path != dir.parent.path;
      dir = dir.parent) {
    if (dir.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull != 'cache') {
      continue;
    }
    for (final rel in relative) {
      final candidate = File('${dir.path}/$rel');
      if (candidate.existsSync()) return candidate;
    }
  }
  return null;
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

      await tester.pumpWidget(MaterialApp(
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
      ));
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

      await tester.pumpWidget(MaterialApp(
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
      ));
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

      await tester.pumpWidget(MaterialApp(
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
                    ProgressRing(
                        value: 0.62, color: context.accent, size: 88),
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
                    const ProgressRing(
                        value: 1.4, color: colorRed, size: 88),
                    const SizedBox(width: spaceStandard),
                    Text('PKR 140,000 spent\nPKR 40,000 over 100,000',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: colorRed)),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ));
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

      await tester.pumpWidget(MaterialApp(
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
      ));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('preview/member_ladder_$name.png'),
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
            'title': 'Islami Jamiyat Talaba — Dastoor',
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
