import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/collection_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// Zaati Aanat as a year grid: members down, twelve months across.
///
/// The whole year at once, because the question this tab answers is "who has
/// gaps" — and a gap is only visible next to the months that are filled. A
/// month-at-a-time view would hide exactly what you are looking for.
///
/// The grid scrolls horizontally inside a fixed name column, so a name never
/// scrolls away from its own row.
class ZaatiAanatTab extends ConsumerStatefulWidget {
  /// Hides every write affordance. Used by the Nazim's read-only Finance
  /// overlay (BUILD_06), which reuses this tab rather than duplicating it —
  /// the Nazim reads the books, Finance keeps them.
  final bool readOnly;

  const ZaatiAanatTab({this.readOnly = false, super.key});

  @override
  ConsumerState<ZaatiAanatTab> createState() => _ZaatiAanatTabState();
}

class _ZaatiAanatTabState extends ConsumerState<ZaatiAanatTab> {
  late int _year = DateTime.now().year;

  static const _nameWidth = 130.0;
  static const _cellWidth = 74.0;

  @override
  Widget build(BuildContext context) {
    // Same two-role situation as aanat_tab: the Nazim sees this embedded in
    // their read-only overlay, and the router guard refuses them /finance.
    // Hide the action rather than offer a trapdoor. See the note there.
    // `readOnly` is the signal the screen already had for exactly this — the
    // Nazim overlay constructs these tabs with `readOnly: true`. Using it here
    // rather than re-deriving the role keeps one source of truth.
    final canManage = !widget.readOnly;

    final membersAsync = ref.watch(financeMembersProvider);
    final grid = ref.watch(zaatiForYearProvider(_year)).valueOrNull ?? const {};

    return Column(
      children: [
        YearStepper(year: _year, onChanged: (y) => setState(() => _year = y)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
          child: Row(
            children: [
              const Spacer(),
              if (canManage)
                TextButton.icon(
                  onPressed: () =>
                      context.push('${Routes.finance}/collection/members'),
                  icon: const Icon(Icons.group_outlined, size: 18),
                  label: const Text('Manage Members'),
                ),
            ],
          ),
        ),
        Expanded(
          child: membersAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e, () => ref.invalidate(financeMembersProvider)),
            data: (members) {
              if (members.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'No members yet',
                  subtitle: canManage
                      ? 'Add the Rufaqa and Karkunan who contribute Zaati Aanat.'
                      : 'Finance has not added contributing members yet. '
                          'Entries appear here once they do.',
                  action: canManage
                      ? SizedBox(
                          width: 240,
                          child: PrimaryButton(
                            label: 'Manage Members',
                            icon: Icons.group_outlined,
                            onPressed: () => context
                                .push('${Routes.finance}/collection/members'),
                          ),
                        )
                      : null,
                );
              }

              final rufaqa = members.where((m) => m.isRufaqa).toList();
              final karkunan = members.where((m) => !m.isRufaqa).toList();

              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (rufaqa.isNotEmpty)
                      _Section(
                        title: 'RUFAQA',
                        members: rufaqa,
                        grid: grid,
                        nameWidth: _nameWidth,
                        cellWidth: _cellWidth,
                        onCell: _logCell,
                      ),
                    if (karkunan.isNotEmpty)
                      _Section(
                        title: 'KARKUNAN',
                        members: karkunan,
                        grid: grid,
                        nameWidth: _nameWidth,
                        cellWidth: _cellWidth,
                        onCell: _logCell,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          spaceScreen, spaceMedium, spaceScreen, spaceXL),
                      child: Text('Tap any cell to log that month.',
                          style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _logCell(FinanceMember member, int month) async {
    if (widget.readOnly) return;
    final grid = ref.read(zaatiForYearProvider(_year)).valueOrNull ?? const {};
    final current = grid[member.id]?[month];

    final amount = await showModalBottomSheet<double>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _ZaatiCellSheet(
        name: member.name,
        month: month,
        year: _year,
        initial: current,
      ),
    );
    if (amount == null || !mounted) return;

    try {
      await ref.read(collectionActionsProvider.notifier).logZaati(
            memberId: member.id,
            year: _year,
            month: month,
            amount: amount,
          );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isClosedMonthError(e)
            ? 'That month is closed. Ask the Nazim to reopen it.'
            : 'Could not save that entry.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<FinanceMember> members;
  final ZaatiYear grid;
  final double nameWidth;
  final double cellWidth;
  final void Function(FinanceMember, int) onCell;

  const _Section({
    required this.title,
    required this.members,
    required this.grid,
    required this.nameWidth,
    required this.cellWidth,
    required this.onCell,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    // Per-month totals across this section, for the footer row.
    final monthTotals = <int, double>{};
    for (final m in members) {
      grid[m.id]?.forEach((month, amount) {
        monthTotals[month] = (monthTotals[month] ?? 0) + amount;
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceLarge, spaceScreen, spaceSmall),
          child: Text(title, style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  SizedBox(width: nameWidth),
                  for (var m = 1; m <= 12; m++)
                    SizedBox(
                      width: cellWidth,
                      child: Center(
                        child: Text(MonthChips.nameOf(m),
                            style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                      ),
                    ),
                  SizedBox(
                    width: cellWidth,
                    child: Center(
                      child: Text('Total', style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                    ),
                  ),
                ],
              ),
              const Divider(height: 1),

              for (final member in members)
                _MemberRow(
                  member: member,
                  months: grid[member.id] ?? const {},
                  nameWidth: nameWidth,
                  cellWidth: cellWidth,
                  onCell: onCell,
                ),

              const Divider(height: 1),
              Row(
                children: [
                  SizedBox(
                    width: nameWidth,
                    child: Padding(
                      padding: const EdgeInsets.only(left: spaceScreen),
                      child: Text('Total',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: onSurface)),
                    ),
                  ),
                  for (var m = 1; m <= 12; m++)
                    SizedBox(
                      width: cellWidth,
                      child: Center(
                        child: Text(
                          (monthTotals[m] ?? 0) == 0
                              ? '—'
                              : amountOnly(monthTotals[m]),
                          style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                        ),
                      ),
                    ),
                  SizedBox(
                    width: cellWidth,
                    child: Center(
                      child: Text(
                        amountOnly(monthTotals.values
                            .fold<double>(0, (t, v) => t + v)),
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.highlight),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  final FinanceMember member;
  final Map<int, double> months;
  final double nameWidth;
  final double cellWidth;
  final void Function(FinanceMember, int) onCell;

  const _MemberRow({
    required this.member,
    required this.months,
    required this.nameWidth,
    required this.cellWidth,
    required this.onCell,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final total = months.values.fold<double>(0, (t, v) => t + v);

    return Row(
      children: [
        SizedBox(
          width: nameWidth,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceMedium, spaceSmall, spaceMedium),
            child: Text(
              member.name,
              style: AppTextStyles.bodyMedium.copyWith(color: onSurface),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        for (var m = 1; m <= 12; m++)
          SizedBox(
            width: cellWidth,
            child: InkWell(
              onTap: () => onCell(member, m),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: spaceMedium),
                child: Center(
                  child: Text(
                    (months[m] ?? 0) == 0 ? '—' : amountOnly(months[m]),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: (months[m] ?? 0) == 0
                          ? context.textSecondary
                          : onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        SizedBox(
          width: cellWidth,
          child: Center(
            child: Text(
              total == 0 ? '—' : amountOnly(total),
              style: AppTextStyles.bodyMedium.copyWith(
                color: total == 0 ? context.textSecondary : context.highlight,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ZaatiCellSheet extends StatefulWidget {
  final String name;
  final int month;
  final int year;
  final double? initial;

  const _ZaatiCellSheet({
    required this.name,
    required this.month,
    required this.year,
    this.initial,
  });

  @override
  State<_ZaatiCellSheet> createState() => _ZaatiCellSheetState();
}

class _ZaatiCellSheetState extends State<_ZaatiCellSheet> {
  late final _amount = TextEditingController(
      text: moneyFieldText(widget.initial));
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.name, style: AppTextStyles.headlineLarge),
          const SizedBox(height: spaceMicro),
          Text('${MonthChips.nameOf(widget.month)} ${widget.year}',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
          const SizedBox(height: spaceLarge),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount',
              errorText: _error,
              helperText: 'Enter 0 to record that nothing came in.',
            ),
          ),
          const SizedBox(height: spaceLarge),
          PrimaryButton(
            label: 'Save',
            onPressed: () {
              final n = double.tryParse(_amount.text.trim());
              if (n == null || n < 0) {
                setState(() => _error = 'Enter an amount, 0 or more');
                return;
              }
              Navigator.of(context).pop(n);
            },
          ),
        ],
      ),
    );
  }
}
