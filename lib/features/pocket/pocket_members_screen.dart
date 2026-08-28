import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../core/csv_export.dart';
import '../../models/org_member.dart';
import '../../providers/pocket_ic_provider.dart';
import '../shared/member_detail_screen.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../shared/role_shell.dart';
import 'pocket_dashboard.dart';

/// This pocket's roster.
///
/// Most rows have NO app account, and that is the normal case rather than a
/// gap to be filled (CLAUDE.md rule 20) — `profile_id` is null for anyone the
/// In-Charge added by hand. Nothing on this screen assumes a login exists.
class PocketMembersScreen extends ConsumerStatefulWidget {
  const PocketMembersScreen({super.key});

  @override
  ConsumerState<PocketMembersScreen> createState() =>
      _PocketMembersScreenState();
}

class _PocketMembersScreenState extends ConsumerState<PocketMembersScreen> {
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final membersAsync = ref.watch(myPocketMemberListProvider);
    final members = membersAsync.valueOrNull ?? const <OrgMember>[];

    return RoleShell(
      profile: profile,
      currentIndex: 1,
      onTabSelected: (i) => pocketTab(context, i),
      appBar: AppHeader(
        title: 'Members',
        actions: [
          CsvExportButton(
            hasData: members.isNotEmpty,
            isLoading: _exporting,
            onExport: () => _export(members),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Reuses the Bazm In-Charge's form. `om_insert_scoped` scopes the write
        // for both: a Pocket In-Charge may only insert into `my_pocket_id()`,
        // so the shared screen cannot become a way into someone else's pocket.
        onPressed: () => context.go(
            '${Routes.pocket}/members/add?pocket=${profile.pocketId ?? ''}'),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add Member'),
      ),
      body: membersAsync.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(myPocketMemberListProvider)),
        data: (members) {
          if (members.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'No members yet',
              subtitle:
                  'Add them directly — pockets have no join requests. Most '
                  'members never need an app account.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
            itemCount: members.length,
            itemBuilder: (_, i) {
              final m = members[i];
                // BUILD_09: "Tap → member detail". The roster had no onTap at
                // all, so a member's streak, contact and attendance history
                // were unreachable from the list that shows them.
              return AppCard(
                title: m.fullName,
                onTap: () => MemberDetailScreen.open(context, m),
                subtitle: [
                  if (m.phone?.isNotEmpty == true) m.phone!,
                  _lastSeen(m),
                ].join('  ·  '),
                leading: IconMedallion.initial(m.fullName),
                trailing: StreakBadge(streak: m.streak),
              );
            },
          );
        },
      ),
    );
  }

  static String _lastSeen(OrgMember m) {
    final d = m.lastAttended;
    if (d == null) return 'Never attended';
    return 'Last attended ${d.day}/${d.month}/${d.year}';
  }

  Future<void> _export(List<OrgMember> members) async {
    setState(() => _exporting = true);
    try {
      final pocket = ref.read(myPocketProvider).valueOrNull;

      await exportCsv(
        fileName: csvFileName('pocket-members'),
        shareText: pocket == null ? null : '${pocket.name} — members',
        rows: orgMemberCsvRows(members),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build the export.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}
