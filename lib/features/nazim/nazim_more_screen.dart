import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../providers/budget_provider.dart';
import '../../providers/halqa_provider.dart';
import '../../app/theme.dart';
import '../../providers/nazim_provider.dart';
import '../../providers/problem_report_provider.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';

/// The Nazim's fifth tab.
///
/// ⚠️ THE SETUP TOOLS MOVED TO `admin`.
///
/// Rudad calibration used to live here and has since been removed entirely —
/// the survey is done and the app is calibrated, so the tool has no reason to
/// stay in the nav (see `router.dart` for where its route was removed).
///
/// "Pockets" below is new for the same reason it is gone from the bottom nav:
/// Circle is now the only org-structure tab, and a circle's own pockets are a
/// drill-down inside `CircleDetailScreen`. This tile is what keeps the
/// org-wide pocket list and the "Add Pocket" action reachable at all.
class NazimMoreScreen extends ConsumerWidget {
  const NazimMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingBudgets =
        (ref.watch(pendingBudgetExtensionsProvider).valueOrNull ?? const [])
            .length;
    final mayAppoint =
        ref.watch(mayAppointNazimsProvider).valueOrNull ?? false;
    final openReports =
        (ref.watch(allProblemReportsProvider).valueOrNull ?? const [])
            .where((r) => r.status == 'open')
            .length;

