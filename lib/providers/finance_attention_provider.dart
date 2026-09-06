import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../app/router.dart' show Routes;
import '../widgets/month_chips.dart' show MonthChips;
import 'budget_provider.dart';
import 'finance_provider.dart';
import 'month_close_provider.dart';
import '../core/provider_cache.dart';

part 'finance_attention_provider.g.dart';

/// What needs the Finance Rufqa TODAY.
///
/// This replaces the 0–100 health gauge. `finance_health_score` (99e:414)
/// scores four things — Markaz submitted, Zakat settled, Aanat started, last
/// month closed — and renders them as a grade. A grade is not a task: "62"
/// tells you something is wrong and not what to do about it, and the four
/// facts behind it were already on screen twice.
///
/// Same four checks, plus budget overruns and collection gaps, stated as
/// actions with somewhere to tap. An empty list is the good state and the
/// dashboard says so rather than showing an empty band.
///
/// ⚠️ EVERY ITEM MUST BE ACTIONABLE. If a row cannot name what to do about it,
/// it belongs in the generated statement, not here — that is exactly how the
/// old dashboard accumulated seven bands of numbers nobody acted on.

enum AttentionLevel {
  /// Stops a month close outright.
  blocking,

  /// Wants attention this month; the close may proceed past it knowingly.
  warning,

  /// Worth surfacing, costs nothing to ignore today.
  info,
}

class AttentionItem {
  final String label;
  final String detail;
  final IconData icon;
  final AttentionLevel level;

  /// Where tapping goes. Null means there is no single screen that fixes it —
  /// rare, and it renders as a plain row rather than a dead tappable one.
  final String? route;

  const AttentionItem({
    required this.label,
    required this.detail,
    required this.icon,
    required this.level,
    this.route,
  });
}

@riverpod
Future<List<AttentionItem>> financeAttention(Ref ref) async {
  // Survives a tab switch — see `cacheFor`.
  cacheFor(ref);
  final now = DateTime.now();
  final year = now.year;
  final month = now.month;

  // ⚠️ FOUR ROUND TRIPS, IN PARALLEL. These were four `await`s on consecutive
  // lines, so the dashboard paid for them one after another — and the first of
  // them, `preCloseChecks`, was itself four serial round trips, which made the
  // Finance dashboard's cold open a chain of seven waits deep for four answers
  // that have nothing to do with each other.
  //
  // Nothing here reads anything above it. The record's `.wait` starts all four
  // at once and costs the slowest rather than the sum, and unlike four bare
  // futures awaited in turn it still collects the errors of the ones that were
  // not reached first.
  //
  // Every `ref.watch` is called synchronously before the await, which is what
  // keeps Riverpod's dependency tracking intact — moving one inside the await
  // would silently stop this provider rebuilding when that one changes.
  final (checks, closed, budgets, rate) = await (
    ref.watch(preCloseChecksProvider(year, month).future),
    ref.watch(isMonthClosedProvider(year, month).future),
    ref.watch(budgetsForMonthProvider(year, month).future),
    ref.watch(aanatRateProvider.future),
  ).wait;

  final items = <AttentionItem>[];

  // The pre-close checks already carry Finance's own wording for these four
  // situations, and the month-close screen shows the same sentences. Rewriting
  // them here would let the two drift into describing one state two ways.
  for (final c in checks.checks.where((c) => !c.passed)) {
    items.add(AttentionItem(
      label: c.label,
      detail: c.detail,
      icon: switch (c.label) {
        'Zakat settled' => Icons.shield_moon_rounded,
        'Markaz submitted' => Icons.account_balance_rounded,
        'No open flags' => Icons.flag_rounded,
        _ => Icons.pending_actions_rounded,
      },
      level: c.blocking ? AttentionLevel.blocking : AttentionLevel.warning,
      route: switch (c.label) {
        'Zakat settled' => '${Routes.finance}/zakat',
        'Markaz submitted' => '${Routes.finance}/markaz',
        'No open flags' => '${Routes.finance}/expenses',
        // Pocket expenses sit with the Bazm In-Charge and Finance cannot see
        // them by design (99e — `unsubmitted_pocket_count` returns a count and
        // nothing else). There is no screen to send them to.
        _ => null,
      },
    ));
  }

  final over = budgets.where((b) => b.isOver).toList();
  if (over.isNotEmpty) {
    items.add(AttentionItem(
      label: 'Budget exceeded',
      detail: over.length == 1
          ? '${over.first.scopeName} is over by '
              '${(-over.first.remaining).toStringAsFixed(0)}.'
          : '${over.length} scopes are over their ceiling this month.',
      icon: Icons.trending_up_rounded,
      level: AttentionLevel.warning,
      route: '${Routes.finance}/budgets',
    ));
  }

  // Collection gaps. Only worth raising once collection has actually started —
  // on the 2nd of the month nobody has paid and "0 of 28" is noise, not news.
  if (rate != null && rate.contributed > 0 && rate.contributed < rate.total) {
    final missing = rate.total - rate.contributed;
    items.add(AttentionItem(
      label: 'Aanat still outstanding',
      detail: '$missing of ${rate.total} Muawineen have not contributed for '
          '${MonthChips.nameOf(month)}.',
      icon: Icons.volunteer_activism_rounded,
      level: AttentionLevel.info,
      route: '${Routes.finance}/collection',
    ));
  }

  // The close prompt goes last: it is the end of the month's work, and it
  // should read as the thing left once the rows above are dealt with.
  if (now.day >= 25 && !closed) {
    items.add(AttentionItem(
      label: 'Ready to close ${MonthChips.nameOf(month)}',
      detail: checks.canClose
          ? 'Everything blocking is clear. Closing locks the month and '
              'generates the report.'
          : 'Resolve the blocking check above first.',
      icon: Icons.lock_clock_rounded,
      level: AttentionLevel.info,
      route: checks.canClose ? '${Routes.finance}/close' : null,
    ));
  }

  // Blocking first, then warnings, then info — with the insertion order kept
  // inside each level, so the four standing checks stay in their familiar
  // sequence. Dart's List.sort does not promise stability, so the tie-break is
  // written out rather than assumed.
  final ordered = items.indexed.toList()
    ..sort((a, b) {
      final byLevel = a.$2.level.index.compareTo(b.$2.level.index);
      return byLevel != 0 ? byLevel : a.$1.compareTo(b.$1);
    });
  return [for (final (_, item) in ordered) item];
}
