import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import '../app/theme.dart';
import '../providers/circle_ic_provider.dart';
import 'icon_medallion.dart';

/// Where a member's circle membership stands, shown on their own dashboard.
///
/// ── Why this exists ───────────────────────────────────────────────────────
///
/// A member without a circle used to be routed to `/waiting`: a screen with no
/// bottom nav, no way to join anything, and no way out. They sat there until a
/// Circle In-Charge happened to approve them. If the In-Charge REJECTED the
/// request, nothing on screen ever changed — the page still said "your circle
/// In-Charge will approve your request", forever, for a request that had
/// already been refused.
///
/// Membership is one fact about a member, not the price of entry. The dashboard
/// renders either way now, and this band states the truth about the request:
///
/// - **never asked** → how to ask, with the button that does it
/// - **pending** → who it is with, and that nothing more is needed from them
/// - **rejected** → said plainly, with what to do next, and the way to ask again
///
/// It renders nothing at all once they are in a circle. A banner that persists
/// after it has been resolved is just furniture.
class MembershipBanner extends ConsumerWidget {
  /// The member's circle, if they have one. Null means unplaced.
  final String? circleId;

  const MembershipBanner({required this.circleId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (circleId != null) return const SizedBox.shrink();

    final request = ref.watch(myJoinRequestProvider).valueOrNull;
    final status = request?.status;

    final (icon, tone, title, body, cta) = switch (status) {
      'pending' => (
          Icons.hourglass_top_rounded,
          context.accent,
          'Waiting on your circle',
          'Your request has been sent. The circle In-Charge will approve it — '
              'there is nothing more you need to do.',
          null,
        ),
      'rejected' => (
          Icons.info_outline_rounded,
          colorWarning,
          'Your request was not approved',
          'Speak to the circle In-Charge if you think this is a mistake. You '
              'can also send a request to a different circle.',
          'Choose another circle',
        ),
      _ => (
          Icons.groups_rounded,
          context.accent,
          'Join a circle',
          'Programmes, attendance and your streak start once you belong to a '
              'circle. Everything else here works right now.',
          'Find my circle',
        ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceMedium, spaceScreen, 0),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: tone.withValues(alpha: 0.35)),
          boxShadow: context.isDark ? null : context.shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconMedallion(icon: icon, color: tone),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.headlineMedium
                            .copyWith(color: context.textPrimary),
                      ),
                      const SizedBox(height: spaceMicro),
                      Text(
                        body,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (cta != null) ...[
              const SizedBox(height: spaceMedium),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => context.go('${Routes.onboarding}/circle'),
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: Text(cta),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
