import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/supabase_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/halqa_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/avatar.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/shimmer_list.dart';
import 'onboarding_state.dart';

/// Step 5 — which halqa are you joining?
///
/// ⚠️ THIS IS NOT A NICETY, IT IS THE DOOR. Until a profile has a halqa, the
/// restrictive seal on all 43 tables refuses it everything: the circle picker
/// after this screen lists ZERO circles, and a join request for a circle it
/// could not have listed is rejected by the seal outright. Registration was
/// dead end to end between patches 156 and 160 for exactly that reason.
///
/// So this screen has to work with the least the app can give anybody. It
/// needs `halqas_select`, which admits every halqa to anyone who has none —
/// the accepted cost of leaving registration open, and the only read a
/// halqa-less account gets.
class FindHalqaScreen extends ConsumerStatefulWidget {
  const FindHalqaScreen({super.key});

  @override
  ConsumerState<FindHalqaScreen> createState() => _FindHalqaScreenState();
}

class _FindHalqaScreenState extends ConsumerState<FindHalqaScreen> {
  bool _busy = false;

  Future<void> _pick(Halqa halqa) async {
    setState(() => _busy = true);
    try {
      await supabase.rpc('choose_halqa', params: {'p_halqa': halqa.id});
      ref.invalidate(currentProfileProvider);
      // The circle picker reads `circlesNotifierProvider`, which was empty
      // until this instant — nothing it fetched before now was visible.
      ref.invalidate(myHalqaProvider);
      if (mounted) context.go('/onboarding/circle');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Could not join that halqa. Check your connection.'),
          backgroundColor: colorRed,
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final halqas = ref.watch(allHalqasProvider);

    return OnboardingScaffold(
      step: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Which halqa?',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: spaceSmall),
          Text(
            'Pick where you are. You choose your circle inside it next, and '
            'everything you see in the app belongs to the halqa you pick here.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: onSurface.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: spaceLarge),
          Expanded(
            child: halqas.when(
              loading: () => const ShimmerList(),
              error: (e, _) =>
                  ErrorState.fromError(e, () => ref.invalidate(allHalqasProvider)),
              data: (list) => ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: spaceMedium),
                itemBuilder: (_, i) {
                  final h = list[i];
                  return AppCard(
                    title: h.name,
                    leading: Avatar.entity(url: h.avatarUrl, name: h.name),
                    onTap: _busy ? null : () => _pick(h),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
