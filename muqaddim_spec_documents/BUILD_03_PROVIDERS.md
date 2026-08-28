# BUILD_03 — Riverpod Providers

Build all providers after models are complete. Screens depend on providers.

---

## Architecture Pattern

Every provider follows this pattern:
1. `AsyncNotifierProvider` for data that loads from Supabase
2. Optimistic updates: mutate local state immediately, then sync to Supabase
3. Error handling: catch Supabase errors, expose via `AsyncError` state
4. Offline: check connectivity before Supabase calls; queue if offline

```dart
// Standard provider pattern
@riverpod
class ExampleNotifier extends _$ExampleNotifier {
  @override
  Future<List<Example>> build() async {
    return _fetch();
  }

  Future<List<Example>> _fetch() async {
    final data = await supabase.from('examples').select('*').order('created_at');
    return (data as List).map((e) => Example.fromJson(e)).toList();
  }

  Future<void> add(Map<String, dynamic> data) async {
    // Optimistic update
    state = AsyncData([...state.value ?? [], Example.fromJson(data)]);
    try {
      await supabase.from('examples').insert(data);
      ref.invalidateSelf(); // re-fetch for server truth
    } catch (e) {
      state = AsyncError(e, StackTrace.current);
    }
  }
}
```

---

## lib/providers/auth_provider.dart

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import '../models/profile.dart';

part 'auth_provider.g.dart';

// Current Supabase session
@riverpod
Stream<AuthState> authState(AuthStateRef ref) {
  return supabase.auth.onAuthStateChange;
}

