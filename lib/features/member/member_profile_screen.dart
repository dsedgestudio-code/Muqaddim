import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../widgets/app_header.dart';
import '../../widgets/avatar.dart';
import '../../widgets/icon_medallion.dart';
import '../../providers/circles_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../providers/member_provider.dart';
import '../../widgets/medal_badge.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import '../shared/role_shell.dart';

/// The member's own profile.
///
/// Editable: name and phone. Nothing else, and not because the form omits it —
/// 99 §3 revokes table-wide UPDATE on `profiles` and grants back exactly
/// `(full_name, phone)`. Circle, role and every privilege flag are unwritable
/// from any client, so a crafted PATCH gets "permission denied for column"
/// rather than a privilege escalation.
class MemberProfileScreen extends ConsumerStatefulWidget {
  const MemberProfileScreen({super.key});

  @override
  ConsumerState<MemberProfileScreen> createState() =>
      _MemberProfileScreenState();
}

class _MemberProfileScreenState extends ConsumerState<MemberProfileScreen> {
  bool _showSuccess = false;
  bool _uploading = false;

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      // A face is rendered at 44pt in a list and 96pt here. A 4000px photo
      // would be a slow upload on a phone connection for no visible gain —
      // the same reasoning book covers use.
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null) return;
    await _setAvatar(picked);
  }

  Future<void> _setAvatar(XFile? file) async {
    // Read from the shell's own helper rather than importing the auth
    // provider — same source, and it is what every other screen here uses.
    final previous = watchProfile(ref)?.avatarUrl;

    setState(() => _uploading = true);
    try {
      await ref
          .read(memberProfileActionsProvider.notifier)
          .setOwnAvatar(file, previousUrl: previous);
      if (!mounted) return;
      AppFeedback.showSuccess(context,
          message: file == null
              ? 'Photo removed. Your initial is back.'
              : 'Looking good. Your circle will see this on the wall.');
    } catch (e) {
      if (!mounted) return;
      // ⚠️ DO NOT BLAME THE CONNECTION FOR A SERVER SETTING. This used to say
      // "check your connection" for every failure, including the two that have
      // nothing to do with the network and cannot be retried away:
      //
      //   * the `avatars` bucket does not exist — SQL cannot always create one
      //     on a hosted project, so 99s falls back to a warning and the bucket
      //     has to be made by hand (99y §3 reports which state it is in)
      //   * `avatar_url` fell out of the column-list GRANT on `profiles`,
      //     which any replay of 99 or 99g does silently (99s §3a)
      //
      // Telling someone to check their signal for either of those sends them
      // to retry forever. Naming it is what gets it fixed.
      final s = e.toString().toLowerCase();
      final serverSide = s.contains('bucket') ||
          s.contains('not found') ||
          s.contains('permission') ||
          s.contains('42501') ||
          s.contains('violates row-level security');

      AppFeedback.showError(context,
          message: serverSide
              ? 'Photos are not set up on the server yet, so this could not '
                  'save. Nothing was changed — tell your Nazim.'
              : 'That photo would not upload. Check your connection and try '
                  'again — nothing was changed.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final engagement = ref.watch(gamificationNotifierProvider).valueOrNull;
    final attended = ref.watch(myAttendanceCountProvider).valueOrNull ?? 0;
    final titles = ref.watch(myTitlesProvider).valueOrNull ?? const [];
    final circle = ref.watch(circleByIdProvider(profile.circleId)).valueOrNull;

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'My Profile',
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit profile',
                onPressed: () => _edit(profile.fullName, profile.phone),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: spaceXL),
            children: [
              const SizedBox(height: spaceLarge),
              // Was a CircleAvatar, which the design system bans outright —
              // a circle next to a column of rounded squares reads as a
              // foreign object. `Avatar` is the medallion frame with a photo
              // in it, and falls back to the same initial this used to draw.
              Center(
                child: _AvatarPicker(
                  url: profile.avatarUrl,
                  name: profile.fullName,
                  busy: _uploading,
                  onPick: _pickAvatar,
                  onRemove:
                      profile.avatarUrl == null ? null : () => _setAvatar(null),
                ),
              ),
              const SizedBox(height: spaceMedium),
              Center(
                child: Text(
                  profile.fullName,
                  style: AppTextStyles.headlineLarge.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              // Ceremonial titles are display only and most members hold none,
              // so the row is absent rather than empty when there are none.
              if (titles.isNotEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: spaceMicro),
                    child: Text(titles.join('  ·  '),
                        style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary)),
                  ),
                ),

              // ── ⚠️ GROUPED CARDS, NOT A FLAT LIST OF LABEL/VALUE ROWS ──
              // Owner reference, 2026-09-06. The screen was a column of bare
              // rows with the label on the left and the value pushed to the
              // right edge — the two halves of one fact separated by as much
              // empty space as the phone is wide, which is exactly what the
              // "before" side of that reference shows.
              //
              // Each fact is now one row inside a grouped card: an icon that
              // says what kind of thing it is, the label small above the
              // value, and the two stacked so the eye reads them together.
              const SectionHeader(title: 'Your details'),
              ProfileGroupCard(children: [
                ProfileDetailRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: profile.phone ?? 'Not set',
                  // ⚠️ THE ONLY TAPPABLE ROW HERE, so the only one with a
                  // chevron. Phone is editable; circle and join date are not
                  // — 99 §3 grants UPDATE on (full_name, phone) alone. A
                  // chevron on the other two would promise a screen that
                  // cannot exist.
                  onTap: () => _edit(profile.fullName, profile.phone),
                ),
                // 126: the circle wears its own picture here too, so the one
                // place a member sees which circle they belong to shows the
                // same face the leaderboard does. Read-only — only the
                // In-Charge may set it, so there is no control here.
                ProfileDetailRow(
                  icon: Icons.groups_outlined,
                  label: 'Circle',
                  value: circle?.name ?? 'Not assigned',
                  leading: circle == null
                      ? null
                      : Avatar.entity(
                          url: circle.avatarUrl,
                          name: circle.name,
                          size: MedallionSize.small,
                        ),
                ),
                ProfileDetailRow(
                  icon: Icons.event_outlined,
                  label: 'Joined',
                  value: '${profile.createdAt.day}/${profile.createdAt.month}/'
                      '${profile.createdAt.year}',
                ),
              ]),

              // ── The three figures, as tiles rather than three more rows ──
              // The reference puts countable things in a row of small cards,
              // which is right: these are numbers to compare at a glance,
              // not facts to read one by one.
              const SectionHeader(title: 'Attendance'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
                // ⚠️ `IntrinsicHeight`, AND `stretch` WOULD CRASH HERE. A
                // Row inside a ListView has UNBOUNDED height, and
                // CrossAxisAlignment.stretch passes that straight down as
                // h=Infinity — 'BoxConstraints forces an infinite height',
                // thrown on open. The preview golden caught it the first time
                // it ran. IntrinsicHeight is the bounded way to say 'all three
                // the same height', and three small tiles is what it is for.
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ⚠️ "in a row", NOT "days". `recalculate_engagement()`
                      // counts consecutive ATTENDANCE RECORDS, so a member who
                      // comes every week for a year has a streak near 52, not
                      // 365. This screen said "days" and was wrong by a factor
                      // of seven.
                      Expanded(
                        child: ProfileStatTile(
                          icon: Icons.local_fire_department_rounded,
                          value: '${engagement?.streak ?? 0}',
                          label: 'In a row',
                          tint: (engagement?.streak ?? 0) > 0
                              ? colorStreak
                              : null,
                        ),
                      ),
                      const SizedBox(width: spaceMedium),
                      Expanded(
                        child: ProfileStatTile(
                          icon: Icons.trending_up_rounded,
                          value: '${engagement?.longestStreak ?? 0}',
                          label: 'Best run',
                        ),
                      ),
                      const SizedBox(width: spaceMedium),
                      Expanded(
                        child: ProfileStatTile(
                          icon: Icons.groups_2_outlined,
                          value: '$attended',
                          label: 'Attended',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Necki points are deliberately not here. Rule 21 — private
              // always, including from the person who earned them.

              // ── Medals ───────────────────────────────────────────────
              // ⚠️ ABSENT, NOT EMPTY, FOR THE MANY PEOPLE WHO HOLD NONE. A
              // "Medals" heading over blank space on every profile but three
              // would tell most members what they have not got, every time
              // they open their own screen.
              Consumer(builder: (context, ref, _) {
                final medals = ref
                        .watch(memberMedalCountsProvider(profile.id))
                        .valueOrNull ??
                    const <({int medal, int count})>[];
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
            ],
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Profile updated',
              onComplete: () {
                if (mounted) setState(() => _showSuccess = false);
              },
            ),
          ),
      ],
    );
  }

  Future<void> _edit(String currentName, String? currentPhone) async {
    final draft = await showModalBottomSheet<({String name, String? phone})>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _EditSheet(name: currentName, phone: currentPhone),
    );
    if (draft == null || !mounted) return;

    try {
      await ref.read(memberProfileActionsProvider.notifier).updateOwnProfile(
            fullName: draft.name,
            phone: draft.phone,
          );
      if (mounted) setState(() => _showSuccess = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save your profile.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

/// A rounded card holding a run of [ProfileDetailRow]s, hairline-separated.
///
/// ⚠️ PUBLIC SO THE PREVIEW GOLDEN RENDERS THIS EXACT WIDGET — the same reason
/// [LeaderboardPodium] and [LeaderboardHeaderCard] are public, and for the same
/// hazard: a preview that hand-builds an approximation stops describing the
/// screen it is named after the first time either one changes.
///
/// The grouping is the point: three facts in one card read as one person's
/// details, where three bare rows on the page read as three unrelated lines.
class ProfileGroupCard extends StatelessWidget {
  final List<Widget> children;

  const ProfileGroupCard({required this.children, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
        boxShadow: context.isDark ? null : context.shadowSoft,
      ),
      // Clipped so the last row cannot paint over the rounded corner when
      // it is tapped and the ink spreads.
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                  height: 1,
                  thickness: 1,
                  color: context.hairline,
                  indent: spaceScreen + spaceLarge),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One fact: an icon, the label above its value, and a chevron only when the
/// row actually goes somewhere.
class ProfileDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// Replaces the icon medallion — used for the circle, which shows its own
  /// picture rather than a generic glyph.
  final Widget? leading;

  /// Null for a read-only fact, which is most of them here.
  final VoidCallback? onTap;

  const ProfileDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.leading,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceMedium, vertical: spaceMedium),
        child: Row(
          children: [
            leading ??
                IconMedallion(
                  icon: icon,
                  size: MedallionSize.small,
                  tone: MedallionTone.ghost,
                ),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary)),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: context.textPrimary),
                  ),
                ],
              ),
            ),
            // ⚠️ ONLY WHEN IT LEADS SOMEWHERE. A chevron on an inert row is
            // the dead affordance this project already removed once from the
            // leaderboard.
            if (onTap != null)
              Icon(Icons.chevron_right, size: 20, color: context.textMuted),
          ],
        ),
      ),
    );
  }
}

