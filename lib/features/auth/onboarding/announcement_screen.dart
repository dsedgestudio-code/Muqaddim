import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../providers/announcements_provider.dart';
import '../../../widgets/announcement_banner.dart';
import '../../../widgets/primary_button.dart';
import 'onboarding_state.dart';

/// Step 6 — confirmation, plus anything the organisation wants new members to
/// see straight away.
///
/// Named [OnboardingAnnouncementScreen] rather than `AnnouncementScreen` so it
/// does not collide with the Nazim's announcement management screen later.
class OnboardingAnnouncementScreen extends ConsumerWidget {
  const OnboardingAnnouncementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final latest = ref.watch(latestAnnouncementProvider).valueOrNull;

    return OnboardingScaffold(
      step: 6,
      showBack: false,
      bottom: PrimaryButton(
        label: 'Go to dashboard',
        onPressed: () {
          // The draft has served its purpose; clear it so a later sign-out and
          // re-register does not start with a stale name.
          ref.read(onboardingNotifierProvider.notifier).reset();
          context.go(Routes.waiting);
        },
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.mark_email_read_outlined,
                  size: 64, color: colorAccent),
              const SizedBox(height: spaceLarge),
              Text(
                'Your request has been sent',
                style: AppTextStyles.displayMedium.copyWith(color: onSurface),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: spaceSmall),
              const Text(
                'The Circle In-Charge will review it. You can use prayer times, '
                'Qibla and the daily hadith in the meantime.',
                style: AppTextStyles.bodyLarge,
                textAlign: TextAlign.center,
              ),
              if (latest != null) ...[
                const SizedBox(height: spaceXL),
                AnnouncementBanner(announcement: latest),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
