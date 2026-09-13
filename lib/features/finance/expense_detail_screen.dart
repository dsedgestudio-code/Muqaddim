import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../models/expense.dart';
import '../../providers/expense_admin_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/shimmer_list.dart';
import '../../core/plural.dart';
import 'expense_form_sheet.dart';

/// One expense, in full — and the chain of hands it passed through.
///
/// Every expense row in this app used to be a dead end. A split expense said
/// "Split: 2 categories" and stopped; a pocket expense showed an amount and
/// never said who reviewed it before Finance saw it. At the scale this org
/// runs at, the provenance of a figure matters as much as the figure: the
/// question asked six months later is never "how much" — the books answer that
/// — it is "who approved this, and when".
///
/// So the chain is the spine of this screen, not a footnote. Logged → reviewed
/// → submitted → locked, with the dates, rendered as steps rather than as four
/// more key/value rows nobody reads.
class ExpenseDetailScreen extends ConsumerWidget {
  final String expenseId;

  const ExpenseDetailScreen({required this.expenseId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(expenseByIdProvider(expenseId));

    final expense = async.valueOrNull;
    // A closed month rejects the write in SQL (`guard_closed_month`), so
    // offering Edit there would be a button whose only outcome is an error.
    final locked = expense != null &&
        (ref
                .watch(isMonthClosedProvider(expense.year, expense.month))
                .valueOrNull ??
            false);

    return Scaffold(
      appBar: AppHeader(
        title: 'Expense',
        actions: [
          if (expense != null && !locked)
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              tooltip: 'Edit',
              onPressed: () async {
                final saved = await openExpenseForm(
                  context,
                  ref,
                  year: expense.year,
                  month: expense.month,
                  existing: expense,
                );
                if (saved) {
                  ref.invalidate(expenseByIdProvider(expenseId));
                  ref.invalidate(expenseSplitsProvider(expenseId));
                }
              },
            ),
        ],
      ),
      body: async.when(
        loading: () => const ShimmerList(itemCount: 3, itemHeight: 120),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(expenseByIdProvider(expenseId))),
        data: (e) {
          if (e == null) {
            return const EmptyState(
              illustration: EmptyStateArt.reports,
              title: 'This expense is gone',
              subtitle:
                  'It was deleted after you opened the list. Nothing to show.',
            );
          }
          return _Body(expense: e);
        },
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  final Expense expense;

  const _Body({required this.expense});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = expense;
    final splits = ref.watch(expenseSplitsProvider(e.id)).valueOrNull ?? const [];
    final closed = ref
            .watch(isMonthClosedProvider(e.year, e.month))
            .valueOrNull ??
        false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, spaceXL),
      children: [
        // ── The figure ───────────────────────────────────────────────────
        Text(
          pkr(e.amount),
          style: AppTextStyles.numberLarge.copyWith(color: colorOutflow),
        ),
        const SizedBox(height: spaceMicro),
        Text(e.description,
            style: AppTextStyles.bodyLarge.copyWith(color: context.textPrimary)),
        const SizedBox(height: spaceMedium),

        Wrap(
          spacing: spaceSmall,
          runSpacing: spaceSmall,
          children: [
            _Tag(_sourceLabel(e.expenseSource), tone: context.accent),
            if (e.category != null) _Tag(e.category!),
            _Tag('${MonthChips.nameOf(e.month)} ${e.year}'),
            if (e.flaggedForNazim) const _Tag('Flagged', tone: colorRed),
            if (closed) _Tag('Locked', tone: context.textSecondary),
          ],
        ),

        if (e.flaggedForNazim) ...[
          const SizedBox(height: spaceStandard),
          _Panel(
            tone: colorRed,
            icon: Icons.flag_rounded,
            title: 'Flagged for the Nazim',
            body: e.flaggedNote?.isNotEmpty == true
                ? e.flaggedNote!
                : 'No note was left explaining the flag.',
          ),
        ],

        if (e.linkedProgramName != null) ...[
          const SizedBox(height: spaceStandard),
          _Panel(
            icon: Icons.event_rounded,
            title: 'Spent on a programme',
            body: e.linkedProgramName!,
          ),
        ],

        // ── Splits ───────────────────────────────────────────────────────
        if (e.isSplit) ...[
          const SizedBox(height: spaceLarge),
          Text('Split across ${plural(splits.length, 'category', 'categories')}',
              style: AppTextStyles.overline.copyWith(color: context.accent)),
          const SizedBox(height: spaceSmall),
          for (final s in splits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: spaceMicro),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.category,
                            style: AppTextStyles.bodyMedium
                                .copyWith(color: context.textPrimary)),
                        if (s.description?.isNotEmpty == true)
                          Text(s.description!,
                              style: AppTextStyles.labelSmall
                                  .copyWith(color: context.textSecondary)),
                      ],
                    ),
                  ),
                  Text(pkr(s.amount), style: AppTextStyles.numberInline
                          .copyWith(color: context.textPrimary)),
                ],
              ),
            ),
          // The lines must equal the parent. If they ever do not, the books
          // are wrong and saying so here is cheaper than finding it in a
          // year-end reconciliation.
          if (splits.isNotEmpty) _SplitCheck(parent: e.amount, splits: splits),
        ],

        // ── The chain ────────────────────────────────────────────────────
        const SizedBox(height: spaceLarge),
        Text('HOW IT GOT HERE',
            style: AppTextStyles.overline.copyWith(color: context.accent)),
        const SizedBox(height: spaceMedium),

        _Step(
          icon: Icons.edit_note_rounded,
          title: 'Logged by ${e.loggedByName}',
          detail: _date(e.expenseDate),
          done: true,
        ),
        if (e.expenseSource == 'pocket')
          _Step(
            icon: Icons.fact_check_rounded,
            title: e.reviewedByBazm != null
                ? 'Reviewed by the Bazm In-Charge'
                : 'Waiting on the Bazm In-Charge',
            detail: e.reviewedByBazm != null
                ? 'Checked before it reached Finance.'
                : 'Finance cannot see this entry until it is sent on.',
            done: e.reviewedByBazm != null,
          ),
        _Step(
          icon: Icons.inbox_rounded,
          title: e.submittedToFinance ? 'With Finance' : 'Not yet with Finance',
          detail: e.submittedAt != null
              ? _date(e.submittedAt!)
              : 'Does not count towards this month yet.',
          done: e.submittedToFinance,
        ),
        _Step(
          icon: Icons.lock_rounded,
          title: closed
              ? '${MonthChips.nameOf(e.month)} is closed'
              : '${MonthChips.nameOf(e.month)} is open',
          detail: closed
              ? 'Locked for auditing. Only the Nazim can reopen it.'
              : 'This entry can still be corrected.',
          done: closed,
          last: true,
        ),

        if (e.notes?.isNotEmpty == true) ...[
          const SizedBox(height: spaceLarge),
          _Panel(
            icon: Icons.sticky_note_2_rounded,
            title: 'Notes',
            body: e.notes!,
          ),
        ],
      ],
    );
  }

  static String _date(DateTime d) =>
      '${d.day} ${MonthChips.nameOf(d.month)} ${d.year}';

  static String _sourceLabel(String source) => switch (source) {
        'circle' => 'Circle',
        'pocket' => 'Pocket',
        'bazm' => 'Bazm',
        'nazim' => 'Nazim',
        _ => 'Finance',
      };
}

