import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muqaddim/app/theme.dart';
import 'package:muqaddim/features/finance/finance_dashboard.dart';
import 'package:muqaddim/providers/finance_attention_provider.dart';
import 'package:muqaddim/providers/finance_provider.dart';
import 'package:muqaddim/providers/wall_provider.dart';
import 'package:muqaddim/widgets/app_card.dart';
import 'package:muqaddim/widgets/avatar.dart';
import 'package:muqaddim/widgets/app_header.dart';
import 'package:muqaddim/widgets/cockpit_grid.dart';
import 'package:muqaddim/widgets/error_state.dart';
import 'package:muqaddim/widgets/icon_medallion.dart';
import 'package:muqaddim/widgets/month_chips.dart';
import 'package:muqaddim/widgets/prayer_check_card.dart';
import 'package:muqaddim/widgets/progress_card.dart';
import 'package:muqaddim/widgets/section_header.dart';
import 'package:muqaddim/widgets/status_badge.dart';
import 'package:muqaddim/widgets/streak_badge.dart';
import 'package:muqaddim/widgets/wall_post_card.dart';

/// Lays the shared vocabulary out under the conditions that actually break
/// layout — the narrowest phone in use, and the text sizes people with poor
/// eyesight set — and fails on any `RenderFlex overflowed`.
///
/// These widgets appear on 60+ screens, so an overflow in one of them is an
/// overflow everywhere. The framework reports an overflow as a test failure, so
/// laying them out under stress IS the assertion.
void main() {
  errorStatePlacementTests();

  Future<void> layout(
    WidgetTester tester, {
    required double width,
    required double textScale,
    required Widget child,
    PreferredSizeWidget? appBar,
  }) async {
    tester.view.physicalSize = Size(width * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          appBar: appBar,
          body: SingleChildScrollView(child: child),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  // 320dp: the narrowest phone still in real use. 1.0 / 1.3 / 1.6 text scale:
  // default, "Large", and the accessibility sizes people actually run.
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.3, 1.6]) {
      final at = '@${width.toInt()}dp ×$scale';

      testWidgets('AppHeader $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          appBar: AppHeader(
            title: 'Programme Attendance',
            subtitle: 'Gulshan-e-Iqbal Circle  ·  128 members',
            bottom: HeaderSearchField(hint: 'Search', onChanged: (_) {}),
            bottomHeight: HeaderSearchField.height,
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              IconButton(onPressed: () {}, icon: const Icon(Icons.ios_share)),
            ],
          ),
          child: const SizedBox(height: 200),
        );
      });

      testWidgets('AppCard $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: Column(children: [
            AppCard(
              title: 'Tafheem-ul-Quran, Volume 1',
              subtitle: 'Syed Abul A\'la Maududi  ·  3 of 5 available',
              trailing: const StatusBadge(status: BadgeStatus.overdue),
              leading: IconMedallion.initial('Muhammad Adil'),
              onTap: () {},
            ),
            const AppCard(
              title: 'A very long programme name that will not fit on one line',
              subtitle: 'Gulshan-e-Iqbal Circle  ·  23 attended  ·  Yesterday',
              trailingText: 'PKR 1,250,000',
            ),
          ]),
        );
      });

      testWidgets('CockpitGrid $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: CockpitGrid(
            crossAxisCount: 3,
            cards: [
              for (final l in [
                'Circle\nReports',
                'Finance\n& Aanat',
                'Programme\nAttendance',
                'Library\n& Books',
                'Member\nHub',
                'Circles\n& Bazm',
              ])
                CockpitCardData(
                  label: l,
                  icon: Icons.dashboard_rounded,
                  value: 128,
                  statusBadge: '142k',
                  onTap: () {},
                ),
            ],
          ),
        );
      });


      // The catalogue's format filter. "On the shelf" is the label that runs
      // over a 320dp screen at 1.6, and it is the one that cannot be
      // shortened without changing what it means — so the row scrolls.
      testWidgets('catalogue format chips $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Row(children: [
              for (final l in ['Everything', 'PDFs', 'On the shelf'])
                Padding(
                  padding: const EdgeInsets.only(right: spaceSmall),
                  child: ChoiceChip(
                    label: Text(l),
                    selected: l == 'Everything',
                    onSelected: (_) {},
                  ),
                ),
            ]),
          ),
        );
      });

      testWidgets('MonthChips + YearStepper $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: Column(children: [
            MonthChips(selected: 8, onSelected: (_) {}, highlighted: const {1, 2, 3}),
            YearStepper(year: 2026, onChanged: (_) {}),
          ]),
        );
      });

      testWidgets('filter chip row \$at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              children: [
                for (final l in [
                  'My tasks',
                  'Assigned to others',
                  'Completed',
                  'Special Causes',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: spaceSmall),
                    child: ChoiceChip(
                      label: Text(l),
                      selected: l == 'My tasks',
                      onSelected: (_) {},
                    ),
                  ),
              ],
            ),
          ),
        );
      });


      testWidgets('role-assign confirm dialog $at', (tester) async {
        tester.view.physicalSize = Size(width * 3, 1400 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showDialog<bool>(
                    context: ctx,
                    builder: (_) => AlertDialog(
                      title: const Text('Assign this role?'),
                      content: const Text(
                        'Muhammad Adil will become Circle In-Charge.\n\n'
                        'If someone already holds this role they lose it '
                        'immediately. They keep access for 24 hours as a '
                        'handover period.',
                      ),
                      actions: [
                        TextButton(
                            onPressed: () {}, child: const Text('Cancel')),
                        FilledButton(
                            onPressed: () {}, child: const Text('Assign')),
                      ],
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      });

      testWidgets('member actions sheet $at', (tester) async {
        tester.view.physicalSize = Size(width * 3, 1400 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    builder: (_) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Padding(
                            padding: EdgeInsets.all(spaceStandard),
                            child: Column(children: [
                              Text('Muhammad Adil Siddiqui',
                                  style: AppTextStyles.headlineMedium),
                              Text('Gulshan-e-Iqbal Circle',
                                  style: AppTextStyles.bodyMedium),
                            ]),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.badge_outlined),
                            title: const Text('Change responsibility'),
                            onTap: () {},
                          ),
                          ListTile(
                            leading: const Icon(Icons.remove_circle_outline),
                            title: const Text('Clear responsibility'),
                            subtitle:
                                const Text('Stays a Roufka, holds nothing'),
                            onTap: () {},
                          ),
                          ListTile(
                            leading:
                                const Icon(Icons.south_west, color: colorRed),
                            title: const Text('Demote to member',
                                style: TextStyle(color: colorRed)),
                            subtitle: const Text(
                                'Leaves this list, returns to their circle'),
                            onTap: () {},
                          ),
                          ListTile(
                            leading: const Icon(Icons.block, color: colorRed),
                            title: const Text('Deactivate account',
                                style: TextStyle(color: colorRed)),
                            subtitle: const Text(
                                'Keeps the account, removes all authority'),
                            onTap: () {},
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      });

      testWidgets('ProgressCard + SectionHeader $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: Column(children: [
            const SectionHeader(
                title: 'Recent Activities', actionLabel: 'View all'),
            ProgressCard(
              value: 0.84,
              title: 'Organization',
              subtitle: '21 of 25 Rudad submitted  ·  4 outstanding',
              onTap: () {},
            ),
          ]),
        );
      });

      // The finance dashboard's two new bands. The position card carries the
      // one figure a Finance Roufka opens the app for, and its flow bar has
      // ALREADY shipped broken once — a childless ColoredBox under a Row's
      // default (loose) cross-axis constraints collapsed to zero height, so
      // the bar reserved its space and drew nothing. That was invisible to
      // every assertion here and was caught by looking at a rendered frame,
      // which is exactly why the preview goldens exist. This test covers the
      // failure these files CAN catch: a long figure at 1.6 text scale.
      testWidgets('FinancePositionCard $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: const FinancePositionCard(
            closed: true,
            // Deliberately in the millions: this org runs at a scale where
            // "PKR 4,812,650" is an ordinary figure, and a legend row of two
            // of them beside their dots is the widest this card ever gets.
            summary: MonthlySummary(
              year: 2026,
              month: 8,
              aanat: 2482000,
              fund: 1125000,
              zaatiAanat: 930000,
              zakatReceived: 2400000,
              expenses: 5140000,
              zakatSubmitted: 2400000,
              markaz: 1500000,
            ),
          ),
        );
      });

      testWidgets('FinanceAttentionRow $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: const Column(children: [
            FinanceAttentionRow(
              alert: true,
              item: AttentionItem(
                label: 'Pocket expenses submitted',
                detail: '4 still with the Bazm In-Charge. Closing now would '
                    'lock them out of this month permanently.',
                icon: Icons.pending_actions_rounded,
                level: AttentionLevel.blocking,
              ),
            ),
            // With a route, so the chevron competes for the same row width.
            FinanceAttentionRow(
              item: AttentionItem(
                label: 'Aanat still outstanding',
                detail: '10 of 28 Muawineen have not contributed for August.',
                icon: Icons.volunteer_activism_rounded,
                level: AttentionLevel.info,
                route: '/finance/collection',
              ),
            ),
          ]),
        );
      });

      // Five chips plus the disclosure paragraph — the densest card on the
      // member dashboard, and the one most likely to overflow a narrow phone
      // at accessibility text sizes. Wrapped in a ProviderScope so it renders
      // its unresolved state, which is the first frame every launch shows.
      testWidgets('PrayerCheckCard $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: const ProviderScope(child: PrayerCheckCard()),
        );
      });

      // The RSVP strip is three chips with long labels in a row, under a
      // count line — the shape most likely to overflow a 320dp card at 1.6.
      // `Wrap` is what makes it survive; this fails if anyone swaps it for a
      // `Row`.
      testWidgets('WallPostCard RSVP strip $at', (tester) async {
        await layout(
          tester,
          width: width,
          textScale: scale,
          child: Column(children: [
            WallPostCard(
              post: WallPost(
                id: 'w1',
                content: 'Monthly gathering at the Markaz — Friday after Isha.',
                imageUrl: null,
                authorId: 'u2',
                authorName: 'Muhammad Abdur Rahman Siddiqui',
                authorAvatarUrl: null,
                postedAt: DateTime(2026, 8, 20),
                editedAt: null,
                asksRsvp: true,
              ),
              // Three digits each: a branch-wide gathering is the case where
              // the count line is longest.
              tally: const RsvpTally(
                  yes: 128, late: 14, maybe: 37, no: 46, callMe: 9),
              myResponse: 'yes',
              onRespond: (_) {},
            ),
          ]),
        );
      });

      // The Honours podium — BUILD_18 item 15. Three columns in one Row, each
      // carrying an avatar, a rank number, a name and a streak badge. `Flexible`
      // plus the ellipsis on the name is what makes it survive; this fails if
      // either is dropped. Reproduced rather than imported because `_Podium` is
      // private to the screen, which is the same trade every case in this file
      // makes.
      testWidgets('Honours podium $at', (tester) async {
        Widget plinth(int position, String name, bool first) => Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Avatar(
                    url: null,
                    name: name,
                    size: first ? MedallionSize.large : MedallionSize.small,
                  ),
                  const SizedBox(height: spaceSmall),
                  Text('$position', style: AppTextStyles.numberMedium),
                  Text(
                    name.split(' ').first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelLarge,
                  ),
                  const SizedBox(height: spaceMicro),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: StreakBadge(streak: 128),
                  ),
                ],
              ),
            );

        await layout(
          tester,
          width: width,
          textScale: scale,
          child: Container(
            margin: const EdgeInsets.all(spaceScreen),
            padding: const EdgeInsets.symmetric(
                horizontal: spaceMedium, vertical: spaceLarge),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // The longest realistic names, in podium order.
                plinth(2, 'Muhammad Abdur Rahman Siddiqui', false),
                plinth(1, 'Abdul Rehman Bin Muhammad', true),
                plinth(3, 'Hafiz Muhammad Usman', false),
              ],
            ),
          ),
        );
      });
    }
  }
}

/// ErrorState is handed to a Scaffold body on most screens and dropped INSIDE
/// a ListView on a few — `finance_statement_screen` among them, because only
/// part of that page can fail. The second placement gives a vertical
/// SingleChildScrollView infinite height, which Flutter asserts on repeatedly
/// while the screen half-draws.
void errorStatePlacementTests() {
  testWidgets('ErrorState survives being a child of a ListView',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: ListView(children: [
          ErrorState.fromError(Exception('boom'), () {}),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('That did not load'), findsOneWidget);
  });

  testWidgets('ErrorState still centres when given a real viewport',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: ErrorState.fromError(Exception('boom'), () {})),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });
}
