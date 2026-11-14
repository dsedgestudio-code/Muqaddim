import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../models/pocket.dart';
import '../../models/profile.dart';
import '../../models/program.dart';
import '../../providers/members_provider.dart';
import '../../providers/nazim_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/assign_incharge_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../models/budget.dart';
import '../../widgets/budget_section.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../shared/program_period_screen.dart';
import '../shared/rename_pocket.dart';

/// One pocket, as the Nazim sees it — full visibility.
///
/// Pocket members are `org_members`, not profiles: many have NO app account at
/// all, and that is the normal case rather than an error (CLAUDE.md rule 20).
/// So this screen never assumes a login exists — it shows who has one and who
/// does not, and neither state is treated as a problem.
///
/// Note the contrast with the circle drill-down: there is no "Promote to
/// Rufqa" here. Promotion applies to profiles, and a pocket member without an
/// account has nothing to promote. Moving someone from a pocket into a circle
/// is the Bazm In-Charge's pocket-to-circle request, which a Circle In-Charge
/// must accept.
class PocketDetailScreen extends ConsumerWidget {
  final String pocketId;

  const PocketDetailScreen({required this.pocketId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ⚠️ WAS TWO WHOLE LISTS CONCATENATED AND SCANNED FOR ONE PRIMARY KEY.
    //
    // Retired pockets are filtered out of the main list, and this screen is
    // where Restore lives — so looking only there would make a retirement
    // permanent. The old fix was to download the ARCHIVED list as well and
    // search both. `pocketById` needs neither: it does not filter on
    // `is_active`, so an active and a retired pocket resolve the same way,
    // from one indexed row.
    final pocket = ref.watch(pocketByIdProvider(pocketId)).valueOrNull;

    final membersAsync = ref.watch(myPocketMembersProvider(pocketId));

    // ⚠️ ONE YEAR, not every programme this pocket ever held.
    //
    // This read `pocketProgramsProvider` — the pocket's whole history, with a
    // profiles join — and kept the current month out of it, throwing away
    // everything else. `programs` is a ledger and PostgREST truncates it at
    // 1000 rows in silence, so the discarded majority was not merely wasted:
    // it was the mechanism by which this screen would eventually have started
    // dropping real months without an error.
    final now = DateTime.now();
    final programs = ref
            .watch(programsInYearProvider(year: now.year, pocketId: pocketId))
            .valueOrNull ??
        const <Program>[];

    final thisMonth =
        programs.where((p) => p.heldOn.month == now.month).toList();

    // The In-Charge is a profile whose pocket_id points here.
    // One row, asked for as one row. This read `allProfiles` — every profile in
    // the organisation — and scanned it in Dart for the single person whose
    // pocket matched.
    final incharge = ref.watch(pocketInchargeProvider(pocketId)).valueOrNull;

    return Scaffold(
      appBar: AppHeader(
        title: pocket?.name ?? 'Pocket',
        actions: [
          // Retiring is Nazim's alone. The Bazm In-Charge's own detail screen
          // offers rename and nothing more — `set_pocket_active()` checks
          // is_nazim(), and 99b §2 makes the column unwritable either way.
          if (pocket != null)
            PopupMenuButton<String>(
              icon: Icon(Icons.menu_rounded, color: context.onHeader),
              onSelected: (choice) => switch (choice) {
                'rename' => renamePocket(context, ref, pocket),
                _ => _setActive(context, ref, pocket),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(
                  value: 'active',
                  child: Text(pocket.isActive ? 'Retire pocket' : 'Restore pocket'),
                ),
              ],
            ),
        ],
        bottom: pocket == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(20),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: spaceSmall),
                  child: Text(pocket.circleName, style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                ),
              ),
      ),
      body: membersAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(myPocketMembersProvider(pocketId))),
        data: (members) {
          final withAccount = members.where((m) => m.hasAppAccount).length;

          return ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              SectionHeader(
                title: 'Pocket In-Charge',
                actionLabel: incharge == null ? 'Assign' : 'Change',
                onAction: () => showAssignInchargeSheet(
                  context,
                  scope: AssignableScope.pocket,
                  pocketId: pocketId,
                  scopeName: pocket?.name ?? 'Pocket',
                  currentHolder: incharge,
                ),
              ),
              if (incharge == null)
                AppCard(
                  title: 'No In-Charge assigned',
                  subtitle: 'Tap to assign a Rufqa to run this pocket.',
                  isAlert: true,
                  onTap: () => showAssignInchargeSheet(
                    context,
                    scope: AssignableScope.pocket,
                    pocketId: pocketId,
                    scopeName: pocket?.name ?? 'Pocket',
                  ),
                )
              else
                AppCard(
                  title: incharge.fullName,
                  subtitle: '${_duty(incharge)} · Tap to reassign',
                  leading:
                      Icon(Icons.shield_outlined, color: context.accent),
                  onTap: () => showAssignInchargeSheet(
                    context,
                    scope: AssignableScope.pocket,
                    pocketId: pocketId,
                    scopeName: pocket?.name ?? 'Pocket',
                    currentHolder: incharge,
                  ),
                ),

              BudgetSection(
                scope: BudgetScope.pocket,
                scopeId: pocketId,
                scopeName: 'this pocket',
              ),

              SectionHeader(title: 'Members  ·  ${members.length}'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                child: Text(
                  members.isEmpty
                      ? 'Members are added directly by the Bazm or Pocket '
                          'In-Charge — pockets have no join-request flow.'
                      : '$withAccount of ${members.length} have an app account. '
                          'The rest are tracked without one.',
                  style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                ),
              ),
              const SizedBox(height: spaceSmall),

              if (members.isEmpty)
                const EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'No members yet',
                  subtitle: 'The Bazm In-Charge adds members to this pocket.',
                )
              else
                for (final m in members)
                  AppCard(
                    title: m.fullName,
                    subtitle: [
                      if (m.phone != null && m.phone!.isNotEmpty) m.phone!,
                      // Stated plainly — an account-less member is normal here.
                      m.hasAppAccount ? 'Has app account' : 'No app account',
                    ].join('  ·  '),
                    leading: IconMedallion.initial(m.fullName,
                        inactive: !m.hasAppAccount),
                    trailing: StreakBadge(streak: m.streak),
                  ),

