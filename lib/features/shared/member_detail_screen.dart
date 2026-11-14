import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../widgets/confirm.dart';
import 'transfer_member.dart';
import '../../models/org_member.dart';
import '../../core/app_feedback.dart';
import '../../providers/auth_provider.dart';
import '../../providers/members_provider.dart';
import '../../providers/titles_provider.dart';
import '../../widgets/activity_row.dart';
import '../../widgets/section_header.dart';
import '../../providers/leaderboard_provider.dart';
import '../../widgets/medal_badge.dart';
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
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppHeader(
          title: member.fullName,
          actions: [_MemberActions(member: member)],
        ),
        body: MemberDetailBody(member: member),
      );
}

/// What the In-Charge holding this person can do about them.
///
/// ── ⚠️ IT APPEARS ONLY FOR THE IN-CHARGE WHO ACTUALLY HOLDS THEM ──────────
/// The same rule `request_member_transfer` enforces: not "is an In-Charge",
/// but the In-Charge OF THE CIRCLE OR POCKET THIS PERSON IS IN. Rendering it
/// for anybody else would be a button the database answers with 42501 — the
/// dead-affordance defect this project keeps finding, and the owner has
/// already had one useless menu icon deleted for exactly that.
///
/// ⚠️ AND NOT FOR SOMEBODY WITHOUT AN ACCOUNT. `OrgMember.profileId` is null
/// for a pocket member typed in by hand, and a transfer moves a PROFILE — so
/// there is nothing for the function to move. They keep the screen; they do
/// not get an action that cannot work.
class _MemberActions extends ConsumerWidget {
  final OrgMember member;

  const _MemberActions({required this.member});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    if (me == null || member.profileId == null) return const SizedBox.shrink();

    final isPocket = member.isPocketMember;
    final mayMove = isPocket
        ? (me.isPocketIncharge && me.pocketId != null &&
            me.pocketId == member.pocketId)
        : (me.isCircleIncharge && me.circleId != null &&
            me.circleId == member.circleId);
    if (!mayMove) return const SizedBox.shrink();

    return PopupMenuButton<int>(
      // Three lines, never three dots — the owner's standing preference.
      icon: const Icon(Icons.menu_rounded),
      tooltip: 'Actions',
      onSelected: (_) => sendMemberElsewhere(
        context,
        ref,
        profileId: member.profileId!,
        personName: member.fullName,
        isPocket: isPocket,
        currentScopeId: isPocket ? member.pocketId : member.circleId,
        // ⚠️ FALSE, SO THIS PROPOSES RATHER THAN MOVES. The In-Charge asks and
        // the receiving one agrees; only the Nazim moves somebody outright.
        asNazim: false,
      ),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 0,
          child: Text(isPocket
              ? 'Send to another pocket'
              : 'Send to another circle'),
        ),
      ],
    );
  }
}

/// The body of [MemberDetailScreen], without its Scaffold.
///
/// Split out so the Nazim's Rufqa detail can show the same facts under its
/// own app bar — which carries the person's scope and the actions menu — and
/// not a second copy of attendance, streak, titles and programmes. The same
/// facts about the same person rendered twice is two places for them to drift.
class MemberDetailBody extends ConsumerWidget {
  final OrgMember member;

