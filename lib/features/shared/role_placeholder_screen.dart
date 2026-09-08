import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/supabase_service.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/geometric_pattern_overlay.dart';

/// TEMPORARY. One file standing in for the role dashboards until BUILD_06–12
/// land, so the router has real destinations to guard and the app runs end to
/// end today. Each route swaps to its real screen in one line.
///
/// It also doubles as a live check that routing and role resolution work: it
/// prints which role the signed-in profile resolved to.
class RolePlaceholderScreen extends ConsumerWidget {
  final String roleLabel;
  final String buildStep;

  const RolePlaceholderScreen({
    required this.roleLabel,
    required this.buildStep,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;

    return Scaffold(
      appBar: AppHeader(title: roleLabel),
      body: Stack(
        children: [
          const Positioned.fill(
            child: GeometricPatternOverlay(
              opacity: 0.06,
              color: colorPrimary,
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: spaceScreen),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.construction_rounded,
                      size: 48, color: colorTextSecondary),
                  const SizedBox(height: spaceLarge),
                  Text(
                    roleLabel,
                    style: AppTextStyles.displayMedium.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: spaceSmall),
                  Text(
                    'This dashboard is built in $buildStep.',
                    style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  if (profile != null) ...[
                    const SizedBox(height: spaceLarge),
                    Text(
                      'Signed in as ${profile.fullName}',
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      'role: ${profile.role} · department: ${profile.department}',
                      style: AppTextStyles.labelSmall.copyWith(color: context.textSecondary),
                    ),
                  ],
                  const SizedBox(height: spaceXL),
                  TextButton.icon(
                    onPressed: () => supabase.auth.signOut(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
