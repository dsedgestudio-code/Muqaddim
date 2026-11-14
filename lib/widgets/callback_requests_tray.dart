import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../providers/wall_provider.dart';
import 'icon_medallion.dart';

/// An actionable alert tray for In-Charges showing members who tapped "Please call me".
/// Fixes bugv2 CORE-04: transforms the database callback task view into a 1-tap dialer.
class CallbackRequestsTray extends ConsumerWidget {
  const CallbackRequestsTray({super.key});

  Future<void> _call(BuildContext context, String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    AppFeedback.tap();
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      AppFeedback.showError(context, message: 'Could not open phone dialer');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(callbackRequestsProvider);

    return async.maybeWhen(
      data: (requests) {
        if (requests.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceSmall, spaceScreen, spaceSmall),
          child: Container(
            decoration: BoxDecoration(
              color: colorWarning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(radiusCard),
              border: Border.all(color: colorWarning.withValues(alpha: 0.35)),
            ),
            padding: const EdgeInsets.all(spaceMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconMedallion(
                      icon: Icons.phone_callback_rounded,
                      color: colorWarning,
                      tone: MedallionTone.solid,
                      size: MedallionSize.small,
                    ),
                    const SizedBox(width: spaceSmall),
                    Expanded(
                      child: Text(
                        '${requests.length} Callback Request${requests.length > 1 ? 's' : ''}',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: context.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Action required',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: colorWarning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: spaceSmall),
                for (final req in requests.take(3)) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                req.fullName,
                                style: AppTextStyles.labelLarge.copyWith(
                                  color: context.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                req.postContent.length > 40
                                    ? '�'
                                    : req.postContent,
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: context.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (req.phone != null && req.phone!.isNotEmpty)
                          FilledButton.icon(
                            onPressed: () => _call(context, req.phone!),
                            style: FilledButton.styleFrom(
                              backgroundColor: colorWarning,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.phone_rounded, size: 14),
                            label: const Text(
                              'Call',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
