import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/money.dart';
import '../../providers/finance_attention_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/entrance.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../../widgets/notifications_tile.dart';

/// The Finance Rufqa's dashboard — a CONTROL SURFACE, not a report.
///
/// This screen used to stack seven bands of totals: hero, cockpit, an
/// always-expanded 14-line ledger summary, carry-forward, a health gauge,
/// year-to-date and velocity. Around thirty figures, no hierarchy of urgency,
/// and the same money restated four ways. A Finance Rufqa opens this app to
/// log money in, review money out, see where they stand, or close the month;
/// six of those seven bands answered only the third, and buried the rest.
///
/// The four standing dashboard bands (BUILD, and every other role's screen)
/// map onto Finance like this:
///
///   header        → who you are
///   progress card → WHERE YOU STAND        — one balance, and how it moved
///   cockpit       → the ledgers            — six ways in
///   activity      → WHAT NEEDS YOU         — the exception list
///
/// Everything the old bands showed — the full inflow/outflow breakdown,
/// carry-forward, year-to-date — now lives in the monthly statement, which is
/// GENERATED on demand rather than rendered on every open. A statement is a
/// document you produce; it was never a thing to leave lying open on a
/// dashboard.
///
/// ⚠️ The band ORDER is fixed across every role — see the class comment on the
/// member dashboard. The one exception here is a BLOCKING attention item,
/// which rides directly under the header instead of waiting its turn in the
/// activity band. That is not a reorder: it is the same `isAlert` treatment
/// `AppCard`, `SectionHeader` and `CockpitCardData` already use everywhere
/// else, and a blocking item means a month close is about to fail.
class FinanceDashboard extends ConsumerWidget {
  const FinanceDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final summaryAsync = ref.watch(monthlySummaryProvider);
    final attention = ref.watch(financeAttentionProvider).valueOrNull ?? const [];

    final now = DateTime.now();
    final closed =
        ref.watch(isMonthClosedProvider(now.year, now.month)).valueOrNull ??
            false;

    final blocking = attention
        .where((a) => a.level == AttentionLevel.blocking)
        .toList();

    // This month against last, from the twelve months the charts page already
    // reads — no new query. `yearFlow` has Zakat and Markaz netted out, which
    // is what makes the comparison the branch's own money on both sides.
    final months = ref.watch(yearFlowProvider(now.year)).valueOrNull ?? const [];
    final thisMonth =
        months.where((m) => m.month == now.month).firstOrNull;
    final lastMonth =
        months.where((m) => m.month == now.month - 1).firstOrNull;

    final inflowTrend = (thisMonth == null || lastMonth == null)
        ? null
        : trend(thisMonth.inflow, lastMonth.inflow);
    final outflowTrend = (thisMonth == null || lastMonth == null)
        ? null
        : trend(thisMonth.outflow, lastMonth.outflow);

