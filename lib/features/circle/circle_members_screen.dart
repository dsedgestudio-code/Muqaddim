import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/icon_medallion.dart';
import '../../core/csv_export.dart';
import '../../core/search_query.dart';
import '../../models/org_member.dart';
import '../../providers/circle_ic_provider.dart';
import '../shared/member_detail_screen.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/streak_badge.dart';
import '../shared/role_shell.dart';
import 'circle_dashboard.dart';

/// This circle's members.
///
/// RLS scopes the rows — `om_select_circle_ic` limits them to
/// `circle_id = my_circle_id() AND member_type = 'circle'`. Another circle's
/// members cannot arrive, and pocket members are not shown here at all.
class CircleMembersScreen extends ConsumerStatefulWidget {
  const CircleMembersScreen({super.key});

  @override
  ConsumerState<CircleMembersScreen> createState() =>
      _CircleMembersScreenState();
}

class _CircleMembersScreenState extends ConsumerState<CircleMembersScreen> {
  SearchQuery _query = SearchQuery.empty;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final membersAsync = ref.watch(myCircleMembersProvider);
    final pendingCount =
        (ref.watch(circleJoinRequestsProvider).valueOrNull ?? const [])
            .where((r) => r.isPending)
            .length;

    return RoleShell(
      profile: profile,
      currentIndex: 1,
      onTabSelected: (i) => circleTab(context, i),
      appBar: AppHeader(
        title: 'Members',
        bottom: HeaderSearchField(
          hint: 'Search members',
          onChanged: (v) => setState(() => _query = SearchQuery(v)),
        ),
        bottomHeight: HeaderSearchField.height,
        actions: [
          CsvExportButton(
            hasData: (membersAsync.valueOrNull ?? const []).isNotEmpty,
            isLoading: _exporting,
            onExport: () => _export(membersAsync.valueOrNull ?? const []),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('${Routes.circle}/requests'),
        icon: const Icon(Icons.person_add_alt),
        label: Text(pendingCount > 0 ? 'Requests · $pendingCount' : 'Requests'),
        backgroundColor: pendingCount > 0 ? colorRed : null,
      ),
      body: Column(
        children: [
          Expanded(
            child: membersAsync.when(
              loading: () => const ShimmerList(),
              error: (e, _) => ErrorState.fromError(
                  e, () => ref.invalidate(myCircleMembersProvider)),
              data: (members) {
                final rows = members
                    .where((m) => _query.matches([m.fullName], phone: m.phone))
                    .toList();

                if (rows.isEmpty) {
                  return EmptyState(
                    illustration: EmptyStateArt.members,
                    title: members.isEmpty
                        ? 'No members yet'
                        : 'Nobody matches "$_query"',
                    subtitle: members.isEmpty
                        ? 'Approve a join request to add your first member.'
                        : 'Try a different search.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final m = rows[i];
                    final joined = m.joinedDate;
                    // BUILD_07: "Tap member → member detail". The roster had
                    // no onTap at all, so a member's streak, contact and
                    // attendance history were unreachable from this list.
                    return AppCard(
                      title: m.fullName,
                      onTap: () => MemberDetailScreen.open(context, m),
                      subtitle: [
                        if (m.phone != null && m.phone!.isNotEmpty) m.phone!,
                        if (joined != null)
                          'Joined ${joined.day}/${joined.month}/${joined.year}',
                      ].join('  ·  '),
                      leading: IconMedallion.initial(m.fullName),
                      trailing: StreakBadge(streak: m.streak),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _export(List<OrgMember> members) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('circle-members'),
        shareText: 'Circle members',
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