              // "See all" opens the browser, which is the only way back to any
              // month but this one. Without it this section was a dead end
              // that had nonetheless paid to download every programme the
              // pocket ever held.
              SectionHeader(
                title: 'Programs this month  ·  ${thisMonth.length}',
                actionLabel: 'See all',
                onAction: () => ProgramPeriodScreen.open(
                  context,
                  pocketId: pocketId,
                  scopeName: pocket?.name ?? 'Pocket',
                ),
              ),
              if (thisMonth.isEmpty)
                const EmptyState(
                  illustration: EmptyStateArt.programs,
                  title: 'Nothing logged this month',
                  subtitle: 'The Pocket In-Charge logs programs as they happen.',
                )
              else
                for (final p in thisMonth)
                  AppCard(
                    title: p.name,
                    subtitle:
                        '${p.heldOn.day}/${p.heldOn.month}  ·  logged by ${p.loggedByName}',
                    trailingText: '${p.attendance}',
                  ),
            ],
          );
        },
      ),
    );
  }

  /// Retire the pocket, or bring it back. Nazim only.
  ///
  /// Nothing is removed. The members stay, their attendance stays, and so do
  /// the streaks computed from it — a hard DELETE would cascade into
  /// `org_members` and destroy all three. The pocket just leaves the lists and
  /// stops being selectable in the add-member form.
  Future<void> _setActive(
      BuildContext context, WidgetRef ref, Pocket pocket) async {
    final retiring = pocket.isActive;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(retiring
            ? 'Retire ${pocket.name}?'
            : 'Restore ${pocket.name}?'),
        content: Text(
          retiring
              ? 'It leaves every list and can no longer be picked when adding a '
                  'member. Its ${pocket.memberCount} '
                  '${pocket.memberCount == 1 ? "member" : "members"}, their '
                  'attendance and their streaks are all kept. You can restore '
                  'it at any time.'
              : 'It reappears in the pocket lists and in the add-member picker.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: retiring
                ? FilledButton.styleFrom(backgroundColor: colorRed)
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(retiring ? 'Retire' : 'Restore'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ref
          .read(pocketsNotifierProvider.notifier)
          .setActive(pocket.id, !retiring);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(retiring
            ? '${pocket.name} retired. Restore it from the Bazm list.'
            : '${pocket.name} is active again.'),
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().contains('Only the Nazim')
            ? 'Only the Nazim can retire a pocket.'
            : 'Could not update the pocket.'),
        backgroundColor: colorRed,
      ));
    }
  }

  static String _duty(Profile p) {
    final parts = [
      if (p.isPocketIncharge) 'Pocket In-Charge',
      if (p.isBazmIncharge) 'Bazm In-Charge',
      if (p.isFinanceRoofka) 'Finance',
      if (p.isLibraryRoofka) 'Library',
    ];
    return parts.isEmpty ? 'Rufqa' : parts.join(' · ');
  }
}