/// One countable figure, as a small card.
class ProfileStatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? tint;

  const ProfileStatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.tint,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceSmall, vertical: spaceMedium),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
        boxShadow: context.isDark ? null : context.shadowSoft,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: tint ?? context.accent),
          const SizedBox(height: spaceSmall),
          // ⚠️ `FittedBox`, because a four-figure attendance count at 1.6x
          // text scale is wider than a third of a 320dp phone.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTextStyles.headlineMedium
                  .copyWith(color: context.textPrimary),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style:
                AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _EditSheet extends StatefulWidget {
  final String name;
  final String? phone;

  const _EditSheet({required this.name, this.phone});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone ?? '');

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Edit profile', style: AppTextStyles.headlineLarge),
            const SizedBox(height: spaceSmall),
            Text(
              'Your circle is set by your Circle In-Charge and cannot be '
              'changed here.',
              style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (v) => (v?.trim().isEmpty ?? true)
                  ? 'Your name cannot be empty'
                  : null,
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)'),
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Save',
              onPressed: () {
                if (!(_formKey.currentState?.validate() ?? false)) return;
                final phone = _phone.text.trim();
                Navigator.of(context).pop((
                  name: _name.text.trim(),
                  phone: phone.isEmpty ? null : phone,
                ));
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The profile picture, with the two things you can do to it.
///
/// The camera badge sits ON the avatar rather than beside it as a button: a
/// separate "Change photo" row would be one more thing to read on a screen
/// whose whole job is to be glanceable, and tapping your own face to change it
/// is the gesture people already expect.
class _AvatarPicker extends StatelessWidget {
  final String? url;
  final String name;
  final bool busy;
  final VoidCallback onPick;

  /// Null when there is no photo to remove — so the control is absent rather
  /// than present and inert.
  final VoidCallback? onRemove;

  const _AvatarPicker({
    required this.url,
    required this.name,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            GestureDetector(
              onTap: busy ? null : onPick,
              child: Avatar(
                url: url,
                name: name,
                size: MedallionSize.large,
              ),
            ),
            // The spinner replaces the badge rather than covering the face, so
            // it is obvious WHICH thing is working.
            Container(
              padding: const EdgeInsets.all(spaceMicro),
              decoration: BoxDecoration(
                color: context.accent,
                shape: BoxShape.circle,
                border: Border.all(color: context.cardSurface, width: 2),
              ),
              child: busy
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(context.onHeader),
                      ),
                    )
                  : Icon(Icons.photo_camera_rounded,
                      size: 14, color: context.onHeader),
            ),
          ],
        ),
        if (onRemove != null && !busy)
          TextButton(
            onPressed: onRemove,
            child: const Text('Remove photo'),
          ),
      ],
    );
  }
}
