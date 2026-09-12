import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/org_member.dart';
import '../../models/profile.dart';
import '../../providers/members_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/member_detail_screen.dart';

/// One Rufqa, as the Nazim sees them — everything about the person, and the
/// decisions the Nazim can take about them.
///
/// ── WHY THIS EXISTS ───────────────────────────────────────────────────────
///
/// Tapping a Rufqa used to open an actions sheet and nothing else: assign,
/// edit, clear, demote. No attendance, no streak, no titles, no programmes —
/// the Nazim was asked to decide somebody's responsibility with none of the
/// evidence on screen.
///
/// `MemberDetailScreen` has carried exactly that evidence all along, and the
/// Circle In-Charge's roster already drills into it. This list never did,
/// because it holds `Profile` objects while that screen takes an `OrgMember`
/// — a lookup nobody had written. `orgMemberForProfile` is that lookup.
///
/// ⚠️ A RUFQA MAY HAVE NO ROSTER ROW, AND THAT IS NOT AN ERROR.
///
/// Promotion writes to `profiles`; it does not put anybody on a roster. So a
/// Rufqa can hold a real responsibility and have no `org_members` row —
/// nothing to show for attendance, streak or titles because none of it
/// exists. This says so plainly instead of rendering an empty person, which
/// would read as data that failed to load.
class RoofkaDetailScreen extends ConsumerWidget {
  final Profile profile;

  /// "Circle jama · Circle In-Charge" — computed by the list, which already
  /// resolves scope names, rather than looked up a second time here.
  final String scopeLabel;
  final String dutyLabel;

  /// The actions sheet the list used to open. Passed in so this screen does
  /// not duplicate role-assignment logic that belongs with the list's own
  /// providers — one implementation, reached from one more place.
  final VoidCallback onActions;

  const RoofkaDetailScreen({
    required this.profile,
    required this.scopeLabel,
    required this.dutyLabel,
    required this.onActions,
    super.key,
  });

  static Future<void> open(
    BuildContext context, {
    required Profile profile,
    required String scopeLabel,
    required String dutyLabel,
    required VoidCallback onActions,
  }) =>
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RoofkaDetailScreen(
          profile: profile,
          scopeLabel: scopeLabel,
          dutyLabel: dutyLabel,
          onActions: onActions,
        ),
      ));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orgMemberForProfileProvider(profile.id));

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: profile.fullName,
        subtitle: '$scopeLabel  ·  $dutyLabel',
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_rounded),
            tooltip: 'Actions',
            onPressed: onActions,
          ),
        ],
      ),
      body: async.when(
        loading: () => const ShimmerList(itemHeight: 88),
        error: (e, _) => ErrorState.fromError(
            e, () => ref.invalidate(orgMemberForProfileProvider(profile.id))),
        data: (member) => member == null
            ? _NoRosterRow(profile: profile)
            : _RosterBody(member: member),
      ),
    );
  }
}

/// The person is a Rufqa but is on no roster.
///
/// Worded as a fact about the record rather than a failure, because it is one:
/// promotion does not place anybody, and plenty of Rufqa legitimately hold a
/// responsibility without being a circle's member.
class _NoRosterRow extends StatelessWidget {
  final Profile profile;
  const _NoRosterRow({required this.profile});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: spaceXL),
      children: [
        const SectionHeader(title: 'Contact'),
        AppCard(
          title: profile.phone?.isNotEmpty == true
              ? profile.phone!
              : 'No phone on file',
          subtitle: profile.phone?.isNotEmpty == true ? 'Phone' : null,
          leading: const Icon(Icons.phone_outlined, color: colorPrimary),
        ),
        const SectionHeader(title: 'Attendance'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
          child: Text(
            'Not on any roster, so there is no attendance record to show. '
            'Promotion makes somebody a Rufqa; it does not add them to a '
            'circle or pocket. Their In-Charge can add them.',
            style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// Everything the shared member screen already knows how to show.
///
/// Reused rather than rebuilt: attendance, streak, titles and recent
/// programmes are the same facts about the same person whoever is looking, and
/// a second implementation is a second place for them to drift.
class _RosterBody extends StatelessWidget {
  final OrgMember member;
  const _RosterBody({required this.member});

  @override
  Widget build(BuildContext context) => MemberDetailBody(member: member);
}
