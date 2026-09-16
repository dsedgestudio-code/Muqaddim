import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../core/paged.dart';
import '../../core/supabase_service.dart';
import '../../models/org_member.dart';
import '../../providers/bazm_provider.dart';
import '../../providers/circles_provider.dart';
import '../../providers/members_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../providers/promotions_provider.dart';
import '../../providers/titles_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/wall_post_card.dart';
import '../shared/program_period_screen.dart';
import '../shared/rename_pocket.dart';

/// One pocket, with everything the Bazm In-Charge manages for it.
///
/// The wall tab is READ-ONLY. `wall_insert` lets a Bazm In-Charge post to a
/// pocket wall, but BUILD_08 says they read it and do not post — the wall
/// belongs to the pocket's own people. That is a product decision the UI keeps,
/// so no compose button appears here.
class BazmPocketDetail extends ConsumerWidget {
  final String pocketId;

  const BazmPocketDetail({required this.pocketId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // One row, asked for as one row — see `pocketById`. This scanned the whole
    // org's pocket list for a primary key.
    final pocket = ref.watch(pocketByIdProvider(pocketId)).valueOrNull;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppHeader(
          title: pocket?.name ?? 'Pocket',
          actions: [
            // `pockets_update_bazm_nazim` grants the Bazm In-Charge UPDATE on
            // every pocket, which is rule 18 in the database. Creating and
            // deleting stay with the Nazim.
            if (pocket != null)
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Rename pocket',
                onPressed: () => renamePocket(context, ref, pocket),
              ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Members'),
              Tab(text: 'Programs'),
              Tab(text: 'Wall'),
              Tab(text: 'Expenses'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () =>
              context.push('${Routes.bazm}/members/add?pocket=$pocketId'),
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Add Member'),
        ),
        body: TabBarView(
          children: [
            _MembersTab(pocketId: pocketId),
            _ProgramsTab(pocketId: pocketId),
            _WallTab(pocketId: pocketId),
            _ExpensesTab(pocketId: pocketId),
          ],
        ),
      ),
    );
  }
}

class _MembersTab extends ConsumerWidget {
  final String pocketId;
  const _MembersTab({required this.pocketId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(myPocketMembersProvider(pocketId));

    return membersAsync.when(
      loading: () => const ShimmerList(),
      error: (e, _) => ErrorState.fromError(
          e, () => ref.invalidate(myPocketMembersProvider(pocketId))),
      data: (members) {
        if (members.isEmpty) {
          return const EmptyState(
            illustration: EmptyStateArt.members,
            title: 'No members yet',
            subtitle: 'Add them directly — pockets have no join requests.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
          itemCount: members.length,
          itemBuilder: (_, i) {
            final m = members[i];
            return AppCard(
              title: m.fullName,
              subtitle: [
                if (m.phone != null && m.phone!.isNotEmpty) m.phone!,
                // Stated plainly: an account-less member is the normal case.
                m.hasAppAccount ? 'Has app account' : 'No app account',
              ].join('  ·  '),
              // `inactive` carries what the two background colours used to:
              // a dormant `org_member` with no login reads quieter than one
              // who can actually open the app.
              leading: IconMedallion.initial(m.fullName,
                  inactive: !m.hasAppAccount),
              trailing: StreakBadge(streak: m.streak),
              onTap: () => _memberActions(context, ref, m, pocketId),
            );
          },
        );
      },
    );
  }
}

/// What the Bazm In-Charge may do to one pocket member.
///
/// Both entries are BUILD_08 responsibilities: ceremonial titles for their own
/// members, and proposing a move into a circle. Neither is a privilege change —
/// titles are display only, and the promotion is a request that someone else
/// decides.
Future<void> _memberActions(
  BuildContext context,
  WidgetRef ref,
  OrgMember member,
  String pocketId,
) {
  return showModalBottomSheet<void>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceLarge, spaceScreen, spaceSmall),
            child: Text(member.fullName, style: AppTextStyles.headlineLarge),
          ),
          ListTile(
            leading: Icon(Icons.workspace_premium_outlined,
                color: context.accent),
            title: const Text('Ceremonial titles'),
            subtitle: const Text('Display only — carries no authority.'),
            onTap: () {
              Navigator.of(ctx).pop();
              _titlesSheet(context, member);
            },
          ),
          ListTile(
            leading: Icon(Icons.swap_horiz, color: context.accent),
            title: const Text('Move to another pocket'),
            subtitle: const Text('Takes effect immediately.'),
            onTap: () {
              Navigator.of(ctx).pop();
              _reassignPocket(context, ref, member, pocketId);
            },
          ),
          ListTile(
            leading: Icon(Icons.north_east, color: context.accent),
            title: const Text('Propose a move to a circle'),
            subtitle: const Text('The Circle In-Charge accepts or declines.'),
            onTap: () {
              Navigator.of(ctx).pop();
              _proposePromotion(context, ref, member, pocketId);
            },
          ),
          const SizedBox(height: spaceSmall),
        ],
      ),
    ),
  );
}

