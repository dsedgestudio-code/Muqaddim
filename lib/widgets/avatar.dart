import 'package:flutter/material.dart';

import 'icon_medallion.dart';
import 'nazim_insignia.dart';

/// A person's face, or their initial when they have not set one.
///
/// ── WHY THIS WRAPS IconMedallion RATHER THAN REPLACING IT ─────────────────
/// The initial medallion is not a placeholder waiting to be replaced — it is
/// the state most members will be in forever, and it is already the right
/// answer: same rounded-square frame as every other medallion in the app, a
/// colour derived from the name so the same person looks the same in every
/// list. A photo is an upgrade on that, not a fix for it.
///
/// So this widget is one decision — URL or no URL — and the no-URL branch is
/// the existing component untouched. Nothing else in the app needs to know
/// which state a given person is in.
///
/// ── THE FRAME IS SQUARE, NOT A CIRCLE ─────────────────────────────────────
/// `IconMedallion` exists precisely because circles read as foreign next to a
/// column of rounded squares, and a profile picture is not exempt from that.
/// The photo is clipped to the same radius as every other medallion of its
/// size, so a roster of members and a roster of anything else line up.
class Avatar extends StatelessWidget {
  /// Public URL, or null for the initial.
  final String? url;

  /// Used for the initial, and for the colour it is tinted with.
  final String name;

  final MedallionSize size;

  /// Greys the initial for a member who is no longer active. A PHOTO is never
  /// greyed — dimming someone's face to encode a status reads as a mistake.
  final bool inactive;

  /// The profile this face belongs to, or null when it is not a person.
  ///
  /// See the two named constructors below — this is never set by hand.
  final String? profileId;

  /// ⚠️ USE [Avatar.person] OR [Avatar.entity], NOT THIS.
  ///
  /// Kept for the handful of call sites that build an avatar from parts and
  /// genuinely do not know which they have. Everything else should say.
  const Avatar({
    required this.url,
    required this.name,
    this.size = MedallionSize.medium,
    this.inactive = false,
    this.profileId,
    super.key,
  });

  /// A PERSON's face. The id is required because it is the only way to know
  /// whether this face belongs to the Nazim, and therefore whether to draw the
  /// office insignia.
  ///
  /// ⚠️ REQUIRED ON PURPOSE, AND THIS IS THE WHOLE POINT OF THE SPLIT. An
  /// optional flag would be forgotten at one call site out of twelve, and the
  /// insignia would appear in some lists and not others — at which point its
  /// ABSENCE stops meaning anything, which is worse than never having it. The
  /// compiler asks the question instead of a reviewer having to.
  const Avatar.person({
    required this.url,
    required this.name,
    required String this.profileId,
    this.size = MedallionSize.medium,
    this.inactive = false,
    super.key,
  });

  /// A CIRCLE, POCKET or BAZM's picture. Never wears an insignia — the mark is
  /// an office held by a person, and a circle does not hold an office.
  const Avatar.entity({
    required this.url,
    required this.name,
    this.size = MedallionSize.medium,
    super.key,
  })  : inactive = false,
        profileId = null;

  @override
  Widget build(BuildContext context) {
    final face = _face(context);
    final id = profileId;
    if (id == null) return face;
    return NazimInsignia(profileId: id, size: size, child: face);
  }

  Widget _face(BuildContext context) {
    final u = url;
    if (u == null || u.isEmpty) {
      return IconMedallion.initial(name, size: size, inactive: inactive);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(size.radius),
      child: Image.network(
        u,
        width: size.box,
        height: size.box,
        fit: BoxFit.cover,
        // Every failure mode lands on the initial rather than on a broken-image
        // glyph: offline, a deleted object, a stale URL after the bucket was
        // cleared. Rule 14 says this app works in airplane mode, and a roster
        // full of grey boxes would be the most visible way to break that.
        errorBuilder: (_, __, ___) =>
            IconMedallion.initial(name, size: size, inactive: inactive),
        // Held at the initial while loading, so a list does not flash empty
        // squares and then pop. `frameBuilder` rather than `loadingBuilder`
        // because the latter never fires for an image served from cache.
        frameBuilder: (_, child, frame, wasSyncLoaded) {
          if (wasSyncLoaded || frame != null) return child;
          return IconMedallion.initial(name, size: size, inactive: inactive);
        },
      ),
    );
  }
}
