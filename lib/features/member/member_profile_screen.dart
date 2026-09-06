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
import '../../providers/member_provider.dart';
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
                        style: AppTextStyles.labelSmall),
                  ),
                ),

              const SectionHeader(title: 'Details'),
              _Row(label: 'Phone', value: profile.phone ?? 'Not set'),
              // 126: the circle wears its own picture here too, so the one
              // place a member sees which circle they belong to shows the
              // same face the leaderboard does. Read-only — only the
              // In-Charge may set it, so there is no control here.
              Padding(
                padding: const EdgeInsets.symmetric(vertical: spaceSmall),
                child: Row(
                  children: [
                    Text('Circle',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary)),
                    const Spacer(),
                    if (circle != null) ...[
                      Avatar(
                        url: circle.avatarUrl,
                        name: circle.name,
                        size: MedallionSize.small,
                      ),
                      const SizedBox(width: spaceSmall),
                    ],
                    Flexible(
                      child: Text(
                        circle?.name ?? 'Not assigned',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              _Row(
                label: 'Joined',
                value: '${profile.createdAt.day}/${profile.createdAt.month}/'
                    '${profile.createdAt.year}',
              ),

              const SectionHeader(title: 'Attendance'),
              // ⚠️ "in a row", NOT "days". `recalculate_engagement()` counts
              // consecutive ATTENDANCE RECORDS, so a member who comes every
              // week for a year has a streak near 52, not 365. This screen
              // said "days" and was wrong by a factor of seven.
              _Row(
                  label: 'Current streak',
                  value: '${engagement?.streak ?? 0} in a row'),
              _Row(
                  label: 'Longest streak',
                  value: '${engagement?.longestStreak ?? 0} in a row'),
              _Row(label: 'Programmes attended', value: '$attended'),
              // Necki points are deliberately not here. Rule 21 — private
              // always, including from the person who earned them.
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

class _Row extends StatelessWidget {
  final String label;
  final String value;

  const _Row({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: spaceScreen, vertical: spaceMedium),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.bodyMedium)),
            Text(
              value,
              style: AppTextStyles.bodyLarge.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      );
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
            const Text(
              'Your circle is set by your Circle In-Charge and cannot be '
              'changed here.',
              style: AppTextStyles.labelSmall,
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
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(colorWhite),
                      ),
                    )
                  : const Icon(Icons.photo_camera_rounded,
                      size: 14, color: colorWhite),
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