    return Scaffold(
      // ⚠️ NO appBar. Finance was the ONLY one of seven dashboards that stacked
      // an AppHeader on top of DashboardHeader — a solid navy bar sitting on
      // the gradient hero, doubling the header and costing ~56pt of the first
      // screenful that no other role pays. Member, Nazim, Circle, Pocket,
      // Bazm and Library all let the hero band BE the header, which is the
      // system; this screen was the exception, and it read as broken on a real
      // device rather than as a choice.
      //
      // The month-closed lock moves into the hero's own `trailing` slot, which
      // exists for exactly this — a per-role indicator on the gradient.
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(monthlySummaryProvider);
          ref.invalidate(financeAttentionProvider);
          await ref.read(monthlySummaryProvider.future);
        },
        child: summaryAsync.when(
          loading: () => const ShimmerList(itemCount: 4, itemHeight: 120),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 120),
            ErrorState.fromError(
                e, () => ref.invalidate(monthlySummaryProvider)),
          ]),
          data: (s) => ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              // ── 1. Header ────────────────────────────────────────────────
              DashboardHeader(
                profileId: profile.id,
                name: profile.fullName,
                subtitle: 'Finance · ${MonthChips.nameOf(now.month)} ${now.year}',
                trailing: closed
                    ? const IconMedallion(
                        icon: Icons.lock_rounded,
                        tone: MedallionTone.ghost,
                        size: MedallionSize.small,
                      )
                    : null,
              ),

              // The alert exception. One row, not a list: if a second blocking
              // check ever exists it belongs in the band below, because two
              // alerts above the fold is how an alert stops being one.
              if (blocking.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceStandard, spaceScreen, 0),
                  child: FinanceAttentionRow(item: blocking.first, alert: true),
                ),

              // ── 2. Position ──────────────────────────────────────────────
              FinancePositionCard(summary: s, closed: closed),

              // ── 3. Cockpit ───────────────────────────────────────────────
              const SectionHeader(title: 'Ledgers'),
              CockpitGrid(
                crossAxisCount: 2,
                cards: [
                  notificationsCard(context, ref),
                  // ⚠️ THE BADGE IS THE DELTA NOW, NOT THE WORD "Inflow" —
                  // SUGGESTIONS S3.1.
                  //
                  // A cockpit card showed a figure with no direction: PKR
                  // 82,000 is meaningless without last month beside it, and
                  // "Inflow" was already said by the label, the icon and the
                  // screen it opens. The badge slot is the one place on this
                  // tile with room, so it carries the fact that changes.
                  //
                  // Null when there is no comparable previous month — `trend`
                  // refuses to invent a percentage against zero, and an empty
                  // badge is better than "+100%" on a branch's first month.
                  CockpitCardData(
                    label: 'Collection',
                    subtitle: pkr(s.aanat + s.fund + s.zaatiAanat),
                    icon: Icons.volunteer_activism_rounded,
                    statusBadge: _deltaLabel(inflowTrend),
                    statusColor: _deltaColour(context, inflowTrend, higherIsBetter: true),
                    onTap: () => context.go('${Routes.finance}/collection'),
                  ),
                  CockpitCardData(
                    label: 'Expenses',
                    subtitle: pkr(s.expenses),
                    icon: Icons.receipt_long_rounded,
                    // ⚠️ INVERTED. Spending more than last month is not a win,
                    // so the same green-for-up rule would colour a rising
                    // outflow as good news on the one screen where that
                    // matters most.
                    statusBadge: _deltaLabel(outflowTrend),
                    statusColor:
                        _deltaColour(context, outflowTrend, higherIsBetter: false),
                    onTap: () => context.go('${Routes.finance}/expenses'),
                  ),
                  CockpitCardData(
                    label: 'By Circle',
                    subtitle: 'Who brings in, who spends',
                    icon: Icons.donut_small_rounded,
                    onTap: () => context.push('${Routes.finance}/breakdown'),
                  ),
                  CockpitCardData(
                    label: 'Zakat',
                    subtitle: pkr(s.zakatReceived),
                    icon: Icons.shield_moon_rounded,
                    statusBadge: 'Held',
                    onTap: () => context.push('${Routes.finance}/zakat'),
                  ),
                  CockpitCardData(
                    label: 'Markaz',
                    subtitle: pkr(s.markaz),
                    icon: Icons.account_balance_rounded,
                    onTap: () => context.push('${Routes.finance}/markaz'),
                  ),
                  CockpitCardData(
                    label: 'Budgets',
                    subtitle: 'Ceilings and spend',
                    icon: Icons.speed_rounded,
                    onTap: () => context.push('${Routes.finance}/budgets'),
                  ),
                ],
              ),

              // ── The statement, on demand ─────────────────────────────────
              const _StatementAction(),

              // ── 4. Activity — what needs you ─────────────────────────────
              _AttentionBand(items: attention),
            ],
          ),
        ),
      ),
    );
  }
}


// ═══════════════════════════════════════════════════════════════════════════
// Position
// ═══════════════════════════════════════════════════════════════════════════

/// Where the branch stands, as ONE figure and the flow that produced it.
///
/// Deliberately not the big-number-plus-three-stats template. Money has a
/// direction and a composition, and a two-segment bar says "we took in more
/// than we spent, by about this much" faster than four aligned figures do.
/// The balance is the resolved number; the bar is the sentence behind it.
class FinancePositionCard extends StatelessWidget {
  final MonthlySummary summary;
  final bool closed;

  const FinancePositionCard(
      {required this.summary, required this.closed, super.key});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final positive = s.isPositive;

