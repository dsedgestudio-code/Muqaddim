import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../core/supabase_service.dart';
import '../providers/auth_provider.dart';
import '../providers/halqa_provider.dart';

/// "Acting as Nazim — Golimar", above every screen, with the way out.
///
/// ── ⚠️ WHY THIS IS NOT OPTIONAL POLISH ────────────────────────────────────
///
/// While he holds a seat the app is the NAZIM application: same tabs, same
/// screens, same actions. Nothing else on screen distinguishes running your
/// own halqa from standing in somebody else's. A head who forgets which hat he
/// is wearing is the one failure this feature can produce, and it produces it
/// silently.
///
/// So the bar is not dismissible and the seat is never taken without it. A
/// trapdoor with no ladder out is not an unfinished screen, it is a bug.
class ActingBanner extends ConsumerWidget {
  const ActingBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    if (me == null || !me.isActingNazim) return const SizedBox.shrink();

    // The halqa's own name if it is loadable, the plain word if not — the bar
    // must render even when the name has not arrived.
    final name = ref.watch(myHalqaProvider).valueOrNull?.name;

    return Material(
      color: colorWarning,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceSmall, spaceSmall, spaceSmall),
          child: Row(
            children: [
              const Icon(Icons.event_seat_rounded,
                  size: 18, color: Colors.white),
              const SizedBox(width: spaceSmall),
              Expanded(
                child: Text(
                  name == null
                      ? 'Acting as Nazim'
                      : 'Acting as Nazim — $name',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  AppFeedback.tap();
                  await supabase.rpc('leave_seat');
                  // The router reads the profile, so refreshing it is what
                  // actually returns him to the region board.
                  ref.invalidate(currentProfileProvider);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Leave'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
