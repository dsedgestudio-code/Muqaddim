import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/finance_report.dart';
import '../../core/money.dart';
import '../../providers/month_close_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';

/// The monthly statement — GENERATED, not resident.
///
/// This is where the old dashboard's always-open summary card went. The
/// distinction matters: a fourteen-line ledger breakdown rendered on every app
/// open is noise, because on almost every open the reader wanted something
/// else. The same fourteen lines produced deliberately, for a month they
/// chose, is a document.
///
/// Nothing loads until "Generate" is pressed. That is not a loading trick —
/// `monthly_report_full` is a real aggregation across seven tables, and firing
/// it on every dashboard build was part of what made the old screen slow.
///
/// The PDF and CSV come from `finance_report.dart`, which already builds both
/// from one [MonthlyReport] so the two can never disagree about a figure.
class FinanceStatementScreen extends ConsumerStatefulWidget {
  const FinanceStatementScreen({super.key});

  @override
  ConsumerState<FinanceStatementScreen> createState() =>
      _FinanceStatementScreenState();
}

class _FinanceStatementScreenState
    extends ConsumerState<FinanceStatementScreen> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  /// The period actually generated, which is NOT the period selected. Changing
  /// a chip must not silently rewrite the statement on screen underneath the
  /// reader — they asked for August; August is what stays until they ask again.
  (int, int)? _generated;

  bool _sharing = false;

  bool get _stale =>
      _generated != null && _generated != (_year, _month);

  /// ⚠️ THE PDF FONTS ARE WARMED **HERE**, NOT ON THE SPLASH.
  ///
  /// They were warmed on the splash on the theory that its 2.5s was dead time
  /// the user was waiting through anyway. That theory was wrong twice over.
  ///
  /// It is not dead time — it is an ANIMATION, and `pw.Font.ttf()` parses each
  /// face synchronously on the main isolate. Four faces, ~1.5 MB, decoded
  /// against the frames that were supposed to be smooth. The owner saw it as a
  /// hang and he was right; the cheapest Android would show the same stall.
  ///
  /// And it warmed for everybody. A member, a librarian and a Roofka never
  /// generate a statement, so the cost was universal and the benefit was not.
  ///
  /// This screen is where it belongs: whoever opens it is about to press
  /// Generate, and the seconds spent choosing a month are genuinely idle.
  @override
  void initState() {
    super.initState();
    // Fire and forget. A failure must never reach the screen — the report
    // falls back to loading them on demand, which is what it did before.
    unawaited(warmReportFonts());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(title: 'Monthly statement'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceStandard, spaceScreen, 0),
            child: YearStepper(
              year: _year,
              onChanged: (y) => setState(() => _year = y),
            ),
          ),
          MonthChips(
            selected: _month,
            onSelected: (m) => setState(() => _month = m),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceMedium, spaceScreen, spaceMedium),
            child: PrimaryButton(
              label: _generated == null
                  ? 'Generate statement'
                  : _stale
                      ? 'Generate ${MonthChips.nameOf(_month)} $_year'
                      : 'Regenerate',
              icon: Icons.auto_awesome_motion_rounded,
              onPressed: () {
                AppFeedback.tap();
                // Invalidate so "Regenerate" genuinely re-reads. Without it the
                // provider would serve its cached value and the button would
                // be a no-op that looks like it worked.
                ref.invalidate(monthlyReportDataProvider(_year, _month));
                setState(() => _generated = (_year, _month));
              },
            ),
          ),
          if (_generated == null)
            const Padding(
              padding: EdgeInsets.only(top: spaceLarge),
              child: EmptyState(
                illustration: EmptyStateArt.donations,
                title: 'Nothing generated yet',
                subtitle:
                    'Pick a month and generate its statement. You will get the '
                    'full inflow, outflow and closing balance, ready to send '
                    'to the Nazim as a PDF.',
              ),
            )
          else
            _Statement(
              year: _generated!.$1,
              month: _generated!.$2,
              stale: _stale,
              sharing: _sharing,
              onShare: _share,
            ),
        ],
      ),
    );
  }

  Future<void> _share() async {
    final (y, m) = _generated!;
    final report =
        ref.read(monthlyReportDataProvider(y, m)).valueOrNull;
    if (report == null) return;

    setState(() => _sharing = true);
    try {
      await shareMonthlyReport(report);
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(context,
            message: 'Could not build the files. $e');
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }
}

class _Statement extends ConsumerWidget {
  final int year;
  final int month;
  final bool stale;
  final bool sharing;
  final VoidCallback onShare;

