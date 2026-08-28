import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/search_query.dart';
import '../../../core/supabase_service.dart';
import '../../../models/circle.dart';
import '../../../providers/circles_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/shimmer_list.dart';
import 'onboarding_state.dart';

/// Step 5 — request to join a circle.
///
/// This creates a REQUEST, not a membership. The Circle In-Charge approves it;
/// `cjr_insert_own` requires `requester_id = auth.uid()`, so a request can only
/// ever be made for oneself.
///
/// Pockets deliberately have no equivalent flow — pocket members are added
/// directly by a Bazm or Pocket In-Charge (CLAUDE.md rule 18).
class FindCircleScreen extends ConsumerStatefulWidget {
  const FindCircleScreen({super.key});

  @override
  ConsumerState<FindCircleScreen> createState() => _FindCircleScreenState();
}

class _FindCircleScreenState extends ConsumerState<FindCircleScreen> {
  SearchQuery _query = SearchQuery.empty;
  bool _busy = false;

  Future<void> _requestJoin(Circle circle) async {
    final userId = currentUserId;
    // ⚠️ NOT a silent return. Without a session `cjr_insert_own` could never
    // accept this row, and the old early-return meant tapping a circle did
    // nothing at all — no request, no error, no clue. The only way to reach
    // this screen unauthenticated is a stale confirmation link, so say so and
    // send them somewhere that works.
    if (userId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text(
              'Your sign-in expired before the request went through. Sign in '
              'again and your circle will be waiting here.'),
          backgroundColor: colorRed,
        ));
      context.go(Routes.login);
      return;
    }

    setState(() => _busy = true);
    try {
      await supabase.from('circle_join_requests').insert({
        'requester_id': userId,
        'circle_id': circle.id,
      });
      if (mounted) context.go('/onboarding/done');
    } catch (e) {
      if (!mounted) return;
      // The (requester_id, circle_id) unique constraint means asking twice is
      // not an error worth alarming anyone about.
      final already = e.toString().contains('23505');
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(already
              ? 'You have already requested to join ${circle.name}.'
              : 'Could not send your request. Check your connection.'),
          backgroundColor: already ? colorPrimary : colorRed,
        ));
      if (already && mounted) context.go('/onboarding/done');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final circlesAsync = ref.watch(circlesNotifierProvider);

    return OnboardingScaffold(
      step: 5,
      bottom: TextButton(
        onPressed: _busy ? null : () => context.go(Routes.waiting),
        child: const Text("I'll do this later"),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: spaceStandard),
          Text(
            'Which circle would you like to join?',
            style: AppTextStyles.displayMedium.copyWith(color: onSurface),
          ),
          const SizedBox(height: spaceSmall),
          const Text(
            'Your request goes to that circle\'s In-Charge for approval.',
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: spaceStandard),
          TextField(
            onChanged: (v) => setState(() => _query = SearchQuery(v)),
            decoration: const InputDecoration(
              hintText: 'Search circles',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: spaceSmall),
          Expanded(
            child: circlesAsync.when(
              loading: () => const ShimmerList(itemCount: 4, itemHeight: 64),
              error: (e, _) => ErrorState.fromError(
                e,
                () => ref.invalidate(circlesNotifierProvider),
              ),
              data: (circles) {
                final filtered =
                    circles.where((c) => _query.matches([c.name])).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      circles.isEmpty
                          ? 'No circles have been set up yet.'
                          : 'No circle matches "$_query".',
                      style: AppTextStyles.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final c = filtered[i];
                    return AppCard(
                      title: c.name,
                      subtitle: c.description,
                      trailing: const Icon(Icons.chevron_right,
                          color: colorTextSecondary),
                      onTap: _busy ? null : () => _requestJoin(c),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
