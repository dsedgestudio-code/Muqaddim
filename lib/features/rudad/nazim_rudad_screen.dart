import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/rudad_report.dart';
import '../../providers/circles_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../providers/rudad_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/status_badge.dart';
import '../shared/role_shell.dart';
import 'nazim_rudad_viewer.dart';

/// Everything filed, bundled by month.
///
/// The Nazim does not file a Rudad — they receive them. A month is the unit
/// that matters: "January 2026" is one bundle holding every circle report,
/// every pocket report and the Bazm summary for that month. Drill into it and
/// you see who filed, who did not, and what each of them said.
///
/// Bundling by month rather than listing every report flat is what makes the
/// gap visible. A flat list of forty reports shows you forty reports; a bundle
/// showing "9 of 12 filed" shows you the three that are missing.
class NazimRudadScreen extends ConsumerStatefulWidget {
  const NazimRudadScreen({super.key});

  @override
  ConsumerState<NazimRudadScreen> createState() => _NazimRudadScreenState();
}

class _NazimRudadScreenState extends ConsumerState<NazimRudadScreen> {
  late int _year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    // Reading the bundles is the response to a Rudad notification, so the
    // badge clears here. Deferred past the first frame because it writes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(unreadNotificationsProvider.notifier).markTypeRead('rudad');
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final yearAsync = ref.watch(rudadYearProvider(_year));
    final expected = _expectedPerMonth(ref);

    return Scaffold(
      appBar: const AppHeader(title: 'Rudad'),
      body: yearAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(rudadYearProvider(_year))),
        data: (all) {
          final monthly = all.where((r) => !r.isYearly).toList();
          final yearlies = all.where((r) => r.isYearly).toList();

          final byMonth = <int, List<RudadReport>>{};
          for (final r in monthly) {
            (byMonth[r.month] ??= []).add(r);
          }

          final now = DateTime.now();
          // Only months that have actually happened. A bundle for next
          // November is not "0 of 12 filed", it is not due yet.
          final upTo = _year < now.year ? 12 : now.month;

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              YearStepper(year: _year, onChanged: (y) => setState(() => _year = y)),

              if (yearlies.isNotEmpty) ...[
                const SectionHeader(title: 'Yearly reports'),
                for (final y in yearlies)
                  AppCard(
                    title: '${_typeLabel(y.reportType)} — $_year',
                    subtitle: y.nazimAcknowledged
                        ? 'Acknowledged'
                        : 'Filed by ${y.submittedByName} — awaiting your '
                            'acknowledgement',
                    isAlert: !y.nazimAcknowledged,
                    leading: Icon(Icons.workspace_premium_outlined,
                        color: context.accent),
                    trailing: Icon(Icons.chevron_right,
                        color: context.textSecondary),
                    onTap: () => _openReport(y),
                  ),
              ],

              const SectionHeader(title: 'Monthly bundles'),
              if (upTo == 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Text('Nothing due yet this year.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
                )
              else
                // Newest first: the month someone is chasing is almost always
                // the most recent one.
                for (var m = upTo; m >= 1; m--)
                  _BundleRow(
                    year: _year,
                    month: m,
                    reports: byMonth[m] ?? const [],
                    expected: expected,
                    // `push`, not `go` — a month bundle is reached FROM this
                    // list, so it goes deeper and Back must return here. The
                    // guard in `navigation_targets_test` found this the same
                    // day it found the Pocket roster's "Add Member"; both were
                    // invisible to the previous guard, which scanned line by
                    // line and so never saw a call that wraps.
                    onTap: () => context.push(
                        '${Routes.nazim}/rudad/$_year/$m'),
                  ),

              if (monthly.isEmpty && yearlies.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(spaceScreen),
                  child: EmptyState(
                    illustration: EmptyStateArt.reports,
                    title: 'Nothing filed yet',
                    subtitle:
                        'Reports appear here as the circle, pocket and Bazm '
                        'In-Charges file them.',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openReport(RudadReport r) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => NazimRudadViewer(report: r)),
    );
    if (mounted) ref.invalidate(rudadYearProvider(_year));
  }

  static String _typeLabel(String t) => switch (t) {
        'circle' => 'Circle',
        'pocket' => 'Pocket',
        _ => 'Bazm summary',
      };
}

/// How many reports a complete month holds: one per circle, one per pocket,
/// and one Bazm summary.
int _expectedPerMonth(WidgetRef ref) {
  final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];
  final pockets = ref.watch(pocketsNotifierProvider).valueOrNull ?? const [];
  // Retired circles and pockets are already filtered out of both lists (99b),
  // so a retired scope stops being expected rather than showing as overdue
  // forever.
  return circles.length + pockets.length + 1;
}

class _BundleRow extends StatelessWidget {
  final int year;
  final int month;
  final List<RudadReport> reports;
  final int expected;
  final VoidCallback onTap;