    // Guard the divide: a month with nothing logged at all must render an
    // empty bar, not a NaN-width one that throws in the layout pass.
    final inShare = flowInShare(
      inflow: s.totalInflow,
      outflow: s.totalOutflow,
    );

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceStandard, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: context.shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Expanded, not Spacer. A Spacer only pushes; it gives the label
            // no permission to wrap, so at 1.3 text scale "Net this month"
            // plus "Closed" ran off a 320dp card. Expanded lets the label take
            // what is left and wrap into it.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text('Net this month',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary)),
                ),
                if (closed) ...[
                  const SizedBox(width: spaceSmall),
                  Text('Closed',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary)),
                ],
              ],
            ),
            const SizedBox(height: spaceMicro),

            // Poppins, not Inter: this is the one figure on the screen that
            // has to hit, and Inter ships no Bold — w700 on it silently
            // renders SemiBold. numberLarge already carries tabular figures,
            // so the digits do not jitter between refreshes.
            Text(
              pkr(s.netBalance),
              style: AppTextStyles.numberLarge.copyWith(
                color: positive ? context.accent : colorRed,
              ),
            ),

            const SizedBox(height: spaceStandard),

            // The flow bar. One row, two segments, proportional.
            ClipRRect(
              borderRadius: BorderRadius.circular(radiusSmall),
              child: SizedBox(
                height: 10,
                child: Row(
                  // ⚠️ stretch, NOT the default center. A Row centres its
                  // children by giving them LOOSE vertical constraints, and a
                  // childless ColoredBox takes `constraints.smallest` — so
                  // every segment collapsed to zero height and the bar drew
                  // nothing at all while still reserving its 10pt of space.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  // An empty month is its own case, not a third segment — see
                  // `flowInShare`, which returns null to say so.
                  children: inShare == null
                      ? [Expanded(child: ColoredBox(color: context.hairline))]
                      : [
                          Expanded(
                            flex: (inShare * 1000).round().clamp(0, 1000),
                            child: const ColoredBox(color: colorInflow),
                          ),
                          Expanded(
                            flex: ((1 - inShare) * 1000).round().clamp(0, 1000),
                            child: const ColoredBox(color: colorOutflow),
                          ),
                        ],
                ),
              ),
            ),

            const SizedBox(height: spaceMedium),

            // Wrap, not Row. Two full PKR figures side by side overflowed a
            // 320dp card by 264px the moment the amounts reached seven digits
            // — which for this org is an ordinary month, not an edge case. A
            // Row cannot recover from that; Wrap simply puts "Out" on its own
            // line and the card grows by one row.
            Wrap(
              spacing: spaceLarge,
              runSpacing: spaceSmall,
              children: [
                _FlowLegend(
                  label: 'In',
                  amount: s.totalInflow,
                  color: colorInflow,
                ),
                _FlowLegend(
                  label: 'Out',
                  amount: s.totalOutflow,
                  color: colorOutflow,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FlowLegend extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _FlowLegend({
    required this.label,
    required this.amount,
    required this.color,
  });

  /// Label above the figure, not beside it.
  ///
  /// Side by side, one legend ALONE still ran 11px past a 320dp card at seven
  /// digits — a Row of dot + "Out" + "PKR 5,140,000" has no give in it. This
  /// org's ordinary month is seven digits, so that is the normal case, not an
  /// edge one. Stacking removes the constraint rather than negotiating with
  /// it, roughly halves the width, and reads better: the eye runs down a
  /// column of figures instead of hunting for a number after each word.
  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: spaceSmall),
              Text(label,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary)),
            ],
          ),
          const SizedBox(height: 2),
          Text(pkr(amount),
              style: AppTextStyles.numberInline
                  .copyWith(color: context.textPrimary)),
        ],
      );
}

// ═══════════════════════════════════════════════════════════════════════════
// Statement
// ═══════════════════════════════════════════════════════════════════════════

/// The way to the monthly statement.
///
/// The full ledger summary used to sit open on this dashboard on every load.
/// It is a document — you produce one, read it, send it to the Nazim. Behind a
/// button it is the same information, on the one occasion it is wanted.
class _StatementAction extends StatelessWidget {
  const _StatementAction();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceLarge, spaceScreen, spaceSmall),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              AppFeedback.tap();
              context.push('${Routes.finance}/statement');
            },
            borderRadius: BorderRadius.circular(radiusCard),
            child: Ink(
              padding: const EdgeInsets.all(spaceStandard),
              decoration: BoxDecoration(
                color: context.cardSurface,
                borderRadius: BorderRadius.circular(radiusCard),
                border: Border.all(color: context.hairline),
              ),
              child: Row(
                children: [
                  const IconMedallion(
                    icon: Icons.description_rounded,
                    tone: MedallionTone.wash,
                  ),
                  const SizedBox(width: spaceMedium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Monthly statement',
                            style: AppTextStyles.bodyLarge
                                .copyWith(color: context.textPrimary)),
                        const SizedBox(height: 2),
                        Text(
                          'Full inflow, outflow and closing balance — as a PDF',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.textSecondary),
                ],
              ),
            ),
          ),
        ),
      );
}

// ═══════════════════════════════════════════════════════════════════════════
// Attention
// ═══════════════════════════════════════════════════════════════════════════

class _AttentionBand extends StatelessWidget {
  final List<AttentionItem> items;

  const _AttentionBand({required this.items});

