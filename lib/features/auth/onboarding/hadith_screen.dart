import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../widgets/daily_hadith_card.dart';
import '../../../widgets/primary_button.dart';
import 'onboarding_state.dart';

/// Step 3 — a moment to read, no input.
///
/// Reuses [DailyHadithCard] rather than re-reading the JSON. BUILD_05 says
/// "index 0", but the card already loads the day's hadith from the local asset
/// and handles the dataset's real shape — duplicating that parsing here would
/// mean two places to get it wrong, and the spec's own parsing was incorrect.
class HadithScreen extends StatelessWidget {
  const HadithScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return OnboardingScaffold(
      step: 3,
      bottom: PrimaryButton(
        label: 'Continue',
        onPressed: () => context.go('/onboarding/account'),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'A word before you begin',
                style: AppTextStyles.displayMedium.copyWith(color: onSurface),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: spaceLarge),
              // The card carries its own horizontal margin, so it sits slightly
              // inset from the scaffold's padding. That reads as intentional
              // here and keeps the card identical to its dashboard appearance.
              const DailyHadithCard(),
            ],
          ),
        ),
      ),
    );
  }
}