  const _BundleRow({
    required this.year,
    required this.month,
    required this.reports,
    required this.expected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final filed = reports.where((r) => r.isSubmitted).length;
    final complete = expected > 0 && filed >= expected;
    final drafts = reports.where((r) => r.isDraft).length;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: complete ? context.pillTint : context.pageSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                MonthChips.nameOf(month),
                style: AppTextStyles.labelSmall.copyWith(
                  color: complete ? context.deep : context.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${MonthChips.nameOf(month)} $year',
                      style: AppTextStyles.bodyLarge.copyWith(color: onSurface)),
                  Text(
                    [
                      '$filed of $expected filed',
                      if (drafts > 0) '$drafts still draft',
                    ].join('  ·  '),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: complete ? null : colorRed,
                    ),
                  ),
                  const SizedBox(height: spaceSmall),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: expected == 0 ? 0 : (filed / expected).clamp(0.0, 1.0),
                      minHeight: 3,
                      backgroundColor: context.hairline,
                      valueColor: AlwaysStoppedAnimation(
                          complete ? context.accent : colorRed),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: spaceMedium),
            Icon(Icons.chevron_right, color: context.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// One month, opened
// ═══════════════════════════════════════════════════════════════════════════

/// Everything filed for one month, and everyone who has not filed.
///
/// Grouped by report type because that is how the reporting lines run: circle
/// reports come straight to the Nazim, pocket reports come up through the Bazm
/// In-Charge, and the Bazm summary is the roll-up of those.
class NazimRudadBundleScreen extends ConsumerWidget {
  final int year;
  final int month;

  const NazimRudadBundleScreen({
    required this.year,
    required this.month,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yearAsync = ref.watch(rudadYearProvider(year));
    final circles = ref.watch(circlesNotifierProvider).valueOrNull ?? const [];
    final pockets = ref.watch(pocketsNotifierProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppHeader(title: '${MonthChips.nameOf(month)} $year'),
      body: yearAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(rudadYearProvider(year))),
        data: (all) {
          final forMonth =
              all.where((r) => r.month == month && !r.isYearly).toList();

          final circleReports =
              forMonth.where((r) => r.isCircleReport).toList();
          final pocketReports =
              forMonth.where((r) => r.isPocketReport).toList();
          final bazm = forMonth.where((r) => r.isBazmSummary).toList();

          // Who has not filed. Naming them is the point of the bundle — a
          // count tells you three are missing, this tells you which three.
          final filedCircleIds =
              circleReports.map((r) => r.circleId).whereType<String>().toSet();
          final filedPocketIds =
              pocketReports.map((r) => r.pocketId).whereType<String>().toSet();
          final missingCircles =
              circles.where((c) => !filedCircleIds.contains(c.id)).toList();
          final missingPockets =
              pockets.where((p) => !filedPocketIds.contains(p.id)).toList();

          return ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              SectionHeader(title: 'Bazm summary  ·  ${bazm.length}'),
              if (bazm.isEmpty)
                const _Missing('The Bazm In-Charge has not filed the summary.')
              else
                for (final r in bazm)
                  _ReportRow(report: r, scope: 'All pockets'),

              SectionHeader(title: 'Circle reports  ·  ${circleReports.length}'),
              for (final r in circleReports)
                _ReportRow(report: r, scope: r.circleName ?? 'Circle'),
              for (final c in missingCircles) _Missing('${c.name} — not filed'),

              SectionHeader(title: 'Pocket reports  ·  ${pocketReports.length}'),
              for (final r in pocketReports)
                _ReportRow(report: r, scope: r.pocketName ?? 'Pocket'),
              for (final p in missingPockets) _Missing('${p.name} — not filed'),
            ],
          );
        },
      ),
    );
  }
}

class _ReportRow extends ConsumerWidget {
  final RudadReport report;
  final String scope;

  const _ReportRow({required this.report, required this.scope});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      title: scope,
      subtitle: [
        report.submittedByName,
        if (report.isSubmitted && report.submittedAt != null)
          'filed ${report.submittedAt!.day}/${report.submittedAt!.month}'
        else
          'draft',
        if (report.isAutoAggregated) 'rolled up',
        if (report.nazimAnnotation != null) 'annotated',
      ].where((s) => s.isNotEmpty).join('  ·  '),
      leading: Icon(
        report.nazimAnnotation != null
            ? Icons.sticky_note_2_outlined
            : Icons.article_outlined,
        color: report.isSubmitted ? context.accent : context.textSecondary,
      ),
      trailing: StatusBadge(
        status:
            report.isSubmitted ? BadgeStatus.approved : BadgeStatus.pending,
      ),
      onTap: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => NazimRudadViewer(report: report)),
        );
        // The annotation may have changed; the list shows whether one exists.
        ref.invalidate(rudadYearProvider(report.year));
      },
    );
  }
}

class _Missing extends StatelessWidget {
  final String text;
  const _Missing(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceSmall),
        child: Row(
          children: [
            const Icon(Icons.remove_circle_outline, size: 18, color: colorRed),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Text(text,
                  style: AppTextStyles.bodyMedium.copyWith(color: colorRed)),
            ),
          ],
        ),
      );
}