    return MoreScaffold(
      sections: [
        MoreSection('Oversight', [
          // ⚠️ FIRST IN THE SECTION, AND THAT IS THE POINT. This is the screen
          // that unsticks a halqa with no In-Charge in it: nobody can be placed
          // without one, and one cannot be appointed without somebody placed.
          // A tile buried below six others is a door nobody finds when they
          // need it most — on the first day, with nothing else working.
          _WaitingTile(),
          // ⚠️ BACK, BECAUSE THE NAZIM FORM IS NOT SURVEYED YET. The tool was
          // retired on 2026-09-04 once the circle and pocket forms had been
          // measured. The Nazim report then arrived with 185 fields placed by
          // eye off the scan, and they need the same treatment those two got.
          MoreTile(
            icon: Icons.nightlight_round,
            label: 'The moon',
            subtitle: 'Confirm the day Ramadan or an Eid actually began. '
                'Everyone in the halqa follows it.',
            onTap: () => context.push('${Routes.nazim}/declare-season'),
          ),
          MoreTile(
            icon: Icons.straighten_rounded,
            label: 'Rudad calibration',
            subtitle: 'Drag each box onto the real form, then export the '
                'coordinates.',
            onTap: () => context.push('${Routes.nazim}/rudad-calibration'),
          ),
          // ⚠️ THE NAZIM'S OWN REPORT, NOT THE REVIEW SCREEN. `/nazim/rudad`
          // is where they read everybody else's; this is where they file the
          // one at the top of the chain. Two different jobs that share a word,
          // and conflating them is why this needed its own tile.
          MoreTile(
            icon: Icons.summarize_outlined,
            label: 'My yearly report',
            subtitle: 'The organisation\'s report, rolled up from the circles '
                'and Bazms.',
            onTap: () => context.push('${Routes.nazim}/my-rudad'),
          ),
          // The tier between the Nazim and the pockets. Without this tile the
          // Bazm entity is unreachable: nothing else in the app can create one
          // or say which pockets it runs, which would make patches 130–135 a
          // subsystem built at both ends and connected at neither.
          MoreTile(
            icon: Icons.hub_outlined,
            label: 'Bazms',
            subtitle: 'Create a Bazm and choose the pockets it runs.',
            onTap: () => context.push('${Routes.nazim}/bazms'),
          ),
          // Owner instruction, 2026-09-04: the org-wide pocket list lost its
          // bottom-nav tab (that slot is now Leaderboard), so this is its new
          // home — same screen, same "Add Pocket" action, reached by push
          // instead of by tab.
          MoreTile(
            icon: Icons.account_tree_rounded,
            label: 'Pockets',
            subtitle: 'Every pocket, grouped by circle. Add a new one here.',
            onTap: () => context.push('${Routes.nazim}/bazm'),
          ),
          // BUILD_18 item 29.
          MoreTile(
            icon: Icons.forum_outlined,
            label: 'Circle walls',
            subtitle: 'The latest post from every circle, and who replied.',
            onTap: () => context.push('${Routes.nazim}/circle-walls'),
          ),
          MoreTile(
            icon: Icons.article_outlined,
            label: 'Rudad',
            subtitle: 'Every report, bundled by month.',
            onTap: () => context.push('${Routes.nazim}/rudad'),
          ),
          // 106. The statement used to exist only in whatever chat Finance
          // forwarded it to. Now closing a month files it, and this is the way
          // in — without it the feature would be built at both ends with
          // nothing connecting them.
          MoreTile(
            icon: Icons.receipt_long_outlined,
            label: 'Monthly statements',
            subtitle: 'What Finance filed when they closed each month.',
            onTap: () => context.push('${Routes.nazim}/finance/statements'),
          ),
          // ⚠️ THE END THAT WAS MISSING. `circle_prayer_support()` returns
          // every circle to the Nazim in its own WHERE clause, and
          // `prayer_month()` admits him to any record in his halqa. Both have
          // been true since patch 165 and he had no way in — he reported it
          // himself: "I can't see the namaz record of the rufqa".
          MoreTile(
            icon: Icons.mosque_outlined,
            label: 'Namaz',
            subtitle: 'Every circle, quietest first. Tap somebody for their '
                'full month.',
            onTap: () => context.push('${Routes.nazim}/prayers'),
          ),
          MoreTile(
            icon: Icons.grid_on,
            label: 'Activity heatmap',
            subtitle: 'Programmes across the year.',
            onTap: () => context.push('${Routes.nazim}/heatmap'),
          ),
          MoreTile(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Finance',
            subtitle: 'Read the books, fix what Finance missed.',
            onTap: () => context.push('${Routes.nazim}/finance'),
          ),
          MoreTile(
            icon: Icons.menu_book_outlined,
            label: 'Library',
            subtitle: 'The catalogue and every loan.',
            onTap: () => context.push('${Routes.nazim}/library'),
          ),
          MoreTile(
            icon: Icons.savings_outlined,
            label: 'Budgets',
            subtitle: pendingBudgets == 0
                ? 'Ceilings per circle, pocket and Bazm.'
                : '$pendingBudgets extension request'
                    '${pendingBudgets == 1 ? '' : 's'} waiting.',
            alert: pendingBudgets > 0,
            onTap: () => context.push('${Routes.nazim}/budgets'),
          ),
        ]),
        MoreSection('Daily', [
          MoreTile(
            icon: Icons.flag_circle_outlined,
            label: 'Weekly challenge',
            subtitle: 'One goal for the week, scored on attendance.',
            onTap: () => context.push('${Routes.nazim}/weekly-challenge'),
          ),
          MoreTile(
            icon: Icons.campaign_outlined,
            label: 'Send a nudge',
            subtitle: 'A short message, pushed to whoever needs it.',
            onTap: () => context.push('${Routes.nazim}/nudge'),
          ),
          MoreTile(
            icon: Icons.checklist_rounded,
            label: 'Tasks',
            subtitle: 'What you owe, and what you asked of others.',
            onTap: () => context.push(Routes.tasks),
          ),
          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.push(Routes.search),
          ),
        ]),
      ],
      admin: [
        // ⚠️ ADMIN RATHER THAN OVERSIGHT, AND WITH A COUNT. Every account
        // has a "Report a problem" tile; this is where those land, and a
        // report nobody opens is worse than no report button at all — it
        // teaches people that filing achieves nothing.
        MoreTile(
          icon: Icons.tune_rounded,
          label: 'Organisation',
          subtitle: 'The name on your reports, and where you are.',
          onTap: () => context.push('${Routes.nazim}/settings'),
        ),
        // ── The halqa (HALQA.md stage 2) ────────────────────────────────
        //
        // ⚠️ ADMIN, NOT OVERSIGHT, AND NEXT TO EACH OTHER ON PURPOSE. These
        // are the only two actions in the app that change who the app is FOR:
        // one brings a second organisation into existence, the other ends the
        // person's own authority over this one. Neither is undoable from any
        // screen, so they sit together at the bottom rather than among the
        // daily tools where a wrong tap lives.
        //
        // Both move up to the Nazim-e-Ilaqa when he exists — stage 3.
        // ⚠️ ASKED OF THE DATABASE, NOT INFERRED FROM THIS PROFILE. Founding
        // halqas passes from the Nazim to the Nazim-e-Ilaqa the moment one
        // exists, and nothing on his own row says whether that has happened.
        // A tile that stayed would open a screen whose RPC now refuses him.
        if (mayAppoint)
          MoreTile(
            icon: Icons.add_moderator_outlined,
            label: 'Add a Nazim',
            subtitle: 'Create his login and found the halqa he will run.',
            onTap: () => context.push('${Routes.nazim}/add-nazim'),
          ),
        MoreTile(
          icon: Icons.swap_horiz_rounded,
          label: 'Hand over my halqa',
          subtitle: 'Give the seat to a Rufqa, and step down from it.',
          onTap: () => context.push('${Routes.nazim}/hand-over'),
        ),
        MoreTile(
          icon: Icons.flag_outlined,
          label: 'Reported problems',
          subtitle: openReports == 0
              ? 'What people ran into, and your answers.'
              : '$openReports waiting on an answer.',
          alert: openReports > 0,
          onTap: () => context.push('${Routes.nazim}/problem-reports'),
        ),
        // Read-only and permanent, but nobody opens it in the course of a day —
        // it is what you reach for when something has already gone wrong.
        MoreTile(
          icon: Icons.receipt_long_outlined,
          label: 'Audit log',
          subtitle: 'Role changes, expense submissions, sign-ins.',
          onTap: () => context.push('${Routes.nazim}/audit'),
        ),
      ],
    );
  }
}