/// Toggle titles on and off.
///
/// The list rebuilds from the providers rather than from local state, so a
/// write the database rejects is never reflected in the UI as if it succeeded.
Future<void> _titlesSheet(BuildContext context, OrgMember member) {
  final messenger = ScaffoldMessenger.of(context);

  return showModalBottomSheet<void>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    builder: (_) => SafeArea(
      child: Consumer(
        builder: (ctx, ref, __) {
          final allAsync = ref.watch(ceremonialTitlesProvider);
          final held =
              ref.watch(memberTitlesProvider(member.id)).valueOrNull ?? const [];

          return allAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(spaceXL),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => Padding(
              padding: const EdgeInsets.all(spaceLarge),
              child: Text('Titles could not load.',
                  style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
            ),
            data: (titles) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceLarge, spaceScreen, spaceSmall),
                  child: Text('Titles  ·  ${member.fullName}',
                      style: AppTextStyles.headlineLarge),
                ),
                if (titles.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        spaceScreen, 0, spaceScreen, spaceLarge),
                    child: Text(
                      'No titles have been defined yet. The Nazim creates them.',
                      style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                    ),
                  )
                else
                  for (final t in titles)
                    CheckboxListTile(
                      value: held.any((h) => h.id == t.id),
                      title: Text(t.name),
                      subtitle: t.description == null
                          ? null
                          : Text(t.description!,
                              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                      onChanged: (on) async {
                        final actions = ref.read(titleActionsProvider.notifier);
                        try {
                          if (on ?? false) {
                            await actions.assign(
                                titleId: t.id, orgMemberId: member.id);
                          } else {
                            await actions.remove(
                                titleId: t.id, orgMemberId: member.id);
                          }
                        } catch (e) {
                          messenger.showSnackBar(SnackBar(
                            content: Text(
                              e.toString().contains('row-level security')
                                  ? 'You can only title your own members.'
                                  : 'That title did not save.',
                            ),
                            backgroundColor: colorRed,
                          ));
                        }
                      },
                    ),
                const SizedBox(height: spaceSmall),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Move a member from one pocket to another.
///
/// BUILD_08's "assign members to specific pockets". Unlike the circle
/// promotion below this needs nobody's agreement — Bazm authority spans every
/// pocket, so both ends of the move are already theirs (rule 18).
Future<void> _reassignPocket(
  BuildContext context,
  WidgetRef ref,
  OrgMember member,
  String pocketId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final elsewhere = (ref.read(pocketsNotifierProvider).valueOrNull ?? const [])
      .where((p) => p.id != (member.pocketId ?? pocketId))
      .toList();

  if (elsewhere.isEmpty) {
    messenger.showSnackBar(const SnackBar(
      content: Text('There is no other pocket to move them to.'),
    ));
    return;
  }

  final toPocketId = await showModalBottomSheet<String>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceLarge, spaceScreen, spaceSmall),
            child: Text('Move ${member.fullName} to',
                style: AppTextStyles.headlineLarge),
          ),
          for (final p in elsewhere)
            ListTile(
              leading: Icon(Icons.location_city, color: context.accent),
              title: Text(p.name),
              subtitle: Text(p.circleName),
              onTap: () => Navigator.of(ctx).pop(p.id),
            ),
          const SizedBox(height: spaceSmall),
        ],
      ),
    ),
  );

  if (toPocketId == null) return;

  try {
    await ref.read(bazmNotifierProvider.notifier).reassignMemberToPocket(
          memberId: member.id,
          toPocketId: toPocketId,
        );
    // The member leaves this screen's list, which reads its own family
    // provider rather than the notifier the write invalidates.
    ref.invalidate(myPocketMembersProvider(pocketId));
    messenger.showSnackBar(SnackBar(
      content: Text('${member.fullName} moved.'),
    ));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(
      content: Text('Could not move them.'),
      backgroundColor: colorRed,
    ));
  }
}

/// Ask a circle to take this member.
///
/// Writes a request row and stops there — the Bazm In-Charge has no authority
/// to place anyone in a circle (rule 17), so the member is untouched until the
/// Circle In-Charge accepts.
Future<void> _proposePromotion(
  BuildContext context,
  WidgetRef ref,
  OrgMember member,
  String pocketId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final circles = ref.read(circlesNotifierProvider).valueOrNull ?? const [];

  if (circles.isEmpty) {
    messenger.showSnackBar(const SnackBar(
      content: Text('There are no circles to move them into yet.'),
    ));
    return;
  }

  // Nothing at the database level stops a second pending request for the same
  // member, and two identical cards on the Circle In-Charge's screen is a
  // support call. One read is cheaper than a constraint migration.
  final pending = ref.read(promotionRequestsProvider).valueOrNull ?? const [];
  if (pending.any((r) => r.orgMemberId == member.id)) {
    messenger.showSnackBar(SnackBar(
      content: Text('${member.fullName} is already waiting on a circle.'),
    ));
    return;
  }

  final circleId = await showModalBottomSheet<String>(
    context: context,
    // Above the floating nav capsule — see rootnav note in CHANGELOG.
    useRootNavigator: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                spaceScreen, spaceLarge, spaceScreen, spaceSmall),
            child: Text('Move ${member.fullName} to',
                style: AppTextStyles.headlineLarge),
          ),
          for (final c in circles)
            ListTile(
              leading: Icon(Icons.groups, color: context.accent),
              title: Text(c.name),
              onTap: () => Navigator.of(ctx).pop(c.id),
            ),
          const SizedBox(height: spaceSmall),
        ],
      ),
    ),
  );

  if (circleId == null) return;

  try {
    await ref.read(promotionActionsProvider.notifier).propose(
          orgMemberId: member.id,
          fromPocketId: member.pocketId ?? pocketId,
          toCircleId: circleId,
        );
    messenger.showSnackBar(SnackBar(
      content: Text('Proposed. ${member.fullName} moves once the Circle '
          'In-Charge accepts.'),
    ));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(
      content: Text('Could not propose that move.'),
      backgroundColor: colorRed,
    ));
  }
}

