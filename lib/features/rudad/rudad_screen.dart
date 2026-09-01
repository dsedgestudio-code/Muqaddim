import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/profile.dart';
import '../../models/rudad_report.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/rudad_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';
import '../shared/role_shell.dart';
import 'rudad_canvas_screen.dart';
import 'rudad_field.dart';

/// The Rudad tab, for whichever in-charge opens it.
///
/// One screen, three scopes. Which report you file follows from your role and
/// nothing else:
///
///   Circle In-Charge  → the circle report, for your circle
///   Pocket In-Charge  → the pocket report, for your pocket
///   Bazm In-Charge    → the Bazm summary, rolled up from every pocket report
///
/// The Bazm In-Charge does not fill a blank form. Their summary starts as an
/// aggregate of the pocket reports underneath them — which they then read,
/// correct and file. That review is required, not a formality: the rollup is
/// arithmetic, and arithmetic does not know when a pocket mis-typed a figure.
class RudadScreen extends ConsumerStatefulWidget {
  final int currentIndex;
  final void Function(BuildContext, int) onTabSelected;

  const RudadScreen({
    required this.currentIndex,
    required this.onTabSelected,
    super.key,
  });

  @override
  ConsumerState<RudadScreen> createState() => _RudadScreenState();
}

class _RudadScreenState extends ConsumerState<RudadScreen> {
  late int _year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    // Opening the tab IS the response to a Rudad notification, so the badge
    // clears here rather than needing a separate notifications screen to drain
    // the queue. Deferred past the first frame: it writes, and a write during
    // build would rebuild the widget mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(unreadNotificationsProvider.notifier).markTypeRead('rudad');
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final scope = _RudadScope.of(profile);
    final yearAsync = ref.watch(rudadYearProvider(_year));

    return RoleShell(
      profile: profile,
      currentIndex: widget.currentIndex,
      onTabSelected: (i) => widget.onTabSelected(context, i),
      appBar: const AppHeader(title: 'Rudad'),
      body: yearAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(rudadYearProvider(_year))),
        data: (all) {
          if (scope == null) {
            return const Padding(
              padding: EdgeInsets.all(spaceScreen),
              child: Center(
                child: Text(
                  'Rudad is filed by the Circle, Pocket and Bazm In-Charges. '
                  'Your role does not file one.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            );
          }

          // Mine for this year, keyed by month. RLS already narrowed the set;
          // this narrows it to the scope's own reports rather than the pocket
          // reports a Bazm In-Charge can also see.
          final mine = <int, RudadReport>{
            for (final r in all)
              if (r.reportType == scope.reportType && !r.isYearly) r.month: r,
          };

          final submitted = mine.values.where((r) => r.isSubmitted).length;
          final yearly = all
              .where((r) => r.isYearly && r.reportType == scope.reportType)
              .firstOrNull;

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              YearStepper(year: _year, onChanged: (y) => setState(() => _year = y)),

              _YearDots(
                reports: mine,
                onTap: (m) => _open(scope, m),
              ),

              if (scope.reportType == 'bazm_summary') _BazmNote(),

              const SectionHeader(title: 'Months'),
              for (var m = 1; m <= 12; m++)
                _MonthRow(
                  month: m,
                  report: mine[m],
                  onTap: () => _open(scope, m),
                ),

              // ── Yearly ────────────────────────────────────────────────
              // Hidden until every month is in. A yearly report built from
              // gaps would be a summary of an incomplete year presented as a
              // complete one.
              if (submitted == 12) ...[
                const SectionHeader(title: 'Yearly report'),
                _YearlyCard(
                  year: _year,
                  existing: yearly,
                  onGenerate: () => _openYearly(scope, mine),
                ),
              ] else ...[
                const SectionHeader(title: 'Yearly report'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text(
                    '$submitted of 12 months filed. The yearly report unlocks '
                    'once every month is in.',
                    style: AppTextStyles.bodyMedium,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _open(_RudadScope scope, int month) async {
    // The Bazm summary is pre-filled from the pocket reports for that month,
    // then reviewed. Everything else starts from its own autofill.
    Map<String, String>? seed;
    if (scope.reportType == 'bazm_summary') {
      final pockets =
          await ref.read(pocketReportsForMonthProvider(_year, month).future);
      if (!mounted) return;

      if (pockets.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            'No pocket reports for ${MonthChips.nameOf(month)} yet. The '
            'summary rolls those up, so there is nothing to review.',
          ),
        ));
        return;
      }
      seed = aggregateReports(pocketTemplate, pockets);
    }

    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RudadCanvasScreen(
          reportType: scope.reportType,
          entityId: scope.entityId,
          year: _year,
          month: month,
          seedValues: seed,
        ),
      ),
    );

    if (saved == true && mounted) ref.invalidate(rudadYearProvider(_year));
  }

  Future<void> _openYearly(
      _RudadScope scope, Map<int, RudadReport> months) async {
    final template = rudadTemplates[scope.reportType]!;
    final seed = aggregateReports(template, months.values.toList());

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RudadCanvasScreen(
          reportType: scope.reportType,
          entityId: scope.entityId,
          year: _year,
          // Month 0 is the yearly row — the CHECK constraint in 99g reserves
          // it, so a yearly report can never collide with a monthly one.
          month: 0,
          isYearly: true,
          seedValues: seed,
        ),
      ),
    );

    if (saved == true && mounted) ref.invalidate(rudadYearProvider(_year));
  }
}

