import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/theme.dart';
import 'avatar.dart';
import 'icon_medallion.dart';

/// The picture a circle or a pocket is known by, with the controls to change
/// it — shown only to whoever is allowed to.
///
/// ── ONE WIDGET FOR BOTH, DELIBERATELY ─────────────────────────────────────
/// A circle's picture and a pocket's are the same feature twice: same bucket,
/// same permission shape (that entity's own In-Charge, nobody else, not even
/// the Nazim), same fallback. Two copies would drift — one would gain the
/// remove option or the size cap and the other would not.
///
/// ── THE FALLBACK IS THE ENTITY'S OWN MONOGRAM ─────────────────────────────
/// `Avatar` already renders a name-tinted initial for a null url, which is
/// exactly what is wanted: a circle with no picture shows ITS OWN first
/// letter. It must never fall back to the In-Charge's face — that is the
/// behaviour patch 126 exists to end, and it would put a person who may not
/// hold the office next month in front of the whole organisation.
///
/// ── [canEdit] IS NOT A STYLING FLAG ───────────────────────────────────────
/// ⚠️ False renders the picture and NOTHING ELSE — no camera badge, no tap
/// target, no "remove" affordance. A control that is visible but refused by
/// the server is the dead-affordance defect this project has now fixed five
/// times; the server WILL refuse (42501 from `set_circle_avatar`), so the
/// control must not be there. The caller decides: `profile.isCircleIncharge &&
/// profile.circleId == circle.id`, never the role alone.
class EntityAvatarPicker extends StatelessWidget {
  /// The circle's or pocket's current picture. Null renders the monogram.
  final String? avatarUrl;

  /// The entity's name — the monogram's letter and its tint come from this.
  final String name;

  /// Whether this viewer may change it. See the class doc: false means no
  /// control at all, not a disabled one.
  final bool canEdit;

  /// Called with the chosen file, or null when the picture is being removed.
  final Future<void> Function(XFile? file) onChanged;

  final MedallionSize size;

  const EntityAvatarPicker({
    required this.avatarUrl,
    required this.name,
    required this.canEdit,
    required this.onChanged,
    this.size = MedallionSize.large,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final picture = Avatar(url: avatarUrl, name: name, size: size);
    if (!canEdit) return picture;

    return Semantics(
      button: true,
      label: avatarUrl == null
          ? 'Set a picture for $name'
          : 'Change the picture for $name',
      child: GestureDetector(
        onTap: () => _open(context),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            picture,
            // The camera badge is the whole affordance. Without it the tile is
            // a tap target with no sign that it is one, which for a control
            // only one person in the circle can use is invisible by default.
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: context.accent,
                  shape: BoxShape.circle,
                  // Cut from the page's own ground, so the badge reads as
                  // seated on the tile whatever is behind it.
                  border: Border.all(color: context.pageSurface, width: 2),
                ),
                child: Icon(Icons.photo_camera_rounded,
                    size: 13, color: context.onHeader),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceLarge, spaceScreen, spaceSmall),
              child: Text(name, style: AppTextStyles.headlineMedium),
            ),
            ListTile(
              leading: Icon(Icons.image_outlined, color: context.accent),
              title: Text(avatarUrl == null
                  ? 'Choose a picture'
                  : 'Choose a different picture'),
              subtitle: const Text(
                  'A monogram, a logo — whatever this should be known by.'),
              onTap: () => Navigator.of(ctx).pop(_AvatarAction.pick),
            ),
            // Only offered when there is something to remove. An always-present
            // "Remove" on an entity that has no picture is a control that does
            // nothing, which is the same defect the camera badge avoids.
            if (avatarUrl != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: colorRed),
                title: const Text('Remove the picture'),
                subtitle: const Text('The monogram comes back.'),
                onTap: () => Navigator.of(ctx).pop(_AvatarAction.remove),
              ),
          ],
        ),
      ),
    );

    if (action == null) return;
    if (action == _AvatarAction.remove) {
      await onChanged(null);
      return;
    }

    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      // The same cap `MemberProfileScreen` uses, for the same reason: this is
      // rendered at 34–72pt, so a 4000px upload is a slow transfer on a phone
      // connection for no visible gain.
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null) return;
    await onChanged(picked);
  }
}

enum _AvatarAction { pick, remove }
