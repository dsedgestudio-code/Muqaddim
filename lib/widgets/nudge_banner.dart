import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/theme.dart';
import '../providers/nudge_provider.dart';

/// Shows Nazim's message with a dismiss button.
class NudgeBanner extends ConsumerWidget {
  final NudgeEntry nudge;

  const NudgeBanner({
    required this.nudge,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Material(
        color: context.deep,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(spaceStandard),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.notifications_active, color: context.onHeader, size: 22),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ⚠️ "From the Nazim", not a name. `nazim_nudges` has a
                    // `sender_id` and NO `sender_name` column — the old code
                    // read one that does not exist, with a non-null cast, and
                    // would have thrown on every row had the query it sat
                    // behind ever succeeded.
                    //
                    // Only the Nazim can insert here (`nazim_nudges_insert`
                    // checks `is_nazim()`), so the role IS the attribution and
                    // it is true without a join. Embedding `profiles` for a
                    // name would cost a lookup to print something the reader
                    // already knows.
                    Text(
                      'From the Nazim',
                      style: AppTextStyles.labelLarge.copyWith(color: context.onHeader),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: spaceMicro),
                    Text(
                      nudge.message,
                      style: AppTextStyles.bodyMedium.copyWith(color: context.onHeaderSoft),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                color: context.onHeaderSoft,
                tooltip: 'Dismiss',
                onPressed: () {
                  ref.read(nudgeActionsProvider.notifier).markRead(nudge.id);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