/// Which report this person files, and for what.
class _RudadScope {
  final String reportType;
  final String? entityId;

  const _RudadScope(this.reportType, this.entityId);

  static _RudadScope? of(Profile p) {
    if (p.isCircleIncharge) return _RudadScope('circle', p.circleId);
    if (p.isPocketIncharge) return _RudadScope('pocket', p.pocketId);
    // A Bazm summary belongs to no single pocket, so it carries no scope id.
    if (p.isBazmIncharge) return const _RudadScope('bazm_summary', null);
    return null;
  }
}

/// Twelve dots, one per month. The whole year at a glance.
class _YearDots extends StatelessWidget {
  final Map<int, RudadReport> reports;
  final ValueChanged<int> onTap;

  const _YearDots({required this.reports, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
        itemCount: 12,
        separatorBuilder: (_, __) => const SizedBox(width: spaceMedium),
        itemBuilder: (_, i) {
          final month = i + 1;
          final r = reports[month];
          final colour = r == null
              ? colorBorder
              : (r.isSubmitted ? colorPrimary : colorWarning);

          return InkWell(
            onTap: () => onTap(month),
            borderRadius: BorderRadius.circular(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: colour,
                    shape: BoxShape.circle,
                  ),
                  child: r != null && r.isSubmitted
                      ? const Icon(Icons.check, size: 16, color: colorWhite)
                      : null,
                ),
                const SizedBox(height: spaceMicro),
                Text(MonthChips.nameOf(month),
                    style: AppTextStyles.labelSmall),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  final int month;
  final RudadReport? report;
  final VoidCallback onTap;

  const _MonthRow({
    required this.month,
    required this.report,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = report;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(MonthChips.nameOf(month),
                      style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                  const SizedBox(height: spaceMicro),
                  if (r == null)
                    const Text('Not started', style: AppTextStyles.labelSmall)
                  else if (r.isSubmitted)
                    Text(
                      'Filed ${r.submittedAt?.day ?? '?'}/'
                      '${r.submittedAt?.month ?? '?'}',
                      style: AppTextStyles.labelSmall,
                    )
                  else
                    const Text('Draft — not yet filed',
                        style: AppTextStyles.labelSmall),

                  // A bar, no percentage text: the number invites arguing over
                  // a figure that is only a proxy for "is this finished".
                  if (r != null) ...[
                    const SizedBox(height: spaceSmall),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: (r.completenessPct / 100).clamp(0.0, 1.0),
                        minHeight: 3,
                        backgroundColor: colorBorder,
                        valueColor: AlwaysStoppedAnimation(
                            r.isSubmitted ? colorPrimary : colorWarning),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: spaceMedium),
            if (r == null)
              const Icon(Icons.add_circle_outline, color: colorTextSecondary)
            else
              StatusBadge(
                status: r.isSubmitted
                    ? BadgeStatus.approved
                    : BadgeStatus.pending,
              ),
          ],
        ),
      ),
    );
  }
}

class _BazmNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.fromLTRB(
            spaceScreen, spaceSmall, spaceScreen, 0),
        child: Text(
          'Your summary is rolled up from the pocket reports for that month. '
          'Open it to read, correct and file — the totals are arithmetic, and '
          'arithmetic cannot tell when a pocket mis-typed a figure.',
          style: AppTextStyles.labelSmall,
        ),
      );
}

class _YearlyCard extends StatelessWidget {
  final int year;
  final RudadReport? existing;
  final VoidCallback onGenerate;

  const _YearlyCard({
    required this.year,
    required this.existing,
    required this.onGenerate,
  });

  @override
  Widget build(BuildContext context) {
    if (existing != null && existing!.isSubmitted) {
      return AppCard(
        title: 'Yearly report $year',
        subtitle: 'Filed. Awaiting the Nazim\'s acknowledgement.',
        leading: const Icon(Icons.workspace_premium_outlined,
            color: colorPrimary),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [colorSkyLight, colorAccentLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('All 12 months filed',
                style: AppTextStyles.headlineMedium
                    .copyWith(color: context.textPrimary)),
            const SizedBox(height: spaceMicro),
            Text(
              existing == null
                  ? 'The yearly report starts as a roll-up of the twelve. '
                      'Review it before filing.'
                  : 'A draft yearly report is waiting. Reopen it to finish.',
              style: AppTextStyles.bodyMedium.copyWith(color: context.textPrimary),
            ),
            const SizedBox(height: spaceMedium),
            PrimaryButton(
              label: existing == null
                  ? 'Generate yearly report'
                  : 'Continue yearly report',
              icon: Icons.auto_awesome,
              onPressed: onGenerate,
            ),
          ],
        ),
      ),
    );
  }
}
