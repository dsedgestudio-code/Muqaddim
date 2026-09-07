import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/debounce.dart';
import '../../core/money.dart';
import '../../providers/auth_provider.dart';
import '../../models/profile.dart';
import '../../providers/search_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import 'member_detail_screen.dart';

/// Global search — BUILD_16 §1.
///
/// ⚠️ THE PROVIDERS EXISTED AND NO SCREEN USED THEM. `search_provider.dart` was
/// written in BUILD_03 and imported by nothing, so the app shipped with a search
/// engine and no search box.
///
/// Results are grouped by type and SCOPED BY ROLE, which is enforced by what
/// each provider watches rather than by hiding sections here: a Circle
/// In-Charge's `filteredBooks` returns empty because it never subscribes to the
/// catalogue at all.
///
/// Filtering runs in Dart over already-loaded lists (see `SearchQuery`), so
/// this works with no signal and costs nothing per keystroke.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();

  // Debounced so a fast typist does not rebuild four filtered lists on every
  // keystroke. The filtering itself is local, but the rebuild is not free on
  // the phones this runs on.
  final _debounce = Debouncer();

  @override
  void dispose() {
    _controller.dispose();
    _debounce.dispose();
    super.dispose();
  }

  /// The shell root whose `attendance/:programId` route this viewer may enter,
  /// or null when their role has none.
  ///
  /// Nazim first: an In-Charge who is also the Nazim should land in the org-wide
  /// copy, which is the one whose scope matches what search returned them.
  /// The role's own copy of the attendance screen.
  ///
  /// ⚠️ A BAZM IN-CHARGE GETS `/bazm`, NOT `/pocket` — bugv2 FEAT-B-01.
  ///
  /// This used to send them to `Routes.pocket`, and `isRouteAllowed` confines a
  /// profile to its OWN `dashboardFor` root — which for a Bazm In-Charge is
  /// `/bazm`. `/pocket` is not a shared prefix, so the guard refused it and the
  /// redirect sent them silently back to their dashboard the instant they
  /// tapped a programme in search results. A button that looked live and went
  /// home, with no error and no clue why: the same shape as the `/honours` bug
  /// this file's router already carries a comment about.
  ///
  /// The route under `/bazm` exists (router.dart) and the permission is real —
  /// `can_write_program` admits a Bazm In-Charge for any pocket their Bazm owns
  /// and for their own bazm-scoped gatherings — so sending them there is not a
  /// courtesy, it is where their copy actually lives.
  String? _attendanceRoot(Profile p) {
    if (p.isNazim) return Routes.nazim;
    if (p.isCircleIncharge) return Routes.circle;
    if (p.isBazmIncharge) return Routes.bazm;
    if (p.isPocketIncharge) return Routes.pocket;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return const Scaffold(body: ShimmerList());

    final query = ref.watch(searchNotifierProvider);
    final members = ref.watch(filteredMembersProvider);
    final programs = ref.watch(filteredProgramsProvider);
    final books = ref.watch(filteredBooksProvider);
    final donations = ref.watch(filteredDonationsProvider);

    final hasQuery = query.trim().isNotEmpty;
    final total =
        members.length + programs.length + books.length + donations.length;

    return Scaffold(
      // This screen wore a bare Material `AppBar` with the field as its title —
      // the only screen in the app with no gradient band at all, which is
      // exactly the "shoved together" seam. The field belongs in the header's
      // bottom slot like every other search in the app.
      appBar: AppHeader(
        title: 'Search',
        bottomHeight: HeaderSearchField.height,
        bottom: HeaderSearchField(
          controller: _controller,
          autofocus: true,
          hint: 'Members, programmes, books…',
          onChanged: (v) => _debounce(
              () => ref.read(searchNotifierProvider.notifier).setQuery(v)),
          onClear: hasQuery
              ? () {
                  _controller.clear();
                  // Cancel first: the empty state must appear on the tap,
                  // not one debounce later.
                  _debounce.cancel();
                  ref.read(searchNotifierProvider.notifier).clear();
                }
              : null,
        ),
      ),
      body: !hasQuery
          ? const EmptyState(
              illustration: EmptyStateArt.members,
              title: 'Search the organisation',
              subtitle: 'Members and programmes. Books and donations too, if '
                  'your role covers them.',
            )
          : total == 0
              ? EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'Nothing matches "${query.trim()}"',
                  subtitle: 'Try a shorter query, or part of a phone number.',
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: spaceXL),
                  children: [
                    if (members.isNotEmpty) ...[
                      SectionHeader(title: 'Members  ·  ${members.length}'),
                      for (final m in members)
                        AppCard(
                          title: m.fullName,
                          subtitle: m.phone ?? 'No phone on file',
                          leading: const Icon(Icons.person_outline,
                              color: colorPrimary),
                          // BUILD_18 item 32 — a search result you cannot open
                          // is a search engine that only confirms a spelling.
                          // `MemberDetailScreen` is pushed rather than routed
                          // to for the same reason the rosters push it: it has
                          // no path of its own under any role shell.
                          onTap: () => MemberDetailScreen.open(context, m),
                        ),
                    ],
                    if (programs.isNotEmpty) ...[
                      SectionHeader(title: 'Programmes  ·  ${programs.length}'),
                      for (final p in programs)
                        AppCard(
                          title: p.name,
                          subtitle: '${p.heldOn.day}/${p.heldOn.month}/'
                              '${p.heldOn.year}  ·  ${p.attendance} attended',
                          leading: const Icon(Icons.event_note_outlined,
                              color: colorPrimary),
                          // The attendance sheet lives under each role shell
                          // that owns programmes, so the row leads into the
                          // VIEWER's own copy of it. Roles without one (member,
                          // Rufqa, guest) get an untappable row rather than a
                          // push the router would bounce.
                          onTap: _attendanceRoot(profile) == null
                              ? null
                              : () => context.push(
                                  '${_attendanceRoot(profile)}/attendance/${p.id}'),
                        ),
                    ],
                    if (books.isNotEmpty) ...[
                      SectionHeader(title: 'Books  ·  ${books.length}'),
                      for (final b in books)
                        AppCard(
                          title: b.title,
                          subtitle: b.author ?? 'Unknown author',
                          leading: const Icon(Icons.menu_book_outlined,
                              color: colorPrimary),
                          // Search is a SHARED route, so this list is rendered
                          // for every role — but `/library/...` belongs to the
                          // Library Rufqa, and the router guard bounces
                          // anyone else straight to their dashboard. Only the
                          // holder gets a tappable row; for everyone else the
                          // result still shows, it just does not pretend to
                          // lead somewhere.
                          onTap: profile.isLibraryRoofka
                              ? () => context
                                  .push('${Routes.library}/books/${b.id}')
                              : null,
                        ),
                    ],
                    if (donations.isNotEmpty) ...[
                      SectionHeader(
                          title: 'Fund this month  ·  ${donations.length}'),
                      for (final d in donations)
                        AppCard(
                          title: d.donorName,
                          subtitle: d.description ?? 'Fund donation',
                          trailingText: pkr(d.amount),
                          leading: const Icon(Icons.volunteer_activism_outlined,
                              color: colorPrimary),
                        ),
                    ],
                  ],
                ),
    );
  }
}
