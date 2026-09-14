import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../widgets/geometric_divider.dart';
import '../../../widgets/primary_button.dart';
import 'onboarding_state.dart';

/// Step 1 — greeting and what the app is for.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return OnboardingScaffold(
      step: 1,
      showBack: false,
      bottom: PrimaryButton(
        label: 'Get Started',
        onPressed: () => context.go('/onboarding/name'),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/logov3.png',
                height: 72,
                cacheWidth: 216,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, __, ___) =>
                    Icon(Icons.account_balance, size: 72, color: context.deep),
              ),
              const SizedBox(height: spaceXL),
              Text(
                'السلام علیکم',
                style: AppTextStyles.displayLarge.copyWith(color: onSurface),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: spaceMicro),
              Text('Assalamu Alaikum', style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary)),
              const GeometricDivider(),
              Text(
                'Welcome to Muqaddim',
                style: AppTextStyles.displayMedium.copyWith(color: onSurface),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: spaceMedium),
              const Text(
                'Keep your circle organised — programs, members, reports and '
                'monthly Rudad, all in one place.',
                style: AppTextStyles.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