/// Splits must reconcile against their parent.
class _SplitCheck extends StatelessWidget {
  final double parent;
  final List<ExpenseSplit> splits;

  const _SplitCheck({required this.parent, required this.splits});

  @override
  Widget build(BuildContext context) {
    final sum = splits.fold<double>(0, (t, s) => t + s.amount);
    // Money in this app is NUMERIC(10,2); compare to the paisa, not exactly,
    // so a representable rounding difference is not reported as a fault.
    final off = (sum - parent).abs();
    if (off < 0.01) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: spaceMedium),
      child: _Panel(
        tone: colorRed,
        icon: Icons.error_outline_rounded,
        title: 'Split lines do not add up',
        body: 'The lines total ${pkr(sum)} against ${pkr(parent)} on the '
            'expense — a difference of ${pkr(off)}. One of the two is wrong '
            'and this month will not reconcile until it is fixed.',
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final bool done;
  final bool last;

  const _Step({
    required this.icon,
    required this.title,
    required this.detail,
    required this.done,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final tone = done ? context.accent : context.textSecondary;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              IconMedallion(
                icon: icon,
                tone: done ? MedallionTone.wash : MedallionTone.ghost,
                color: tone,
                size: MedallionSize.small,
              ),
              // The connector. Expanded inside IntrinsicHeight, so it grows to
              // whatever the text beside it needs rather than a guessed height.
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: spaceMicro),
                    color: context.hairline,
                  ),
                ),
            ],
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : spaceStandard),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: context.textPrimary)),
                  const SizedBox(height: 2),
                  Text(detail,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final Color? tone;

  const _Panel({
    required this.icon,
    required this.title,
    required this.body,
    this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final c = tone ?? context.accent;

    return Container(
      padding: const EdgeInsets.all(spaceMedium),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconMedallion(
            icon: icon,
            tone: MedallionTone.wash,
            color: c,
            size: MedallionSize.small,
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: context.textPrimary)),
                const SizedBox(height: 2),
                Text(body,
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color? tone;

  const _Tag(this.label, {this.tone});

  @override
  Widget build(BuildContext context) {
    final c = tone ?? context.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceMedium, vertical: spaceMicro),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(radiusPill),
      ),
      child: Text(label,
          style: AppTextStyles.labelSmall.copyWith(color: c)),
    );
  }
}
