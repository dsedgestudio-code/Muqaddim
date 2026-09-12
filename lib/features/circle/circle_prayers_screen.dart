import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/prayer_log_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';

/// The Circle In-Charge's prayer list — his own circle, quietest first.
///
/// ⚠️ `circlePrayerSupportProvider` HAD NO CONSUMER BEFORE THIS SCREEN. The
/// aggregate has existed since 99z and nothing in the app ever rendered it, so
/// an In-Charge has never once seen it: built at both ends, connected at
/// neither. This is the end that was missing, and it is also now the way into
/// a member's full month.
///
/// The order is deliberate — fewest days logged first. A follow-up list sorted
/// alphabetically is a directory; sorted by who has gone quiet, it is a list
/// of people to ring.
class CirclePrayersScreen extends ConsumerWidget {
  const CirclePrayersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(circlePrayerSupportProvider);

    // ⚠️ THE ROOT IS THE VIEWER'S OWN, NOT A CONSTANT. `circle_prayer_support()`
    // has always returned EVERY circle to the Nazim — "the Nazim sees every
    // circle", in its own WHERE clause — and `prayer_month()` admits him too.
    // He just had no tile and no route, so the capability sat unreachable:
    // the same "built at both ends, connected at neither" failure this project
    // keeps finding. Reported by him directly: "I can't see the namaz record
    // of the rufqa".
    //
    // Pushing a hard-coded `/circle/prayers/:id` would be refused for him by
    // `isRouteAllowed`, which admits a profile to its own root and the shared
    // list and nothing else. Deriving the root means a third role gaining this
    // screen costs a route and not an edit in here.
    final profile = watchProfile(ref);
    final root = profile == null ? Routes.circle : dashboardFor(profile);
    final everyCircle = profile?.role == 'nazim';

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: 'Namaz',
        subtitle: everyCircle
            ? 'Every circle, quietest first. Tap for the full month.'
            : 'Your circle, quietest first. Tap for the full month.',
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(circlePrayerSupportProvider);
          await ref.read(circlePrayerSupportProvider.future);
        },
        child: rows.when(
          loading: () => const ShimmerList(),
          error: (e, _) => ErrorState.fromError(
              e, () => ref.invalidate(circlePrayerSupportProvider)),
          data: (members) {
            if (members.isEmpty) {
              return const EmptyState(
                illustration: EmptyStateArt.members,
                title: 'Nobody to show yet',
                subtitle: 'Members of your circle appear here once they join.',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceStandard, spaceScreen, spaceXL),
              itemCount: members.length,
              itemBuilder: (_, i) {
                final m = members[i];
                // Thirty is the window `circle_prayer_support()` counts over.
                final quiet = m.daysLogged == 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: spaceMedium),
                  child: AppCard(
                    title: m.fullName,
                    subtitle: quiet
                        ? 'Nothing logged in the last 30 days'
                        : '${m.daysLogged} of the last 30 days',
                    isAlert: quiet,
                    trailingText: '${m.daysLogged}',
                    onTap: () => context.push(
                      '$root/prayers/${m.memberId}',
                      extra: m.fullName,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
