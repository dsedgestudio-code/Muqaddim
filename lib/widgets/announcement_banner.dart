import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/announcement.dart';

/// Dashboard banner for the latest announcement.
///
/// No targeting logic here: `ann_select_targeted` in PostgreSQL already decides
/// who receives which announcement, so anything reaching this widget is meant
/// for this reader.
class AnnouncementBanner extends StatelessWidget {
  final Announcement announcement;
  final VoidCallback? onTap;
  final VoidCallback? onDismiss;

  const AnnouncementBanner({
    required this.announcement,
    this.onTap,
    this.onDismiss,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
      child: Material(
        color: context.pillTint,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(spaceStandard),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.accentSoft),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.campaign_rounded, color: context.accent, size: 22),
                const SizedBox(width: spaceMedium),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        announcement.title,
                        // Navy on the light cyan fill — deliberately not the
                        // theme's onSurface, since this banner keeps its own
                        // light ground in both themes.
                        style: AppTextStyles.labelLarge
                            .copyWith(color: context.deep),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: spaceMicro),
                      Text(
                        announcement.content,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    color: context.textSecondary,
                    tooltip: 'Dismiss',
                    onPressed: onDismiss,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
