import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/theme.dart';
import '../providers/connectivity_provider.dart';

/// A small banner shown at the bottom when offline.
///
/// The promise it makes is real: writes made while this is showing go to the
/// Hive queue and replay on reconnect (see `OfflineQueueService`).
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider);

    return AnimatedSlide(
      offset: isOnline ? const Offset(0, 1) : Offset.zero,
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
              const Icon(Icons.wifi_off, size: 16, color: colorWarning),
              const SizedBox(width: spaceSmall),
              Text(
                "You're offline \u2014 changes will sync when connected",
                style: AppTextStyles.labelSmall
                    .copyWith(color: colorTextPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
