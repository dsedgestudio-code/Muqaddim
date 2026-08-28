import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/org_member.dart';
import '../../providers/members_provider.dart';
import '../../providers/titles_provider.dart';
import '../../widgets/activity_row.dart';
import '../../widgets/section_header.dart';
import '../../widgets/streak_badge.dart';

/// One member, in full. Shared by every role that can see them.
///
/// ⚠️ THERE WAS NO MEMBER DETAIL SCREEN AT ALL. BUILD_07 and BUILD_09 both ask
/// for one — "Tap member → member detail (read-only: name, contact, streak,
/// attendance history, ceremonial titles)" — and the circle and pocket rosters
/// had no `onTap` on any row.
///
/// READ-ONLY, on purpose and for everyone. Editing a member happens where
/// adding one happens; a detail screen that can also mutate is how a roster
/// gets changed by someone who meant to look at it.
///
/// ⚠️ NECKI POINTS ARE NOT HERE AND MUST NOT BE (rule 21). Streak and rank are
/// public; the points behind them are private even from the person who earned
/// them. `OrgMember` does not carry the field, so this is enforced by the model
/// rather than by remembering.
///
/// [OrgMember.profileId] is null for pocket members with no app account
/// (rule 20). Every block below handles that rather than assuming an account.
class MemberDetailScreen extends ConsumerWidget {
  final OrgMember member;

  const MemberDetailScreen({required this.member, super.key});

  static Future<void> open(BuildContext context, OrgMember member) =>
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => MemberDetailScreen(member: member),
      ));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titles = ref.watch(memberTitlesProvider(member.id)).valueOrNull ??
        const [];
    final history =
        ref.watch(memberAttendanceProvider(member.id)).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppHeader(title: member.fullName),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          _Header(member: member),

          const SectionHeader(title: 'Contact'),
          _Field(
            icon: Icons.phone_outlined,
            label: 'Phone',
            value: member.phone,
            empty: 'Not on file',
          ),
          _Field(
            icon: Icons.home_outlined,
            label: 'Address',
            value: member.address,
            empty: 'Not on file',
          ),
          _Field(
            icon: Icons.badge_outlined,
            label: 'App account',
            value: member.hasAppAccount
                ? 'Yes — signs in to Muqaddim'
                : 'No — recorded by their In-Charge',
          ),
          _Field(
            icon: Icons.event_outlined,
            label: 'Joined',
            value: member.joinedDate == null
                ? null
                : DateFormat('d MMMM y').format(member.joinedDate!),
            empty: 'Unknown',
          ),

          const SectionHeader(title: 'Attendance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
            child: Row(
              children: [
                _Stat(label: 'Current streak', value: '${member.streak}'),
                _Stat(label: 'Longest', value: '${member.longestStreak}'),
                _Stat(
                  label: 'Last attended',
                  value: member.lastAttended == null
                      ? '—'
                      : DateFormat('d MMM').format(member.lastAttended!),
                ),
              ],
            ),
          ),

          if (titles.isNotEmpty) ...[
            const SectionHeader(title: 'Ceremonial titles'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              child: Wrap(
                spacing: spaceSmall,
                runSpacing: spaceSmall,
                children: [
                  for (final t in titles)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: spaceMedium, vertical: spaceSmall),
                      decoration: BoxDecoration(
                        color: colorAccent.withValues(
                            alpha: context.isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(radiusPill),
                        border: Border.all(
                            color: colorAccent.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        t.name,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: context.isDark ? colorWhite : colorPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

          SectionHeader(title: 'Recent programmes  ·  ${history.length}'),
          if (history.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: spaceScreen, vertical: spaceSmall),
              child: Text(
                'No attendance recorded yet.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary),
              ),
            )
          else
            for (final h in history)
              ActivityRow(
                actor: member.fullName,
                description: h.programName,
                timestamp: DateFormat('d MMM').format(h.heldOn),
              ),
        ],
      ),
    );
  }
}

/// Initials disc, name, rank, and where they sit.
class _Header extends StatelessWidget {
  final OrgMember member;

  const _Header({required this.member});

  @override
  Widget build(BuildContext context) {
    final disc = ActivityRow.colorFor(member.fullName);

    return Container(
      margin: const EdgeInsets.all(spaceScreen),
      padding: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
        boxShadow: shadowCard,
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: disc.withValues(alpha: context.isDark ? 0.26 : 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: disc.withValues(alpha: 0.32), width: 2),
            ),
            child: Text(
              ActivityRow.initialsOf(member.fullName),
              style: AppTextStyles.headlineLarge.copyWith(
                color: context.isDark ? colorWhite : disc,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: spaceStandard),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.fullName,
                  style: AppTextStyles.displayMedium
                      .copyWith(color: context.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${member.rankLabel}  ·  '
                  '${member.isPocketMember ? 'Pocket' : 'Circle'} member',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: context.textSecondary),
                ),
                if (!member.isActive) ...[
                  const SizedBox(height: spaceSmall),
                  Text('Inactive',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: colorRed)),
                ],
              ],
            ),
          ),
          if (member.streak > 0) StreakBadge(streak: member.streak),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final String empty;

  const _Field({
    required this.icon,
    required this.label,
    required this.value,
    this.empty = '—',
  });

  @override
  Widget build(BuildContext context) {
    final missing = value == null || value!.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceSmall),
      child: Row(
        children: [
          Icon(icon, size: 18, color: context.textSecondary),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Text(label,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary)),
          ),
          Text(
            missing ? empty : value!,
            style: AppTextStyles.bodyLarge.copyWith(
              color: missing ? context.textSecondary : context.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: spaceSmall),
          padding: const EdgeInsets.all(spaceMedium),
          decoration: BoxDecoration(
            color: context.insetSurface,
            borderRadius: BorderRadius.circular(radiusSmall + 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: AppTextStyles.headlineLarge
                      .copyWith(color: context.textPrimary)),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: context.textSecondary)),
            ],
          ),
        ),
      );
}