// Current user profile — the most important provider in the app
@riverpod
class CurrentProfile extends _$CurrentProfile {
  @override
  Future<Profile?> build() async {
    final user = supabase.auth.currentUser;
    if (user == null) return null;

    final data = await supabase
      .from('profiles')
      .select('*')
      .eq('id', user.id)
      .single();

    return Profile.fromJson(data);
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

// Convenience — throws if no profile (use inside authenticated routes only)
@riverpod
Profile requireProfile(RequireProfileRef ref) {
  return ref.watch(currentProfileProvider).requireValue!;
}
```

---

## lib/providers/connectivity_provider.dart

```dart
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity_provider.g.dart';

@riverpod
Stream<ConnectivityResult> connectivity(ConnectivityRef ref) {
  return Connectivity().onConnectivityChanged;
}

@riverpod
bool isOnline(IsOnlineRef ref) {
  final result = ref.watch(connectivityProvider).valueOrNull;
  return result != null && result != ConnectivityResult.none;
}
```

---

## lib/providers/circles_provider.dart

```dart
// Provides all circles — readable by all authenticated users
@riverpod
class CirclesNotifier extends _$CirclesNotifier {
  @override
  Future<List<Circle>> build() async {
    final data = await supabase.from('circles').select('*').order('name');
    return (data as List).map((e) => Circle.fromJson(e)).toList();
  }

  Future<void> add(String name, String? description) async { /* ... */ }
  Future<void> update(String id, String name, String? description) async { /* ... */ }
  Future<void> delete(String id) async { /* ... */ }
}
```

---

## lib/providers/pockets_provider.dart

```dart
// All pockets — Bazm IC gets all, Circle IC gets their circle only (read), others scoped
@riverpod
class PocketsNotifier extends _$PocketsNotifier {
  @override
  Future<List<Pocket>> build() async {
    final data = await supabase
      .from('pockets')
      .select('*, circles(name)')
      .order('name');
    return (data as List).map((e) => Pocket.fromJson(e)).toList();
  }
  // RLS handles scoping automatically
}
```

---

## lib/providers/members_provider.dart

```dart
// org_members — RLS scopes automatically per role
@riverpod
class MembersNotifier extends _$MembersNotifier {
  @override
  Future<List<OrgMember>> build() async {
    // Join engagement data
    final data = await supabase
      .from('org_members')
      .select('*, member_engagement!left(streak, longest_streak, last_attended)')
      .eq('is_active', true)
      .order('full_name');

    return (data as List).map((e) {
      final engagement = (e['member_engagement'] as List?)?.firstOrNull;
      return OrgMember.fromJson({
        ...e,
        'streak': engagement?['streak'] ?? 0,
        'longest_streak': engagement?['longest_streak'] ?? 0,
        'last_attended': engagement?['last_attended'],
      });
    }).toList();
  }

  Future<void> addPocketMember({
    required String pocketId,
    required String fullName,
    String? phone,
    String? address,
    String? profileId,
  }) async {
    // Optimistic + Supabase insert
    await supabase.from('org_members').insert({
      'pocket_id':   pocketId,
      'member_type': 'pocket',
      'full_name':   fullName,
      'phone':       phone,
      'address':     address,
      'profile_id':  profileId,
    });
    ref.invalidateSelf();
  }
}
```

---

## lib/providers/programs_provider.dart

```dart
@riverpod
class ProgramsNotifier extends _$ProgramsNotifier {
  @override
  Future<List<Program>> build() async {
    final data = await supabase
      .from('programs')
      .select('*, profiles(full_name)')
      .order('held_on', ascending: false);
    return (data as List).map((e) => Program.fromJson(e)).toList();
  }

  // Optimistic add — save to Hive immediately, sync to Supabase
  Future<void> logProgram(Map<String, dynamic> programData) async {
    // 1. Save optimistically to Hive pending queue
    // 2. Show success immediately
    // 3. Sync to Supabase in background
    // See BUILD_15_OFFLINE.md for offline queue implementation
  }
}
```

---

## lib/providers/rudad_provider.dart

```dart
// Unified reports+Rudad provider
@riverpod
class RudadNotifier extends _$RudadNotifier {
  @override
  Future<List<RudadReport>> build() async {
    final data = await supabase
      .from('rudad_reports')
      .select('*, profiles(full_name), circles(name), pockets(name)')
      .order('year', ascending: false)
      .order('month', ascending: false);
    return (data as List).map((e) => RudadReport.fromJson(e)).toList();
  }

  // Check if all 12 monthly Rudad submitted for yearly report
  bool canSubmitYearlyRudad(int year) {
    final reports = state.valueOrNull ?? [];
    final submitted = reports
      .where((r) => r.year == year && r.status != 'draft')
      .map((r) => r.month)
      .toSet();
    return submitted.length == 12;
  }

  Future<void> saveDraft(Map<String, dynamic> data) async { /* ... */ }
  Future<void> submit(String rudadId) async { /* ... */ }
}
```

---

## lib/providers/finance_provider.dart

```dart
@riverpod
class FinanceNotifier extends _$FinanceNotifier {
  @override
  Future<Map<String, dynamic>> build() async {
    // Returns dashboard summary: total donations, total expenses, balance
    final donationsData = await supabase
      .from('donations')
      .select('amount, donated_at, donation_types(name)');

    final expensesData = await supabase
      .from('expenses')
      .select('amount, expense_date, expense_source')
      .eq('submitted_to_finance', true);

    final totalDonations = (donationsData as List)
      .fold(0.0, (sum, d) => sum + (d['amount'] as num).toDouble());
    final totalExpenses = (expensesData as List)
      .fold(0.0, (sum, e) => sum + (e['amount'] as num).toDouble());

    return {
      'total_donations': totalDonations,
      'total_expenses':  totalExpenses,
      'balance':         totalDonations - totalExpenses,
    };
  }
}

@riverpod
class DonationsNotifier extends _$DonationsNotifier {
  @override
  Future<List<Donation>> build() async {
    final data = await supabase
      .from('donations')
      .select('*, profiles(full_name), donation_types(name)')
      .order('donated_at', ascending: false);
    return (data as List).map((e) => Donation.fromJson(e)).toList();
  }

  Future<void> add(Map<String, dynamic> data) async { /* ... */ }
  Future<void> update(String id, Map<String, dynamic> data) async { /* ... */ }
  Future<void> delete(String id) async { /* ... */ }
}
```

---

## lib/providers/books_provider.dart

```dart
@riverpod
class BooksNotifier extends _$BooksNotifier {
  @override
  Future<List<Book>> build() async {
    final data = await supabase
      .from('books_availability')  // use the view
      .select('*')
      .order('title');
    return (data as List).map((e) => Book.fromJson(e)).toList();
  }

  Future<void> add(Map<String, dynamic> data) async { /* ... */ }
  Future<void> update(String id, Map<String, dynamic> data) async { /* ... */ }
  Future<void> delete(String id) async { /* ... */ }
}

@riverpod
class BookLoansNotifier extends _$BookLoansNotifier {
  @override
  Future<List<BookLoan>> build() async {
    final data = await supabase
      .from('book_loans')
      .select('*, books(title)')
      .order('issued_at', ascending: false);
    return (data as List).map((e) => BookLoan.fromJson(e)).toList();
  }

  Future<void> issueLoan(Map<String, dynamic> data) async { /* ... */ }
  Future<void> markReturned(String loanId, DateTime returnedAt) async { /* ... */ }
}
```

---

## lib/providers/gamification_provider.dart

```dart
@riverpod
class GamificationNotifier extends _$GamificationNotifier {
  @override
  Future<MemberEngagement?> build() async {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    if (profile == null) return null;

    final data = await supabase
      .from('member_engagement')
      .select('*')
      .eq('entity_type', 'profile')
      .eq('entity_id', profile.id)
      .maybeSingle();

    return data != null ? MemberEngagement.fromJson(data) : null;
  }
}

// Achievement queue — processes one at a time, prevents stacking
@riverpod
class AchievementQueueNotifier extends _$AchievementQueueNotifier {
  @override
  List<Achievement> build() => [];

  void enqueue(Achievement achievement) {
    state = [...state, achievement];
  }

  void dequeue() {
    if (state.isNotEmpty) {
      state = state.sublist(1);
    }
  }
}
```

---

## lib/providers/announcements_provider.dart

```dart
@riverpod
class AnnouncementsNotifier extends _$AnnouncementsNotifier {
  @override
  Future<List<Announcement>> build() async {
    final data = await supabase
      .from('announcements')
      .select('*, profiles(full_name)')
      .eq('is_active', true)
      .order('created_at', ascending: false);
    return (data as List).map((e) => Announcement.fromJson(e)).toList();
  }
}
```

---

## lib/providers/search_provider.dart

```dart
@riverpod
class SearchNotifier extends _$SearchNotifier {
  @override
  String build() => '';

  void setQuery(String query) => state = query;
  void clear() => state = '';
}

// Filtered members for search — example
@riverpod
List<OrgMember> filteredMembers(FilteredMembersRef ref) {
  final query = ref.watch(searchNotifierProvider).toLowerCase();
  final members = ref.watch(membersNotifierProvider).valueOrNull ?? [];

  if (query.isEmpty) return members;
  return members.where((m) =>
    m.fullName.toLowerCase().contains(query) ||
    (m.phone?.contains(query) ?? false)
  ).toList();
}
```

---

## lib/providers/donation_types_provider.dart

```dart
@riverpod
Future<List<DonationType>> donationTypes(DonationTypesRef ref) async {
  final data = await supabase
    .from('donation_types')
    .select('*')
    .eq('is_active', true)
    .order('sort_order');
  return (data as List).map((e) => DonationType.fromJson(e)).toList();
}
```

---

## Acceptance Criteria

- [ ] All provider files created with `part` directive for code generation
- [ ] Run `dart run build_runner build` — no errors
- [ ] `currentProfileProvider` returns correct profile with all flags
- [ ] `isOnlineProvider` correctly reflects network state
- [ ] `achievementQueueNotifier` processes one achievement at a time
- [ ] No provider directly accesses Supabase without going through the model layer
