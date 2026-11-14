import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

import '../../widgets/callback_requests_tray.dart';

/// The circle's wall.
///
/// Visibility is decided by `wall_select_circle`: the Nazim, this circle's
/// In-Charge, and members of this circle. Posting requires
/// `posted_by = auth.uid()` AND that the wall belongs to the poster's own
/// circle, so a post cannot be planted on another circle's wall.
///
/// Edit and delete arrived with `99t` — before it, `wall_posts` had no UPDATE
/// policy at all, and although DELETE was permitted the screens never offered
/// it. See [wallPostActions] for the shared wiring.
class CircleWallScreen extends ConsumerStatefulWidget {
  const CircleWallScreen({super.key});

  @override
  ConsumerState<CircleWallScreen> createState() => _CircleWallScreenState();
}

class _CircleWallScreenState extends ConsumerState<CircleWallScreen> {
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
    final wallAsync = ref.watch(circleWallProvider);
    final me = watchProfile(ref);

    return Scaffold(
      appBar: const AppHeader(title: 'Wall'),
      // The route guard already keeps everyone but the Circle In-Charge out of
      // `/circle`, so this is belt and braces — but it is the SAME predicate
      // the pocket wall uses and `wall_insert` enforces, which is what stops
      // the three drifting apart the next time one of them is edited.
      floatingActionButton: mayPostToWall(me, 'circle')
          ? FloatingActionButton.extended(
              onPressed: () => _compose(context, ref, me?.circleId),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Post'),
            )
          : null,
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(circleWallProvider)),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing posted yet',
              subtitle:
                  'Share news, reminders or encouragement with your circle. '
                  'Everyone gets a notification.',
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
              if (me?.isCircleIncharge ?? false)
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
                  padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => wallPostTile(
                        context: context,
                        rsvpCacheKey: rsvpKey(filteredPosts.map((p) => p.id)),
                        ref: ref,
                        post: filteredPosts[i],
                        me: me,
                        isScopeIncharge: me?.isCircleIncharge ?? false,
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

  Future<void> _compose(
      BuildContext context, WidgetRef ref, String? circleId) async {
    if (circleId == null) {
      AppFeedback.showInfo(context,
          message: 'You are not in a circle yet, so there is no wall to post '
              'to. Once your join request is approved this will open.');
      return;
    }
    await composeWallPost(
      context: context,
      ref: ref,
      wallType: 'circle',
      scopeId: circleId,
    );
  }
}