/// This pocket's programmes, a month at a time.
///
/// ⚠️ THIS LOADED THE POCKET'S ENTIRE HISTORY into one scrolling list — the
/// pattern `paged.dart` calls a correctness bug, since `programs` is a ledger
/// PostgREST truncates at 1000 rows without saying so. It was also the worse
/// reading experience: a pocket two years in is a wall of undifferentiated
/// cards, and "what did we do last Ramadan" means scrolling for it.
///
/// The tab IS the browser now — no push, no second header over the tab bar.
class _ProgramsTab extends StatelessWidget {
  final String pocketId;
  const _ProgramsTab({required this.pocketId});

  @override
  Widget build(BuildContext context) =>
      ProgramPeriodView(pocketId: pocketId);
}

/// Read-only view of the pocket's wall.
class _WallTab extends ConsumerWidget {
  final String pocketId;
  const _WallTab({required this.pocketId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallAsync = ref.watch(pocketWallProvider(pocketId));

    return wallAsync.when(
      loading: () => const ShimmerList(itemHeight: 120),
      error: (e, _) => ErrorState.fromError(
          e, () => ref.invalidate(pocketWallProvider(pocketId))),
      data: (posts) {
        if (posts.isEmpty) {
          return const EmptyState(
            illustration: EmptyStateArt.wall,
            title: 'Nothing posted',
            subtitle: 'This wall belongs to the pocket — you can read it here.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
          itemCount: posts.length,
          itemBuilder: (_, i) => WallPostCard(
            post: WallPost.fromJson(posts[i]),
            // Read-only here. The Bazm In-Charge CAN moderate a pocket wall —
            // `wall_delete_scoped` allows it — but this screen is a
            // read-through into one pocket rather than that pocket's own
            // wall, and moderating from a detail pane is a different job.
          ),
        );
      },
    );
  }
}

class _ExpensesTab extends ConsumerWidget {
  final String pocketId;
  const _ExpensesTab({required this.pocketId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = (ref.watch(pendingPocketExpensesProvider).valueOrNull ??
            const [])
        .where((e) => e.pocketId == pocketId)
        .toList();

    if (pending.isEmpty) {
      return const EmptyState(
        illustration: EmptyStateArt.donations,
        title: 'Nothing awaiting review',
        subtitle: 'Expenses appear here until you send them to Finance.',
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
      children: [
        for (final e in pending)
          AppCard(
            title: e.description,
            subtitle:
                '${e.expenseDate.day}/${e.expenseDate.month}  ·  by ${e.loggedByName}',
            trailingText: e.amount.toStringAsFixed(0),
            isAlert: true,
            onTap: () => context.go('${Routes.bazm}/expenses'),
          ),
      ],
    );
  }
}

/// Posts on one pocket's wall.
///
/// ⚠️ THIS TAB WAS BROKEN, AND NOTHING SAID SO.
///
/// The embed was a bare `profiles(...)`, which is the query shape `99u` made
/// ambiguous: `wall_post_responses` holds a foreign key to BOTH `wall_posts`
/// and `profiles`, and its primary key is exactly those two columns, so
/// PostgREST reads it as a many-to-many bridge and refuses the whole request
/// with `PGRST201` rather than guessing which path was meant.
///
/// Every other wall query in the app was hinted when that bug was found. This
/// one was missed because it lives in a screen file instead of
/// `wall_provider.dart`, so a search of the provider turned it up empty — and
/// the Bazm In-Charge's wall tab has been showing "That did not load" ever
/// since, for a reason nothing on screen could explain.
///
/// `test/providers/embed_ambiguity_test.dart` now fails on any unhinted embed
/// that PostgREST could read two ways, wherever it is written.
final pocketWallProvider = FutureProvider.family<
    List<Map<String, dynamic>>, String>((ref, pocketId) async {
  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), programs(name, held_on)')
      .eq('wall_type', 'pocket')
      .eq('pocket_id', pocketId)
      .order('created_at', ascending: false)
      // Ledger, not roster — bounded so it cannot silently truncate at 1000,
      // matching every other wall query.
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
});