/// The Waiting tile, carrying how many people are standing outside.
///
/// ⚠️ THE COUNT IS THE WHOLE REASON THIS IS NOT A PLAIN `MoreTile`. On a
/// healthy halqa this screen is empty every day, so a Nazim who has to open it
/// to find that out will stop opening it — and then miss the one week somebody
/// is waiting. The number on the tile is what makes it worth not opening.
///
/// ⚠️ AND THE CHEVRON STAYS. `MoreTile.trailing` REPLACES it, so a badge alone
/// would quietly strip the one affordance that says the row goes somewhere.
/// Both, or the tile stops looking tappable.
///
/// Costs one RPC each time the More screen is opened. `waitingMembers` is
/// `cacheFor`-wrapped, so tabbing away and back inside the window is free.
class _WaitingTile extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ⚠️ `valueOrNull`, NOT `when`. While it loads, and if it fails, the tile
    // still renders and still navigates — it simply shows no number. A tile
    // that vanishes on a bad connection is a door that comes and goes.
    final n = ref.watch(waitingMembersProvider).valueOrNull?.length ?? 0;

    return MoreTile(
      icon: Icons.hourglass_empty_rounded,
      label: 'Waiting',
      subtitle: 'Who has registered and is not in a circle yet. Take them in, '
          'or make one of them a Rufqa.',
      onTap: () => context.push('${Routes.nazim}/waiting'),
      trailing: n == 0
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusBadge(
                    status: BadgeStatus.pending, customLabel: n.toString()),
                const SizedBox(width: spaceSmall),
                const Icon(Icons.chevron_right, color: colorTextSecondary),
              ],
            ),
    );
  }
}
