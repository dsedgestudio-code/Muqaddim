import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../widgets/app_header.dart';
import '../../providers/member_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../../providers/wall_provider.dart';
import '../shared/wall_actions.dart';
import '../shared/role_shell.dart';

/// The circle wall, read-only.
///
/// No compose button, and that is not the enforcement — 99d §5 narrowed
/// `wall_insert` so only the Circle In-Charge and the Nazim may post to a
/// circle wall. Before that, `my_circle_id()` matched any member's own circle
/// and every member could post; hiding the button would have left the API open.
class MemberWallScreen extends ConsumerStatefulWidget {
  const MemberWallScreen({super.key});

  @override
  ConsumerState<MemberWallScreen> createState() => _MemberWallScreenState();
}

class _MemberWallScreenState extends ConsumerState<MemberWallScreen> {
  String _selectedFilter = 'all';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final wallAsync = ref.watch(myCircleWallProvider);

    return Scaffold(
      appBar: const AppHeader(title: 'Wall'),
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(myCircleWallProvider)),
        data: (posts) {
          if (posts.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing posted yet',
              subtitle:
                  'News, announcements and reminders from your Halqa and Circle appear here.',
            );
          }

          final allPosts = posts.map(WallPost.fromJson).toList();

          // Mark posts as seen
          WidgetsBinding.instance.addPostFrameCallback((_) {
            for (final p in allPosts) {
              markPostRead(p.id);
            }
          });

          final filteredPosts = allPosts.where((p) {
            final matchesFilter = switch (_selectedFilter) {
              'urgent' => p.isPinned,
              'events' => p.isEvent,
              'polls' => p.hasPoll,
              _ => true,
            };
            if (!matchesFilter) return false;
            if (_searchQuery.isEmpty) return true;
            final q = _searchQuery.toLowerCase();
            return p.content.toLowerCase().contains(q) ||
                (p.eventLocation != null &&
                    p.eventLocation!.toLowerCase().contains(q));
          }).toList();

          final hasPinned = allPosts.any((p) => p.isPinned);
          final hasEvents = allPosts.any((p) => p.isEvent);
          final hasPolls = allPosts.any((p) => p.hasPoll);
          final showFilters = hasPinned || hasEvents || hasPolls;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      spaceScreen, spaceSmall, spaceScreen, 0),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search notices or venues...',
                      prefixIcon:
                          const Icon(Icons.search_rounded, size: 18),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      filled: true,
                      fillColor: context.cardSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radiusCard),
                        borderSide: BorderSide(color: context.hairline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radiusCard),
                        borderSide: BorderSide(color: context.hairline),
                      ),
                    ),
                  ),
                ),
              ),
              if (showFilters)
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: spaceScreen,
                      vertical: spaceSmall,
                    ),
                    child: Row(
                      children: [
                        _buildFilterChip('all', 'All Notices', allPosts.length),
                        if (hasPinned) ...[
                          const SizedBox(width: spaceSmall),
                          _buildFilterChip('urgent', 'Urgent / Pinned',
                              allPosts.where((p) => p.isPinned).length),
                        ],
                        if (hasEvents) ...[
                          const SizedBox(width: spaceSmall),
                          _buildFilterChip('events', 'Events',
                              allPosts.where((p) => p.isEvent).length),
                        ],
                        if (hasPolls) ...[
                          const SizedBox(width: spaceSmall),
                          _buildFilterChip('polls', 'Polls',
                              allPosts.where((p) => p.hasPoll).length),
                        ],
                      ],
                    ),
                  ),
                ),
              if (filteredPosts.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    illustration: EmptyStateArt.wall,
                    title: 'No matching notices',
                    subtitle: 'No notices found matching your search.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(
                      top: spaceSmall, bottom: navCapsuleHeight + spaceXL),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => wallPostTile(
                        context: context,
                        rsvpCacheKey: rsvpKey(filteredPosts.map((p) => p.id)),
                        ref: ref,
                        post: filteredPosts[i],
                        me: profile,
                        // A member is never the In-Charge of the circle they read. They
                        // still get Edit and Delete on their OWN post — a member can be
                        // the author here if they were an In-Charge when they wrote it,
                        // or if the Nazim posted while holding a member profile.
                        // `wallPostTile` works that out from the post, not from a flag
                        // this screen would have to keep in step.
                        isScopeIncharge: false,
                      ),
                      childCount: filteredPosts.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, int count) {
    final selected = _selectedFilter == key;
    return ChoiceChip(
      selected: selected,
      label: Text('$label ($count)'),
      labelStyle: AppTextStyles.labelSmall.copyWith(
        color: selected ? Colors.white : context.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: context.accent,
      backgroundColor: context.cardSurface,
      side: BorderSide(
        color: selected ? context.accent : context.divider,
      ),
      onSelected: (_) {
        AppFeedback.tap();
        setState(() => _selectedFilter = key);
      },
    );
  }
}
