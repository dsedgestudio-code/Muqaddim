import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/session_service.dart';
import '../../providers/connectivity_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/more_tile.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shared_more_tiles.dart';

/// The region head's More screen.
///
/// Carries the same shared block every other role gets — the leaderboard, the
/// utilities, the library, your own profile — plus the two acts that belong to
/// this office and nowhere else: appointing a Nazim, and signing out.
///
/// Sign-out lives here rather than on the halqa board, which is where it used
/// to be. Every other role keeps it on More, and a region head is the one
/// person most likely to be handed somebody else's phone.
class IlaqaMoreScreen extends ConsumerWidget {
  const IlaqaMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'More',
        subtitle: 'The region, and everything shared.',
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceLarge),
        children: [
          const SectionHeader(title: 'The region'),
          MoreTile(
            icon: Icons.add_moderator_outlined,
            label: 'Appoint a Nazim',
            subtitle: 'Create an account and seat it in a halqa',
            onTap: () => context.push('${Routes.ilaqa}/add-nazim'),
          ),
          MoreTile(
            icon: Icons.account_tree_outlined,
            label: 'Halqas',
            subtitle: 'The board, and who runs each one',
            onTap: () => context.go('${Routes.ilaqa}/halqas'),
          ),
          MoreTile(
            icon: Icons.notifications_outlined,
            label: 'Notifications',
            subtitle: 'Everything filed for you',
            onTap: () => context.push(Routes.notifications),
          ),
          const SharedMoreTiles(),
          const SectionHeader(title: 'Account'),
          MoreTile(
            icon: Icons.logout_rounded,
            label: 'Sign out',
            subtitle: 'End this session on this device',
            onTap: () => SessionService.signOut(
              context,
              isOnline: ref.read(isOnlineProvider),
            ),
          ),
        ],
      ),
    );
  }
}
