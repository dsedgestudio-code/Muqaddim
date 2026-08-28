import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../providers/circle_ledger_provider.dart';
import '../../providers/collection_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/shimmer_list.dart';

/// One Muawein's Aanat across a whole year.
///
/// The collection screen shows one month at a time, which is the right shape
/// for logging and the wrong shape for chasing. Chasing needs the opposite
/// view: not "who paid in August" but "which months has this person missed",
/// and that question had nowhere to be asked.
///
/// So the GAPS are the subject here, not the payments. A month with no row is
/// drawn as a gap rather than omitted, because an absent row is exactly the
/// thing worth seeing — the old grid simply had nothing there and the eye
/// slid past it.
class MuaweinHistoryScreen extends ConsumerStatefulWidget {
  final String muaweinId;

  const MuaweinHistoryScreen({required this.muaweinId, super.key});

  @override
  ConsumerState<MuaweinHistoryScreen> createState() =>
      _MuaweinHistoryScreenState();
}

class _MuaweinHistoryScreenState extends ConsumerState<MuaweinHistoryScreen> {
  late int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allMuawineenProvider).valueOrNull ?? const [];
    final who = all.where((m) => m.id == widget.muaweinId).firstOrNull;
    final async = ref.watch(muaweinYearProvider(widget.muaweinId, _year));

    return Scaffold(
      appBar: AppHeader(
        title: who?.name ?? 'Muawein',
        subtitle: who?.circleName,
      ),
      body: async.when(
        loading: () => const ShimmerList(itemCount: 4, itemHeight: 80),
        error: (e, _) => ErrorState.fromError(e,
            () => ref.invalidate(muaweinYearProvider(widget.muaweinId, _year))),
        data: (byMonth) {
          // Only months that have already happened can be "missed". Chasing
          // someone in August for their December contribution is nonsense, and
          // counting eleven unpaid future months as gaps would make every
          // record look terrible all year.
          final now = DateTime.now();
          final lastMonth =
              _year < now.year ? 12 : (_year > now.year ? 0 : now.month);

          final paid = <int>[];
          final missed = <int>[];
          for (var m = 1; m <= lastMonth; m++) {
            ((byMonth[m] ?? 0) > 0 ? paid : missed).add(m);
          }
          final total =
              byMonth.values.fold<double>(0, (t, v) => t + v);

          return ListView(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceStandard, spaceScreen, spaceXL),
            children: [
              YearStepper(
                year: _year,
                onChanged: (y) => setState(() => _year = y),
              ),
              const SizedBox(height: spaceLarge),

              Text(pkr(total),
                  style: AppTextStyles.numberLarge
                      .copyWith(color: context.accent)),
              Text(
                lastMonth == 0
                    ? 'Nothing due yet in $_year.'
                    : '${paid.length} of $lastMonth months contributed',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),

              const SizedBox(height: spaceLarge),

              if (missed.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(spaceMedium),
                  decoration: BoxDecoration(
                    color: colorWarning.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(radiusCard),
                    border:
                        Border.all(color: colorWarning.withValues(alpha: 0.28)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const IconMedallion(
                        icon: Icons.event_busy_rounded,
                        tone: MedallionTone.wash,
                        color: colorWarning,
                        size: MedallionSize.small,
                      ),
                      const SizedBox(width: spaceMedium),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              missed.length == 1
                                  ? 'One month outstanding'
                                  : '${missed.length} months outstanding',
                              style: AppTextStyles.bodyMedium
                                  .copyWith(color: context.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              missed
                                  .map(MonthChips.nameOf)
                                  .join(', '),
                              style: AppTextStyles.labelSmall
                                  .copyWith(color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else if (lastMonth > 0)
                Row(
                  children: [
                    const IconMedallion(
                      icon: Icons.check_rounded,
                      tone: MedallionTone.wash,
                      color: colorSuccess,
                      size: MedallionSize.small,
                    ),
                    const SizedBox(width: spaceMedium),
                    Expanded(
                      child: Text('Fully paid up for $_year.',
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: context.textSecondary)),
                    ),
                  ],
                ),

              const SizedBox(height: spaceLarge),
              Text('THE YEAR',
                  style:
                      AppTextStyles.overline.copyWith(color: context.accent)),
              const SizedBox(height: spaceSmall),

              for (var m = 1; m <= 12; m++)
                _MonthRow(
                  month: m,
                  amount: byMonth[m],
                  future: m > lastMonth,
                ),

              if (all.isEmpty && who == null) ...[
                const SizedBox(height: spaceLarge),
                const EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'Muawein not found',
                  subtitle: 'They may have been removed from the list.',
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  final int month;
  final double? amount;
  final bool future;

  const _MonthRow({
    required this.month,
    required this.amount,
    required this.future,
  });

  @override
  Widget build(BuildContext context) {
    final paid = (amount ?? 0) > 0;

    // Three states, not two. A month that has not arrived is neither paid nor
    // missed, and colouring it like a miss is what would make an honest record
    // look like a delinquent one every January.
    final (icon, tone, label) = future
        ? (Icons.remove_rounded, context.textMuted, 'Not due yet')
        : paid
            ? (Icons.check_rounded, context.accent, null)
            : (Icons.close_rounded, colorWarning, 'Nothing recorded');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: spaceMicro),
      child: Row(
        children: [
          Icon(icon, size: 16, color: tone),
          const SizedBox(width: spaceMedium),
          SizedBox(
            width: 44,
            child: Text(MonthChips.nameOf(month),
                style: AppTextStyles.bodyMedium.copyWith(
                    color: future ? context.textMuted : context.textPrimary)),
          ),
          Expanded(
            child: label == null
                ? const SizedBox.shrink()
                : Text(label,
                    style:
                        AppTextStyles.labelSmall.copyWith(color: tone)),
          ),
          if (paid)
            Text(pkr(amount!),
                style: AppTextStyles.numberInline
                    .copyWith(color: context.textPrimary)),
        ],
      ),
    );
  }
}