  const MemberDetailBody({required this.member, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titles = ref.watch(memberTitlesProvider(member.id)).valueOrNull ??
        const [];
    final history =
        ref.watch(memberAttendanceProvider(member.id)).valueOrNull ?? const [];

    final me = ref.watch(currentProfileProvider).valueOrNull;
    // Who may change a rank is the same rule as who may manage the roster:
    // pocket ranks belong to the Bazm and Pocket In-Charges, circle ranks to
    // the Circle In-Charge. `om_update_scoped` enforces it; this only decides
    // whether to draw the control.
    final canSetRank = me != null &&
        (member.isPocketMember
            ? me.canManagePocketMembers
            : me.canManageCircleMembers);

    return ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          _Header(member: member),

          // ⚠️ THERE WAS NO WAY TO CHANGE A RANK AT ALL. BUILD_18 item 2.
          //
          // `org_members.rank` was written in exactly one place in the app —
          // `add_pocket_member_screen`, at creation — and nowhere after. So a
          // member could never become Shaheen, and the Rudad counts Shaheen
          // separately, which makes it a reporting gap rather than a cosmetic
          // one.
          //
          // `set_member_rank` is NOT this. That RPC moves `profiles.role`
          // between roofka and member — a different axis entirely, about
          // whether somebody appears in the Nazim's list. This is the Jamiat
          // rank the Rudad counts by.
          if (canSetRank) _RankPicker(member: member),

          const SectionHeader(title: 'Contact'),
          _Field(
            icon: Icons.phone_outlined,
            label: 'Phone',
            value: member.phone,
            empty: 'Not on file',
          ),
          if (member.phone != null && member.phone!.trim().isNotEmpty)
            _ContactActionsBar(
              phone: member.phone!,
              memberName: member.fullName,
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
            // ⚠️ ONLY FOR SOMEBODY WITH AN ACCOUNT. `member_medals.profile_id`
          // references `profiles`, and a pocket member added by hand has no
          // profile at all (rule 20) — so there is nothing to look up rather
          // than nothing to show.
          if (member.profileId != null)
            Consumer(builder: (context, ref, _) {
              final medals = ref
                      .watch(memberMedalCountsProvider(member.profileId!))
                      .valueOrNull ??
                  const <({int medal, int count})>[];
              // Absent, not empty: most members hold none, and a "Medals"
              // heading over blank space on every roster entry but three
              // would say nothing except what people have not got.
              if (medals.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: 'Medals'),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: MedalRow(counts: medals, showLabels: true),
                  ),
                ],
              );
            }),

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
                        color: context.highlight.withValues(
                            alpha: context.isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(radiusPill),
                        border: Border.all(
                            color: context.highlight.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        t.name,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: context.isDark ? context.onHeader : context.accent,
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
        boxShadow: context.shadowCard,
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
                color: context.isDark ? context.onHeader : disc,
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

/// Change a member's Jamiat rank — the one the Rudad counts by.
///
/// ⚠️ THE TWO SCOPES HAVE DIFFERENT RANKS, and offering the wrong set is how a
/// circle ends up with Shaheen nobody appointed. A CIRCLE report autofills
/// Rufaqa and Karkunan totals; a POCKET report autofills Shaheen and Member.
/// So the options follow `member_type`, exactly as
/// `add_pocket_member_screen` chooses them at creation.
class _RankPicker extends ConsumerStatefulWidget {
  final OrgMember member;

  const _RankPicker({required this.member});

  @override
  ConsumerState<_RankPicker> createState() => _RankPickerState();
}

class _RankPickerState extends ConsumerState<_RankPicker> {
  bool _busy = false;

  /// Wire value to label. Pocket ranks and circle ranks are disjoint sets.
  static const _pocketRanks = {'shaheen': 'Shaheen', 'member': 'Member'};
  static const _circleRanks = {'rufaqa': 'Rufaqa', 'karkunan': 'Karkunan'};

  @override
  Widget build(BuildContext context) {
    final options =
        widget.member.isPocketMember ? _pocketRanks : _circleRanks;

    // A rank the current scope does not offer — a circle member still carrying
    // the default 'member', say. Shown as a chip so the reader can see what it
    // is rather than finding nothing selected and assuming the screen is broken.
    final current = widget.member.rank;
    final unknown = !options.containsKey(current);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceMedium, spaceScreen, spaceSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rank', style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
          const SizedBox(height: spaceMicro),
          Text(
            widget.member.isPocketMember
                ? 'What the pocket Rudad counts this member as.'
                : 'What the circle Rudad counts this member as.',
            style:
                AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: spaceSmall),
          Wrap(
            spacing: spaceSmall,
            runSpacing: spaceSmall,
            children: [
              for (final e in options.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: current == e.key,
                  onSelected:
                      _busy ? null : (_) => _set(e.key, e.value),
                ),
              if (unknown)
                ChoiceChip(
                  label: Text(widget.member.rankLabel),
                  selected: true,
                  onSelected: null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _set(String rank, String label) async {
    if (rank == widget.member.rank) return;

    // ⚠️ IT ASKS NOW, AND THIS IS THE SCREEN THE OWNER MEANT. Reported by him:
    // "the Nazim was trying to set my rank as a Rufqa, but he was messing
    // around and by mistake he set my rank as that." A `ChoiceChip` writes on
    // the touch that selects it — there is no second step and no undo — so a
    // finger brushing a chip while scrolling reclassified a person.
    //
    // ⚠️ AND IT IS NOT COSMETIC. This rank is what the monthly Rudad COUNTS
    // BY: a circle report autofills its Rufaqa and Karkunan totals from it,
    // a pocket report its Shaheen and Members. A stray tap changes a figure
    // that gets filed upward, and nobody reading the Rudad can see where it
    // came from.
    //
    // Named on both sides — from what, to what — because "are you sure" about
    // an unnamed change is a question nobody can answer.
    if (!await confirm(
      context,
      title: 'Change rank to $label?',
      body: '${widget.member.fullName} is ${widget.member.rankLabel} now. '
          'This is what the ${widget.member.isPocketMember ? 'pocket' : 'circle'} '
          'Rudad counts them as, so the monthly totals change with it.',
      verb: 'Set $label',
    )) {
      return;
    }
    if (!mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(membersNotifierProvider.notifier)
          .updateMember(widget.member.id, {'rank': rank});
      if (mounted) {
        AppFeedback.showSuccess(context,
            message: '${widget.member.fullName} is now $label.');
      }
    } catch (_) {
      if (mounted) {
        // `om_update_scoped` refuses a member outside this In-Charge's scope,
        // so a failure here is the database being right rather than a fault.
        AppFeedback.showError(context,
            message: 'Could not change that rank. It may be outside your '
                'scope.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _ContactActionsBar extends StatelessWidget {
  final String phone;
  final String memberName;

  const _ContactActionsBar({
    required this.phone,
    required this.memberName,
  });

  String get _cleanPhone => phone.replaceAll(RegExp(r'[^0-9+]'), '');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _call(context),
              icon: const Icon(Icons.phone_rounded, size: 16),
              label: const Text('Call'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8),
                side: BorderSide(color: context.hairline),
              ),
            ),
          ),
          const SizedBox(width: spaceSmall),
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _whatsApp(context),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
              label: const Text('WhatsApp'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: spaceSmall),
          IconButton.outlined(
            onPressed: () => _copyPhone(context),
            icon: const Icon(Icons.copy_rounded, size: 16),
            tooltip: 'Copy Phone',
          ),
        ],
      ),
    );
  }

  Future<void> _call(BuildContext context) async {
    final uri = Uri.parse('tel:$_cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      AppFeedback.showError(context, message: 'Could not open phone dialer.');
    }
  }

  Future<void> _whatsApp(BuildContext context) async {
    final formatted = _cleanPhone.startsWith('0')
        ? '92${_cleanPhone.substring(1)}'
        : _cleanPhone.replaceAll('+', '');
    final uri = Uri.parse('https://wa.me/$formatted');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      AppFeedback.showError(context, message: 'Could not open WhatsApp.');
    }
  }

  void _copyPhone(BuildContext context) {
    Clipboard.setData(ClipboardData(text: phone));
    AppFeedback.showSuccess(context, message: 'Phone number copied.');
  }
}
