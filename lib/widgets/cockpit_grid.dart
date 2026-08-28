import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';
import 'cockpit_card.dart';

/// The grid of stat/action cards on a dashboard.
///
/// 2 columns for 4 cards, 3 for 6. Non-scrolling by design — it sits inside a
/// dashboard's own scroll view, so it sizes to its content.
class CockpitGrid extends StatelessWidget {
  final List<CockpitCardData> cards;
  final int crossAxisCount;

  const CockpitGrid({
    required this.cards,
    this.crossAxisCount = 2,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // ⚠️ FIXED HEIGHT, NOT AN ASPECT RATIO.
    //
    // This grid used `childAspectRatio`, and that is the bug that made the
    // Nazim dashboard overflow by 16px on a 320dp phone at DEFAULT text size —
    // no accessibility setting required. `test/widgets/layout_overflow_test`
    // reproduces it.
    //
    // An aspect ratio ties tile HEIGHT to tile WIDTH. But what a tile has to fit
    // is a medallion, a number, a two-line label and a subtitle — a stack whose
    // height depends on the TEXT, and text does not get shorter when the phone
    // gets narrower. So on a narrow screen the ratio quietly handed the same
    // content less vertical room, and the column ran off the bottom. Tuning the
    // ratio only moves which phone it breaks on.
    //
    // The content needs the height it needs. `mainAxisExtent` says so directly,
    // and scaling it by the text scaler means a reader at 1.6× gets taller
    // tiles rather than clipped ones.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

    // Measured from the tallest arrangement: medallion (34) + number (~27) +
    // two label lines (~33) + subtitle (~14) + 24 of padding, plus headroom.
    final extent = (crossAxisCount >= 3 ? 132.0 : 124.0) * scale;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spaceMedium,
        mainAxisSpacing: spaceMedium,
        mainAxisExtent: extent,
      ),
      itemCount: cards.length,
      itemBuilder: (ctx, i) {
        final tile = CockpitCard(data: cards[i]);

        // Reduced motion: the grid still arrives, it just does not fly.
        if (ctx.reducedMotion) return tile;

        return tile
            .animate(delay: motionStagger * i)
            .fadeIn(duration: motionSlow, curve: curveEmphasized)
            .slideY(begin: 0.12, end: 0, curve: curveEmphasized)
            .scaleXY(begin: 0.97, end: 1, curve: curveEmphasized);
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// ⚠️ THERE IS NO COLOUR RAMP HERE, AND THAT IS THE DESIGN.
// ════════════════════════════════════════════════════════════════════════════
//
// Each dashboard used to hand-pick a hue per tile — ocean for members, violet
// for Rudad, green for finance, orange for the library. Six topics, six hues,
// none of which meant anything: nothing about a library is orange. That band
// was the one place the app stopped being one system, and it is why the icon
// chips read as belonging to their own screen rather than to the app.
//
// The obvious fix is to walk the tiles down the palette instead — navy, ocean,
// cyan. That was tried, and it is still wrong for the same reason in a quieter
// key: a colour that changes per tile is a colour that is saying something, and
// a tile's position in a grid is not something worth saying.
//
// Every reference in design_refs/ answers this identically. IQRA's Quick Access
// (ref 11, the structural ancestor) is ten tiles in ONE gold on ONE surface.
// Ref 01's action row is three tiles in one tint. Ref 07's entire transaction
// ledger uses a single uniform chip for every category. In all three the label
// differentiates and the colour unifies — which is what makes them read as
// designed rather than assembled.
//
// So a cockpit tile takes `context.accent` and nothing else, which is already
// what CockpitCard falls back to when `accentColor` is null; the dashboards no
// longer pass one. The only tile that departs is an alerting tile, because
// there red is not decoration — it is the difference between "3 overdue" and
// "3 done", and that IS worth saying.
//
// Six identical blue tiles do not read as monotonous. They read as an
// instrument panel. Six colours read as a toy.

class CockpitCardData {
  final String label;
  final int? value;
  final String? subtitle;
  final IconData icon;
  final Color? iconColor;
  final Color? accentColor;
  final String? statusBadge;
  final Color? statusColor;
  final VoidCallback? onTap;

  /// Red treatment — for counts that need immediate action.
  final bool isAlert;

  const CockpitCardData({
    required this.label,
    this.value,
    this.subtitle,
    required this.icon,
    this.iconColor,
    this.accentColor,
    this.statusBadge,
    this.statusColor,
    this.onTap,
    this.isAlert = false,
  });
}
