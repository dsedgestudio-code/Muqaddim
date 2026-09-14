import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/nazim_id_provider.dart';
import 'icon_medallion.dart';

/// The organisation's shield, notched onto the sitting Nazim's face.
///
/// ── WHAT THIS IS, AND WHAT IT DELIBERATELY IS NOT ─────────────────────────
///
/// It is the mark of an OFFICE, not an award. Owner's decision: exactly one
/// person wears it, it passes with the role, and it leaves him completely when
/// he hands over. So there is no table behind it and nothing to confer — it is
/// a pure function of who currently holds `role = 'nazim'`, and the moment the
/// office moves, every face in the app moves with it.
///
/// That also means it is NOT a medal. `member_medals` are kept for ever and
/// `achievements` are collected; this is neither, and putting it in either
/// would have made it survive a handover, which is exactly what it must not
/// do.
///
/// ── WHY IT IS SAFE TO WRAP EVERY AVATAR ───────────────────────────────────
///
/// `nazimIdProvider` is one cached id for the whole session, so this is an
/// equality check per face and not a query per face. A list of two hundred
/// members costs one round trip between them, and nothing at all after the
/// first three minutes.
///
/// ⚠️ IT DRAWS NOTHING WHILE THE ID IS UNKNOWN. On the first frame, offline,
/// or if the RPC fails, `valueOrNull` is null and no insignia appears — the
/// avatar is exactly what it was before. An office mark that flickered onto
/// the wrong face for a frame would be far worse than one that arrives late.
class NazimInsignia extends ConsumerWidget {
  /// The person this face belongs to.
  final String profileId;

  /// The avatar underneath.
  final Widget child;

  /// The face's size, which sets the insignia's.
  final MedallionSize size;

  const NazimInsignia({
    required this.profileId,
    required this.child,
    required this.size,
    super.key,
  });

  /// The shield's side, as a fraction of the face it sits on.
  ///
  /// ⚠️ MEASURED, NOT PICKED. Rendered at 16, 20, 24, 32, 48 and 72px before
  /// choosing: below about 24px the calligraphy is gone, but the silhouette
  /// and the red ring still read as THIS mark rather than as a smudge — which
  /// is what makes a notch on a small list avatar viable at all. 0.44 of a
  /// 40px face is 17.6px, which sits in that band; on the large profile
  /// avatars it lands well past 48px, where the crescent and star come back.
  static const double _fraction = 0.44;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nazim = ref.watch(nazimIdProvider).valueOrNull;
    if (nazim == null || nazim != profileId) return child;

    final side = size.box * _fraction;
    return Stack(
      // ⚠️ `clipBehavior: none` — the shield overhangs the face's corner on
      // purpose. Contained inside it, it would either shrink below legibility
      // or cover the person's chin.
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -side * 0.18,
          bottom: -side * 0.18,
          child: SizedBox(
            width: side,
            height: side,
            child: Image.asset(
              'assets/images/logov3.png',
              fit: BoxFit.contain,
              // ⚠️ BOUNDED, BECAUSE THIS ONE CAN APPEAR IN A LIST. The artwork
              // is 1254² and this is a badge notched onto an avatar; decoding
              // it at source size costs ~6.3 MB of bitmap to draw about thirty
              // pixels. 128 covers the largest this is ever asked to be, at
              // the densest screen it ships to.
              cacheWidth: 128,
              filterQuality: FilterQuality.high,
              // A missing asset must not draw a broken-image glyph on somebody's
              // face. No insignia is a far better failure than a grey box.
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}

/// The office insignia set beside a NAME rather than notched onto a face.
///
/// ⚠️ THIS EXISTS BECAUSE THE NAZIM'S HEADER HAS NO AVATAR. `DashboardHeader`
/// deliberately shows no face for him — "a command surface does not need their
/// own face on it" — so there is nothing there to notch, and beside the name is
/// both what the owner asked for and the only place on that screen it can go.
///
/// Sized in em rather than pixels: it sits next to `heroName`, and a fixed
/// figure would drift away from the text the moment that style changed or the
/// reader turned their font size up.
class NazimNameMark extends ConsumerWidget {
  final String profileId;

  /// Multiple of the accompanying text's height.
  final double scale;

  /// The point size of the text this sits beside.
  ///
  /// ── ⚠️ PASSED IN, BECAUSE READING IT WAS THE BUG ────────────────────────
  /// This used to take `DefaultTextStyle.of(context).style.fontSize`, which is
  /// the AMBIENT style of the row — not the style on the `Text` beside it. The
  /// name carries an explicit `AppTextStyles.heroName` at 24px; the ambient
  /// default in that header is around 13. So the shield rendered at 14.9px
  /// against a 29px name — measured, not guessed — and the owner reported it
  /// as "like a dot rn, isn't even shown properly".
  ///
  /// The em-scaling intent was right and is kept: a fixed pixel figure would
  /// drift the moment `heroName` changed. It just has to be told WHICH text.
  final double fontSize;

  const NazimNameMark({
    required this.profileId,
    required this.fontSize,
    this.scale = 1.15,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nazim = ref.watch(nazimIdProvider).valueOrNull;
    if (nazim == null || nazim != profileId) return const SizedBox.shrink();

    // ⚠️ IT SCALES WITH THE READER'S TEXT SIZE, because the name does. A mark
    // that stayed put while the name grew would shrink in relative terms for
    // exactly the people who turned the text up to read it.
    final side = MediaQuery.textScalerOf(context).scale(fontSize) * scale;
    return Image.asset(
      'assets/images/logov3.png',
      width: side,
      height: side,
      fit: BoxFit.contain,
      cacheWidth: 128,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }
}
