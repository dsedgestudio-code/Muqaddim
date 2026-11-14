import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/auth_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/member_provider.dart';
import '../../widgets/cockpit_grid.dart';
import '../../widgets/daily_hadith_card.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/prayer_check_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// Home for someone who signed up and does not want a circle.
///
/// ── A GUEST IS NOT A LESSER MEMBER ────────────────────────────────────────
///
/// Same four bands as every other dashboard — header → progress → cockpit →
/// activity — for the same reason the waiting screen has them: giving a state
/// a different shape is what makes it read as a locked door. Nothing here
/// announces a smaller tier, and nothing counts what they are missing.
///
/// ── THE ONE RULE THIS SCREEN MUST NOT BREAK ───────────────────────────────
///
/// ⚠️ IT NEVER ASKS THEM TO JOIN A CIRCLE.
///
/// Joining is offered exactly once, in the last band, worded as an option and
/// never as an incomplete step: no banner, no badge, no counter of days, no
/// "finish setting up your account". The moment this screen nags, "never a
/// requirement" becomes a lie, and that promise is the whole difference
/// between a guest account and a member who has not got round to it.
///
/// The progress band therefore measures the library rather than a queue —
/// what they came for, not what they have not done.
class GuestDashboard extends ConsumerWidget {
  const GuestDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return const Scaffold(body: ShimmerList());

    final books = ref.watch(booksNotifierProvider).valueOrNull ?? const [];
    final pdfs = books.where((b) => b.isPdf && !b.isPdfWithoutFile).length;

    return Scaffold(
      backgroundColor: context.pageSurface,
      body: RefreshIndicator(
        onRefresh: () async {
          AppFeedback.tap();
          ref.invalidate(booksNotifierProvider);
          await ref.read(booksNotifierProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: spaceXL),
          children: [
            // ── 1. Header ────────────────────────────────────────────────
            // The subtitle says what they HAVE. An earlier draft read "Not in
            // a circle", which defines a person by an absence on the first
            // line of their own home screen.
            DashboardHeader(
              name: profile.fullName,
              subtitle: 'The library is open to you',
              showAvatar: true,
              avatarUrl: profile.avatarUrl,
              onAvatarTap: () {
                AppFeedback.tap();
                context.push(Routes.profile);
              },
            ),


            // ── The day, before the work ─────────────────────────────────
            //
            // It floats up into the header rather than sitting in the gap
            // below it, and it is the first thing on every dashboard that is
            // not about the app. Owner's call, and the right one: the header
            // says who you are, this says what today is, and only then does
            // the screen start asking anything of you.
            const DailyHadithCard(),
            // ── 2. Progress ──────────────────────────────────────────────
            // The same day asks the same of everyone. Holding no
            // responsibility does not change what five prayers are, so this
            // card is identical on every role's dashboard including this one.
            const PrayerCheckCard(),

            // ── 3. Cockpit ───────────────────────────────────────────────
            const SectionHeader(title: 'Yours already'),
            CockpitGrid(
              crossAxisCount: 2,
              cards: [
                CockpitCardData(
                  label: 'Library',
                  subtitle: pdfs == 0
                      ? 'Browse the catalogue'
                      : '$pdfs to read now',
                  icon: Icons.menu_book_rounded,
                  statusBadge: 'Open',
                  statusColor: context.accent,
                  onTap: () => context.push(Routes.books),
                ),
                CockpitCardData(
                  label: 'Prayer & Qibla',
                  subtitle: 'Times, countdown, direction',
                  icon: Icons.mosque_rounded,
                  onTap: () => context.push(Routes.utilities),
                ),
                CockpitCardData(
                  label: 'Search',
                  subtitle: 'Books, resources & catalogue',
                  icon: Icons.search_rounded,
                  onTap: () => context.push(Routes.search),
                ),
                CockpitCardData(
                  label: 'Leaderboard',
                  subtitle: 'Active circles & standings',
                  icon: Icons.leaderboard_rounded,
                  onTap: () => context.push(Routes.leaderboard),
                ),
                CockpitCardData(
                  label: 'My profile',
                  subtitle: 'Photo, name and phone',
                  icon: Icons.person_rounded,
                  onTap: () => context.push(Routes.profile),
                ),
              ],
            ),


            // The offer, made once, in the quietest band on the screen.
            const SectionHeader(title: 'If you ever want to'),
            _JoinOffer(),
          ],
        ),
      ),
    );
  }
}

/// The way into a circle, for a guest who decides they want one.
///
/// Styled as an ordinary row rather than an alert or a primary button. It is
/// an option, and it has to look like one — an `isAlert` card here would say
/// "you are missing something", which is exactly what a guest was promised
/// this app would never say to them.
class _JoinOffer extends ConsumerStatefulWidget {
  @override
  ConsumerState<_JoinOffer> createState() => _JoinOfferState();
}

class _JoinOfferState extends ConsumerState<_JoinOffer> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceMicro),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You can join a circle at any time. Nothing here expires, and the '
            'library stays open either way.',
            style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: spaceSmall),
          OutlinedButton(
            onPressed: _busy ? null : _join,
            child: const Text('Find a circle'),
          ),
        ],
      ),
    );
  }

  Future<void> _join() async {
    setState(() => _busy = true);
    try {
      // Back to the ordinary unplaced state, and no further. Placement still
      // happens through a join request a Circle In-Charge approves — one
      // placement path for the whole app, which is the only reason the
      // lockout bug had a single place to be fixed.
      await ref.read(memberProfileActionsProvider.notifier).stopBeingGuest();
      if (mounted) context.go('${Routes.onboarding}/circle');
    } catch (_) {
      if (mounted) {
        AppFeedback.showError(context,
            message: 'Could not do that just now. Try again in a moment.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
