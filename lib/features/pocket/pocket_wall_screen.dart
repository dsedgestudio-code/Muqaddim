import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../providers/wall_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/shimmer_list.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

import '../../widgets/callback_requests_tray.dart';

/// This pocket's wall.
///
/// ⚠️ A NOTICEBOARD, NOT A CONVERSATION — and it did not used to be. `wall_insert`
/// (99d §5) was wider here than on a circle wall: the Bazm In-Charge, the Pocket
/// In-Charge AND any member of the pocket could post, and this screen showed the
/// compose button to all of them. `99u` §3 narrows the policy to the two
/// In-Charges; [mayPostToWall] is what keeps the button in step with it.
///
/// Everyone else receives a post as an announcement and answers it — see the
/// RSVP strip on [WallPostCard].
class PocketWallScreen extends ConsumerStatefulWidget {
  const PocketWallScreen({super.key});

  @override
  ConsumerState<PocketWallScreen> createState() => _PocketWallScreenState();
}

class _PocketWallScreenState extends ConsumerState<PocketWallScreen> {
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
    final wallAsync = ref.watch(myPocketWallProvider);
    final me = watchProfile(ref);

    return Scaffold(
      appBar: const AppHeader(title: 'Pocket Wall'),
      floatingActionButton: mayPostToWall(me, 'pocket')
          ? FloatingActionButton.extended(
              onPressed: () => _compose(context, ref, me?.pocketId),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Post'),
            )
          : null,
      body: wallAsync.when(
        loading: () => const ShimmerList(itemHeight: 120),
        error: (e, _) =>
            ErrorState.fromError(e, () => ref.invalidate(myPocketWallProvider)),
        data: (rows) {
          if (rows.isEmpty) {
            return EmptyState(
              illustration: EmptyStateArt.wall,
              title: 'Nothing posted yet',
              // An empty state that tells a reader to post, on a wall they
              // cannot post to, is a dead end dressed as an invitation.
              subtitle: mayPostToWall(me, 'pocket')
                  ? 'Share news, reminders or a gathering with your pocket. '
                      'Everyone gets a notification.'
                  : 'News and reminders from your In-Charge appear here.',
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
              if (me?.isPocketIncharge ?? false)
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
                        isScopeIncharge: me?.isPocketIncharge ?? false,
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
      BuildContext context, WidgetRef ref, String? pocketId) async {
    if (pocketId == null) {
      AppFeedback.showInfo(context,
          message: 'You are not in a pocket, so there is no wall to post to.');
      return;
    }
    await composeWallPost(
      context: context,
      ref: ref,
      wallType: 'pocket',
      scopeId: pocketId,
    );
  }
}