  const _Statement({
    required this.year,
    required this.month,
    required this.stale,
    required this.sharing,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(monthlyReportDataProvider(year, month));

    return async.when(
      loading: () => const ShimmerList(itemCount: 4, itemHeight: 90),
      error: (e, _) => ErrorState.fromError(
          e, () => ref.invalidate(monthlyReportDataProvider(year, month))),
      data: (r) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stale)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, 0, spaceScreen, spaceMedium),
              child: Text(
                'Showing ${r.monthName} ${r.year}. Generate again to switch.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ),

          _Sheet(
            children: [
              Text('${r.areaName} — ${r.monthName} ${r.year}',
                  style: AppTextStyles.headlineMedium
                      .copyWith(color: context.textPrimary)),
              const SizedBox(height: spaceLarge),

              _Line('Opening balance', r.openingBalance),

              const _Rule(),
              const _Group('INFLOW'),
              _Line('Aanat', r.aanat),
              for (final e in r.aanatByCircle.entries)
                _Line(e.key, e.value, indent: true),
              _Line('Fund', r.fund),
              _Line('Zaati Aanat', r.zaatiAanat),
              _Line('Rufaqa', r.zaatiRufaqa, indent: true),
              _Line('Karkunan', r.zaatiKarkunan, indent: true),
              _Line('Zakat received', r.zakatReceived),
              _Line('Total inflow', r.totalInflow, bold: true),

              const _Rule(),
              const _Group('OUTFLOW'),
              if (r.expensesByCategory.isEmpty)
                const _Line('No expenses this month', 0, muted: true)
              else
                for (final e in r.expensesByCategory.entries)
                  _Line(e.key, e.value, indent: true),
              _Line('General expenses', r.generalExpenses, bold: true),
              _Line('Zakat sent to Markaz', r.zakatSubmitted),
              _Line('Markaz submission', r.markaz),
              _Line('Total outflow', r.totalOutflow, bold: true),

              const _Rule(),
              _Line(
                'Closing balance',
                r.closingBalance,
                bold: true,
                color: r.closingBalance >= 0 ? context.accent : colorRed,
              ),
            ],
          ),

          if (r.specialCauses.isNotEmpty)
            _Sheet(
              children: [
                const _Group('HELD FOR SPECIAL CAUSES'),
                for (final e in r.specialCauses.entries)
                  _Line(e.key, e.value),
                _Line('Total held', r.causesTotal, bold: true),
                const SizedBox(height: spaceSmall),
                Text(
                  'Ring-fenced for their cause. Not part of the closing '
                  'balance above.',
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary),
                ),
              ],
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceMedium, spaceScreen, spaceSmall),
            child: PrimaryButton(
              label: 'Share PDF and CSV',
              icon: Icons.ios_share_rounded,
              isLoading: sharing,
              onPressed: onShare,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Row(
              children: [
                const IconMedallion(
                  icon: Icons.info_outline_rounded,
                  tone: MedallionTone.ghost,
                  size: MedallionSize.small,
                ),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Text(
                    'Generated by ${r.financeName}. The PDF is the record for '
                    'the Nazim; the CSV is the same figures for a spreadsheet.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One page of the statement. Paper, not a card: a statement is read as a
/// document, so the container stays quiet and the figures do the work.
class _Sheet extends StatelessWidget {
  final List<Widget> children;
  const _Sheet({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(
            spaceScreen, 0, spaceScreen, spaceMedium),
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}

class _Group extends StatelessWidget {
  final String text;
  const _Group(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: spaceSmall),
        child: Text(text,
            style: AppTextStyles.overline.copyWith(color: context.accent)),
      );
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: spaceMedium),
        child: Divider(height: 1, color: context.hairline),
      );
}

class _Line extends StatelessWidget {
  final String label;
  final double amount;
  final bool bold;
  final bool muted;
  final bool indent;
  final Color? color;

  const _Line(
    this.label,
    this.amount, {
    this.bold = false,
    this.muted = false,
    this.indent = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tone =
        color ?? (muted || indent ? context.textSecondary : context.textPrimary);

    return Padding(
      padding: EdgeInsets.fromLTRB(
          indent ? spaceStandard : 0, spaceMicro, 0, spaceMicro),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: (bold ? AppTextStyles.bodyLarge : AppTextStyles.bodyMedium)
                  .copyWith(color: tone),
            ),
          ),
          const SizedBox(width: spaceMedium),
          if (!muted)
            Text(
              pkr(amount),
              // Tabular figures: every row's digits sit in the same columns, so
              // the reader can compare magnitudes down the page without
              // reading a single number.
              style: (bold
                      ? AppTextStyles.numberMedium
                      : AppTextStyles.numberInline)
                  .copyWith(color: tone),
            ),
        ],
      ),
    );
  }
}
