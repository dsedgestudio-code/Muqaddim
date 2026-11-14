import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

import '../../widgets/callback_requests_tray.dart';

/// The Nazim's wall — one noticeboard for the whole Jamiat.
///
/// The Nazim had no wall at all: `wall_type` was `CHECK IN ('circle','pocket')`,
/// so the one person who speaks to the entire organisation had to ask eight
/// Circle In-Charges to relay it. `99v` §3 adds the third scope.
///
/// ⚠️ RUFQA AND IN-CHARGES ONLY — the owner's decision, enforced by
/// `wall_select_org`. Ordinary members are reached through their own Circle
/// In-Charge, which is also how every other instruction in this organisation
/// travels. The empty state says so, because a Nazim posting here needs to know
/// who is actually going to read it.
///
/// It has no scope id: an org post belongs to no circle and no pocket, and
/// `wall_posts_one_scope` requires both columns to be NULL for this type.
class NazimWallScreen extends ConsumerStatefulWidget {
  const NazimWallScreen({super.key});

  @override
  ConsumerState<NazimWallScreen> createState() => _NazimWallScreenState();
}

class _NazimWallScreenState extends ConsumerState<NazimWallScreen> {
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
    final me = watchProfile(ref);
    if (me == null) return const Scaffold(body: ShimmerList());

    final wallAsync = ref.watch(orgWallProvider);

    return Scaffold(
      appBar: const AppHeader(
        title: 'Halqa Wall',
        subtitle: 'Rufqa and In-Charges',
      ),
      floatingActionButtonLocation: aboveNavCapsule,
      floatingActionButton: mayPostToWall(me, 'halqa')
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => composeWallPost(
                context: context,
                ref: ref,
                wallType: 'halqa',
              ),
              icon: const Icon(Icons.campaign_outlined),
              label: const Text('Announce'),
            )
          : null,
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(orgWallProvider)),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing announced yet',
              subtitle: 'Anything posted here reaches every Rufqa and '
                  'In-Charge at once. Members hear it from their own Circle '
                  'In-Charge.',
            );
          }

          final allPosts = rows.map(WallPost.fromJson).toList();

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
              if (me.isNazim)
                const SliverToBoxAdapter(
                  child: CallbackRequestsTray(),
                ),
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
                        me: me,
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