  @override
  Widget build(BuildContext context) {
    // An empty list is the GOOD state and says so. "Nothing here" would read
    // as a screen that failed to load.
    if (items.isEmpty) {
      return Column(
        children: [
          const SectionHeader(title: 'Needs you'),
          Padding(
            padding: const EdgeInsets.fromLTRB(spaceScreen, 0, spaceScreen, 0),
            child: Row(
              children: [
                const IconMedallion(
                  icon: Icons.check_rounded,
                  tone: MedallionTone.wash,
                  color: colorSuccess,
                  size: MedallionSize.small,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Text(
                    'Nothing outstanding. Zakat settled, Markaz sent, no open '
                    'flags.',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: context.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        SectionHeader(
          title: 'Needs you',
          isAlert: items.any((i) => i.level == AttentionLevel.blocking),
        ),
        for (final (i, item) in items.indexed)
          Entrance(
            index: i,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, 0, spaceScreen, spaceSmall),
              child: FinanceAttentionRow(item: item),
            ),
          ),
      ],
    );
  }
}

class FinanceAttentionRow extends StatelessWidget {
  final AttentionItem item;

  /// The above-the-fold treatment for a blocking item.
  final bool alert;

  const FinanceAttentionRow(
      {required this.item, this.alert = false, super.key});

  @override
  Widget build(BuildContext context) {
    final tint = switch (item.level) {
      AttentionLevel.blocking => colorRed,
      AttentionLevel.warning => colorWarning,
      AttentionLevel.info => context.accent,
    };

    final body = Ink(
      padding: const EdgeInsets.all(spaceMedium),
      decoration: BoxDecoration(
        color: alert ? colorRed.withValues(alpha: 0.06) : context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(
          color: alert ? colorRed.withValues(alpha: 0.35) : context.hairline,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconMedallion(
            icon: item.icon,
            tone: MedallionTone.wash,
            color: tint,
            size: MedallionSize.small,
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.label,
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: context.textPrimary)),
                const SizedBox(height: 2),
                Text(item.detail,
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary)),
              ],
            ),
          ),
          if (item.route != null) ...[
            const SizedBox(width: spaceSmall),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: context.textSecondary),
          ],
        ],
      ),
    );

    // A row with nowhere to go is NOT tappable. An unsubmitted pocket expense
    // sits with the Bazm In-Charge and Finance cannot see it by design, so a
    // chevron there would be a trapdoor — the same class of bug as the Nazim's
    // finance tabs linking into routes the guard refuses.
    if (item.route == null) return body;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          AppFeedback.tap();
          context.push(item.route!);
        },
        borderRadius: BorderRadius.circular(radiusCard),
        child: body,
      ),
    );
  }
}

/// "+12%" / "−8%" / "level", or null when there is nothing to compare against.
///
/// Kept as two small functions rather than folded into the card so the
/// higher-is-better inversion for expenses is stated at the call site, where a
/// reader can see which way round it is.
String? _deltaLabel(({String label, bool? isUp})? t) {
  if (t == null) return null;
  if (t.isUp == null) return 'level';
  return '${t.isUp! ? '+' : '−'}${t.label}';
}

/// ⚠️ NOT `colorPositive` FOR "level". A flat month is neither good nor bad,
/// and the token that used to be reached for here is cyan — which reads as
/// approval. Muted is the honest colour for "no change".
Color? _deltaColour(
  BuildContext context,
  ({String label, bool? isUp})? t, {
  required bool higherIsBetter,
}) {
  if (t == null) return null;
  if (t.isUp == null) return context.textMuted;
  final good = t.isUp! == higherIsBetter;
  return good ? colorSuccess : colorRed;
}

/// The inflow's share of the month's movement, or null when nothing moved.
///
/// ⚠️ NULL IS THE POINT, AND RETURNING 0.0 INSTEAD SHIPPED A RED BAR.
///
/// The flow bar is a Row of two `Expanded`s weighted by this number. When it
/// was `span <= 0 ? 0.0 : ...`, a month with no money in and none out gave the
/// OUTFLOW segment a weight of `1 - 0 = 1` — so red took the entire bar. A
/// hairline "empty" segment existed for that case and never appeared, because
/// it carried flex 1 against the outflow's 1000.
///
/// The screen therefore read "Net this month · PKR 0" over a full red bar,
/// which is exactly what a new organisation sees the first time it opens
/// Finance. Red for "nothing has happened yet" is not a cosmetic slip: it
/// tells a treasurer the books are underwater when they are merely empty.
///
/// Null forces the caller to handle the empty month as its own case rather
/// than as a ratio that happens to be zero.
double? flowInShare({required num inflow, required num outflow}) {
  final span = inflow + outflow;
  if (span <= 0) return null;
  return inflow / span;
}
