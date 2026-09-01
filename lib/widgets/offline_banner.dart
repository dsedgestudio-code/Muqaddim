import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/theme.dart';
import '../core/offline_queue_service.dart';
import '../providers/connectivity_provider.dart';
import 'lottie_player.dart';

/// A small banner shown at the bottom when offline.
///
/// The promise it makes is real: writes made while this is showing go to the
/// Hive queue and replay on reconnect (see `OfflineQueueService`).
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider);

    // ⚠️ THE CLIPRECT IS WHAT MAKES THE HIDING WORK. BUILD_18 item 7.
    //
    // `AnimatedSlide` translates by a fraction OF THE CHILD'S OWN SIZE, and it
    // neither clips nor removes the child from the tree. This banner is about
    // 33px tall, so `Offset(0, 1)` moved it down 33px — while `role_shell`
    // positions it at `bottom: navCapsuleHeight`, which is 76. It landed 43px
    // above the bottom edge, still fully on screen, sitting on the nav capsule.
    //
    // So the banner said "You're offline" on every launch, online or offline,
    // on every platform. It read as a connectivity bug and was pure layout —
    // which is why it showed up in a browser AND on the device.
    //
    // `ClipRect` takes the banner's own bounds, so a full-height translation
    // now lands outside the clip and the animation is kept.
    //
    // `ExcludeSemantics` is the other half: because the widget never leaves the
    // tree, a screen reader announced "You're offline" permanently.
    // ⚠️ THE BANNER OUTLIVES THE OUTAGE — SUGGESTIONS S2.2.
    //
    // It used to slide away the instant the network returned, which is the
    // exact moment the queued writes start replaying. The one time somebody
    // wants to be told "your changes are going now" was the one time the
    // banner had already gone. It now stays while `syncPending` drains.
    return ValueListenableBuilder<bool>(
      valueListenable: OfflineQueueService.syncing,
      builder: (context, isSyncing, __) {
    final hidden = isOnline && !isSyncing;
    return ExcludeSemantics(
      excluding: hidden,
      child: ClipRect(
        child: AnimatedSlide(
      offset: hidden ? const Offset(0, 1) : Offset.zero,
      duration: const Duration(milliseconds: 300),
      child: Material(
        color: colorWarning.withValues(alpha: 0.18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
              vertical: spaceSmall, horizontal: spaceStandard),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isSyncing)
                // Looping, because "working" has no knowable duration here — a
                // progress bar would be inventing a percentage.
                const LottiePlayer(
                  asset: 'assets/lottie/sync_data.json',
                  size: 20,
                  repeat: true,
                  fallbackIcon: Icons.sync,
                  fallbackColor: colorWarning,
                )
              else
                const Icon(Icons.wifi_off, size: 16, color: colorWarning),
              const SizedBox(width: spaceSmall),
              Flexible(
                child: isSyncing
                  ? Text(
                      'Syncing your changes…',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textPrimary),
                    )
                  : Text(
                "You're offline \u2014 changes will sync when connected",
                // ⚠️ THEMED, NOT `colorTextPrimary`. This banner's ground is an
                // 18% amber WASH, not an opaque fill — so what sits behind the
                // text is the page, and in dark mode that is `#02060E`.
                // `colorTextPrimary` is navy `#03045E`, which made the offline
                // warning invisible in dark mode on every screen in the app.
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textPrimary),
              ),
              ),
            ],
              ),
            ),
          ),
        ),
      ),
    );
      },
    );
  }
}
