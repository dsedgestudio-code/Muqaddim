import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/money.dart';
import '../../providers/announcements_provider.dart';
import '../../providers/nazim_provider.dart';
import '../../widgets/activity_row.dart';
import '../../widgets/announcement_banner.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/progress_card.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// The Nazim's executive cockpit — and the pattern every other dashboard
/// follows.
///
/// Four bands, in this order, on every role:
///   1. [DashboardHeader]  — gradient, Bismillah, Hijri date, prayer strip
///   2. [ProgressCard]     — the one number that answers "where are we?"
///   3. [CockpitGrid]      — six ways in, as tinted tiles
///   4. Activity feed      — what has happened lately, newest first
///
/// The order is deliberate: identity, then status, then action, then history.
/// A role that has nothing for a band drops the band rather than reordering,
/// so the app never asks anyone to re-learn where things are.
class NazimDashboard extends ConsumerWidget {
  const NazimDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = watchProfile(ref);
    if (profile == null) {
      return const Scaffold(body: ShimmerList());
    }

    final summaryAsync = ref.watch(nazimSummaryProvider);
    final announcement = ref.watch(latestAnnouncementProvider).valueOrNull;

    return RoleShell(
      profile: profile,
      currentIndex: 0,
      onTabSelected: (i) => _onTab(context, i),
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          // ⚠️ EVERYTHING THIS SCREEN SHOWS, NOT JUST THE SUMMARY. The gesture
          // means "refresh what I am looking at", and it was refreshing one of
          // the three providers behind it — so pulling down on a dashboard
          // whose Rudad list was stale did nothing and looked broken.
          //
          // It mattered less when every provider auto-disposed on navigation;
          // `cacheFor` holds them for three minutes now, which makes this
          // gesture the only way to force a refetch rather than a shortcut.
          ref.invalidate(nazimSummaryProvider);
          ref.invalidate(currentMonthRudadProvider);
          ref.invalidate(latestAnnouncementProvider);
          await ref.read(nazimSummaryProvider.future);
        },
        child: summaryAsync.when(
          loading: () => const ShimmerList(itemCount: 6, itemHeight: 96),
          error: (e, _) => ListView(
            children: [
              SizedBox(height: MediaQuery.sizeOf(context).height * 0.25),
              ErrorState.fromError(
                  e, () => ref.invalidate(nazimSummaryProvider)),
            ],
          ),
          data: (s) {
            final expected = s.circleCount + s.pocketCount;
            final filed =
                (expected - s.pendingRudad).clamp(0, expected).toInt();
            final progress = expected > 0 ? filed / expected : 1.0;

            return ListView(
              padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
              children: [
                DashboardHeader(
                  name: profile.fullName,
                  subtitle: 'Nazim  ·  ${s.roofkaCount} Rufqa  ·  '
                      '${s.memberCount} members',
                ),

                if (announcement != null) ...[
                  const SizedBox(height: spaceSmall),
                  AnnouncementBanner(announcement: announcement),
                ],

                ProgressCard(
                  value: progress,
                  title: 'Organization',
                  subtitle: s.hasOverdueRudad
                      ? '$filed of $expected Rudad submitted  ·  '
                          '${s.pendingRudad} outstanding'
                      : 'All $expected Rudad submitted',
                  onTap: () => context.push('${Routes.nazim}/rudad'),
                ),

                // The same day asks the same of everyone. Holding a responsibility
                // does not change what five prayers are, so this card is identical
                // on every role's dashboard.
                const PrayerCheckCard(),

                const SectionHeader(title: 'Quick Cockpit'),
                CockpitGrid(
                  crossAxisCount: 3,
                  cards: [
                    CockpitCardData(
                      label: 'Circle\nReports',
                      icon: Icons.donut_large_rounded,
                      accentColor: s.hasOverdueRudad ? colorRed : null,
                      isAlert: s.hasOverdueRudad,
                      statusBadge:
                          s.hasOverdueRudad ? '${s.pendingRudad} due' : 'all in',
                      onTap: () => context.push('${Routes.nazim}/rudad'),
                    ),
                    CockpitCardData(
                      label: 'Finance\n& Aanat',
                      icon: Icons.account_balance_wallet_rounded,
                      statusBadge: _compactPkr(s.financeBalance),
                      statusColor:
                          s.financeBalance >= 0 ? colorSuccess : colorRed,
                      onTap: () => context.push('${Routes.nazim}/finance'),
                    ),
                    CockpitCardData(
                      label: 'Program\nAttendance',
                      icon: Icons.event_available_rounded,
                      statusBadge: '${s.programsThisMonth} held',
                      onTap: () => context.push('${Routes.nazim}/heatmap'),
                    ),
                    // The Nazim's OWN gatherings, as opposed to the heatmap of
                    // everyone else's. Impossible to log until 99v §1 allowed a
                    // programme that belongs to no circle and no pocket.
                    CockpitCardData(
                      label: 'Jamiyat\nProgrammes',
                      icon: Icons.groups_2_rounded,
                      statusBadge: 'log one',
                      onTap: () => context.push('${Routes.nazim}/programs'),
                    ),
                    CockpitCardData(
                      label: 'Library\n& Books',
                      icon: Icons.menu_book_rounded,
                      statusBadge: 'books',
                      onTap: () => context.push('${Routes.nazim}/library'),
                    ),
                    CockpitCardData(
                      label: 'Member\nHub',
                      icon: Icons.people_alt_rounded,
                      statusBadge: '${s.memberCount} act',
                      onTap: () => context.push('${Routes.nazim}/members'),
                    ),
                    CockpitCardData(
                      label: 'Circles\n& Bazm',
                      icon: Icons.account_tree_rounded,
                      statusBadge: '${s.circleCount}c·${s.pocketCount}p',
                      onTap: () => context.push('${Routes.nazim}/circles'),
                    ),
                    // The Nazim had no wall until 99v — the one person who
                    // speaks to the whole organisation had to relay it through
                    // eight Circle In-Charges.
                    CockpitCardData(
                      label: 'Jamiyat\nWall',
                      icon: Icons.campaign_rounded,
                      statusBadge: 'announce',
                      onTap: () => context.push('${Routes.nazim}/wall'),
                    ),
                  ],
                ),

                if (s.hasOverdueRudad) _OverdueBanner(count: s.pendingRudad),

                const _RecentActivity(),
              ],
            );
          },
        ),
      ),
    );
  }

  /// `PKR 142k` — a balance has to fit a badge two-thirds of a tile wide, and
  /// `PKR 142,350` does not.
  static String _compactPkr(double amount) {
    final abs = amount.abs();
    if (abs >= 100000) {
      return '${NumberFormat('#,##0.#').format(amount / 100000)}L';
    }
    if (abs >= 1000) {
      return '${NumberFormat('#,##0').format(amount / 1000)}k';
    }
    return amountOnly(amount);
  }

  void _onTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go(Routes.nazim);
      case 1:
        context.push('${Routes.nazim}/circles');
      // Was `${Routes.nazim}/bazm` — see AppBottomNav._nazimTabs: that slot is
      // now the shared Leaderboard, and the pocket list moved to More.
      case 2:
        context.push(Routes.leaderboard);
      case 3:
        context.push('${Routes.nazim}/members');
      case 4:
        context.push('${Routes.nazim}/more');
    }
  }
}

