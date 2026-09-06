import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/search_query.dart';
import '../models/book.dart';
import '../models/org_member.dart';
import '../models/program.dart';
import 'auth_provider.dart';
import 'collection_provider.dart';
import 'library_provider.dart';
import 'members_provider.dart';
import 'programs_provider.dart';

part 'search_provider.g.dart';

/// The current search query. Filtering happens in Dart over the already-loaded
/// list, so results stay correct offline and cost no round trip.
@riverpod
class SearchNotifier extends _$SearchNotifier {
  @override
  String build() => '';

  void setQuery(String query) => state = query;
  void clear() => state = '';
}

/// Members matching the query, by name or phone.
/// ⚠️ GATED BY ROLE, LIKE THE TWO BELOW. BUILD_18 item 28.
///
/// This and [filteredPrograms] were the only two of the four search providers
/// with no role check at all, while `filteredBooks` and `filteredDonations`
/// two functions down have always had one. RLS still decides which ROWS come
/// back — a Circle In-Charge sees their circle because `om_select_*` says so —
/// but an ordinary member has no reason to be handed a directory of the
/// organisation, and the gate belongs beside the two that already exist.
@riverpod
List<OrgMember> filteredMembers(FilteredMembersRef ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || !profile.canSearchPeople) return const [];

  final query = SearchQuery(ref.watch(searchNotifierProvider));
  final members =
      ref.watch(membersNotifierProvider).valueOrNull ?? const <OrgMember>[];

  return members
      .where((m) => query.matches([m.fullName], phone: m.phone))
      .toList();
}

/// Programs matching the query, by name or the person who logged it.
@riverpod
List<Program> filteredPrograms(FilteredProgramsRef ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || !profile.canSearchPeople) return const [];

  final query = SearchQuery(ref.watch(searchNotifierProvider));
  final programs =
      ref.watch(programsNotifierProvider).valueOrNull ?? const <Program>[];

  return programs
      .where((p) => query.matches([p.name, p.loggedByName]))
      .toList();
}

/// Books matching the query, by title or author. Library Roufka and Nazim only.
///
/// BUILD_16 §1 scopes search by role, and the scoping is done by NOT WATCHING
/// what the caller may not read — a Circle In-Charge never subscribes to the
/// catalogue, so there is nothing to leak even before RLS is asked.
@riverpod
List<Book> filteredBooks(FilteredBooksRef ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || !profile.canViewLibrary) return const [];

  final query = SearchQuery(ref.watch(searchNotifierProvider));
  final books = ref.watch(booksNotifierProvider).valueOrNull ?? const <Book>[];

  return books.where((b) => query.matches([b.title, b.author])).toList();
}

/// Fund donors matching the query. Finance Roufka and Nazim only.
///
/// Scoped to the CURRENT MONTH, which is what `fundForMonth` loads. The
/// collection tables are ledgers — searching every donation ever made would be
/// an unbounded query, and the answer people actually want is "did this month's
/// payment come in".
@riverpod
List<FundEntry> filteredDonations(FilteredDonationsRef ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || !profile.canViewFinance) return const [];

  final now = DateTime.now();
  final query = SearchQuery(ref.watch(searchNotifierProvider));
  final entries =
      ref.watch(fundForMonthProvider(now.year, now.month)).valueOrNull ??
          const <FundEntry>[];

  return entries
      .where((e) => query.matches([e.donorName, e.description]))
      .toList();
}
