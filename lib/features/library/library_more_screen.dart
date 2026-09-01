import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../providers/library_provider.dart';
import '../../widgets/more_tile.dart';
import '../shared/more_scaffold.dart';
import 'library_dashboard.dart';

/// The librarian's fourth tab.
///
/// Short by design. BUILD_12: the librarian sees no join requests, no
/// programs, no reports and no circle or pocket structure — so there is
/// nothing here but the offline utilities and the way out.
class LibraryMoreScreen extends ConsumerWidget {
  const LibraryMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overdue = ref.watch(overdueLoansProvider).valueOrNull ?? const [];

    return MoreScaffold(
      currentIndex: 3,
      onTabSelected: (i) => libraryTab(context, i),
      showUtilities: false,
      sections: [
        MoreSection('Library', [
          MoreTile(
            icon: Icons.schedule,
            label: 'Overdue loans',
            subtitle: overdue.isEmpty
                ? 'Nothing is late.'
                : '${overdue.length} book${overdue.length == 1 ? '' : 's'} '
                    'past their due date.',
            alert: overdue.isNotEmpty,
            onTap: () => context.push('${Routes.library}/loans'),
          ),
          MoreTile(
            icon: Icons.pan_tool_alt_outlined,
            label: 'Book requests',
            subtitle: 'Readers waiting on an answer.',
            onTap: () => context.push('${Routes.library}/requests'),
          ),
          MoreTile(
            icon: Icons.inventory_2_outlined,
            label: 'Stock',
            subtitle: 'PDFs, shelf books and what is left of each.',
            onTap: () => context.push('${Routes.library}/stock'),
          ),
        ]),
        MoreSection('Daily', [
          MoreTile(
            icon: Icons.mosque_outlined,
            label: 'Prayer times & Qibla',
            subtitle: 'Works offline — no signal needed.',
            onTap: () => context.push(Routes.utilities),
          ),
          MoreTile(
            icon: Icons.search,
            label: 'Search',
            subtitle: 'Members, programmes and whatever else your role covers.',
            onTap: () => context.push(Routes.search),
          ),
        ]),
      ],
    );
  }
}