/// A single red line when Rudad are outstanding.
///
/// Deliberately NOT a list of who is late. The Rudad screen is one tap away and
/// shows exactly that; repeating it here turns the dashboard into a second,
/// staler copy of a screen that already exists.
class _OverdueBanner extends StatelessWidget {
  final int count;

  const _OverdueBanner({required this.count});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            spaceScreen, spaceSmall, spaceScreen, 0),
        child: Container(
          padding: const EdgeInsets.all(spaceMedium),
          decoration: BoxDecoration(
            color: colorRed.withValues(alpha: context.isDark ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(radiusCard),
            border: Border.all(color: colorRed.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: colorRed),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Text(
                  '$count report${count == 1 ? '' : 's'} not yet submitted this '
                  'month. One Rudad is expected from every circle and pocket.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ).animate().fadeIn(duration: 300.ms);
}

/// What has landed lately, newest first.
class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filed = ref.watch(currentMonthRudadProvider).valueOrNull ?? const [];
    final submitted = filed.where((r) => !r.isDraft).toList()
      ..sort((a, b) => (b.submittedAt ?? DateTime(0))
          .compareTo(a.submittedAt ?? DateTime(0)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Recent Activities'),
        if (submitted.isEmpty)
          const SizedBox(
            height: 220,
            child: EmptyState(
              illustration: EmptyStateArt.reports,
              title: 'Nothing filed yet this month',
              subtitle: 'Reports appear here as circles and pockets send them.',
            ),
          )
        else
          for (final r in submitted.take(6))
            ActivityRow(
              actor: r.submittedByName,
              description:
                  '${r.scopeName.isEmpty ? r.reportType : r.scopeName} Rudad '
                  'submitted',
              timestamp: _ago(r.submittedAt),
              onTap: () => context.push('${Routes.nazim}/rudad'),
            ),
      ],
    ).animate().fadeIn(delay: 200.ms, duration: 320.ms);
  }

  /// Relative for the first day, then a date. "3 days ago" stops being useful
  /// somewhere around the third day, and a date is what people quote to
  /// each other anyway.
  static String? _ago(DateTime? at) {
    if (at == null) return null;
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 2) return 'Yesterday';
    return DateFormat('d MMM').format(at);
  }
}
