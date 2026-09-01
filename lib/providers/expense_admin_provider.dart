import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/expense.dart';
import '../models/program.dart';
import 'zakat_provider.dart';

part 'expense_admin_provider.g.dart';

/// The Finance side of expenses: reviewing, correcting, flagging, and logging
/// Finance's own entries.
///
/// What Finance can reach is decided entirely by `exp_select_finance` — every
/// source EXCEPT unsubmitted pocket rows. So nothing here filters by source to
/// enforce a rule; the filters below are the user's, not the policy's.
///
/// `exp_update_scoped` lets Finance edit any row it can see, which is wider
/// than the other roles get and is the point of the job: "reviews expense
/// entries, adds missing descriptions, flags unusual entries for Nazim".

/// Categories, from the seeded `expense_categories` table.
///
/// A table rather than a Dart list because the Nazim can add and retire them,
/// and because the monthly report groups outflow by category — a hardcoded list
/// would drift from what is actually on the rows.
@riverpod
Future<List<String>> expenseCategories(ExpenseCategoriesRef ref) async {
  final data = await supabase
      .from('expense_categories')
      .select('name')
      .eq('is_active', true)
      .order('name');
  return (data as List)
      .map((e) => (e as Map<String, dynamic>)['name'] as String)
      .toList();
}

/// Expenses for one accounting period.
///
/// Filtered on `month`/`year`, not on `expense_date` — an expense incurred in
/// December and recorded in January belongs to December's books, and the two
/// columns exist precisely so they can differ.
@riverpod
Future<List<Expense>> expensesForPeriod(
    ExpensesForPeriodRef ref, int year, int month) async {
  // ⚠️ THE FK HINT IS LOAD-BEARING. `profiles!expenses_logged_by_fkey`, not
  // a bare `profiles`.
  //
  // `expenses` has TWO foreign keys to `profiles`: `logged_by` (00_schema) and
  // `reviewed_by_bazm` (added by 99e_finance). PostgREST cannot guess which one
  // a bare `profiles(full_name)` embed means, so it refuses the whole request
  // with PGRST201 — "could not embed because more than one relationship was
  // found". The query does not return partial data; it fails outright, which is
  // why BOTH the Finance expenses screen and the Nazim's overlay of it showed
  // "That did not load" for every month.
  //
  // It worked until 99e added the second key, which is the nastiest shape this
  // bug comes in: a schema patch silently breaks a Dart query that was correct
  // when it was written, and nothing in the analyzer or the tests can see it.
  // `tasks_provider` carries the same hint for the same reason.
  //
  // `programs(name)` needs no hint — `linked_program_id` is the only FK from
  // expenses to programs.
  final data = await supabase
      .from('expenses')
      .select('*, profiles!expenses_logged_by_fkey(full_name), programs(name)')
      .eq('year', year)
      .eq('month', month)
      .order('expense_date', ascending: false);
  return (data as List)
      .map((e) => Expense.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// One expense, for its detail screen.
///
/// Fetched by id rather than handed down through GoRouter's `extra`, so the
/// screen survives a deep link and a process restart — `extra` does not.
///
/// Same FK hint as above, for the same reason: `expenses` has two foreign keys
/// to `profiles` and a bare embed makes PostgREST reject the WHOLE request.
/// The Bazm reviewer's NAME is deliberately not embedded — a second
/// `profiles!expenses_reviewed_by_bazm_fkey` would double the join cost of a
/// single-row read to display a name the detail screen states as a role
/// ("Reviewed by the Bazm In-Charge"), which is the fact that carries the
/// accountability. `maybeSingle`, not `single`: a deleted expense must render
/// "not found", not throw.
@riverpod
Future<Expense?> expenseById(Ref ref, String id) async {
  final data = await supabase
      .from('expenses')
      .select('*, profiles!expenses_logged_by_fkey(full_name), programs(name)')
      .eq('id', id)
      .maybeSingle();
  if (data == null) return null;
  return Expense.fromJson(data);
}

/// The split lines behind one expense.
@riverpod
Future<List<ExpenseSplit>> expenseSplits(
    ExpenseSplitsRef ref, String expenseId) async {
  final data = await supabase
      .from('expense_splits')
      .select('*')
      .eq('expense_id', expenseId);
  return (data as List)
      .map((e) => ExpenseSplit.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Programs held in one month, for the "link to a program" picker.
@riverpod
Future<List<Program>> programsInMonth(
    ProgramsInMonthRef ref, int year, int month) async {
  final from = DateTime(year, month, 1);
  final to = DateTime(year, month + 1, 1);

  final data = await supabase
      .from('programs')
      .select('*, profiles(full_name)')
      .gte('held_on', from.toIso8601String().split('T').first)
      .lt('held_on', to.toIso8601String().split('T').first)
      .order('held_on');
  return (data as List)
      .map((e) => Program.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// A split line as the form holds it, before it has an id.
class SplitDraft {
  final String category;
  final double amount;
  final String? description;

  const SplitDraft({
    required this.category,
    required this.amount,
    this.description,
  });
}

/// Whether a set of split lines reconciles against the parent amount.
///
/// Compared to the paisa rather than exactly: the column is NUMERIC(10,2) and
/// the form parses doubles, so 33.33 × 3 against 100.00 must not be rejected
/// for a rounding error nobody can see. Anything above half a paisa is a real
/// mismatch and the form refuses it — an unreconciled split is a silent hole in
/// the category breakdown the monthly report is built from.
bool splitsReconcile(double total, Iterable<SplitDraft> splits) {
  final sum = splits.fold<double>(0, (t, s) => t + s.amount);
  return (sum - total).abs() < 0.005;
}

@riverpod
class ExpenseAdminActions extends _$ExpenseAdminActions {
  @override
  void build() {}

  /// Log an expense Finance itself is recording.
  ///
  /// `expense_source: 'finance_direct'` and `submitted_to_finance: true` — the
  /// entry originates AT Finance, so there is no branch to submit it from and
  /// nothing upstream to wait for. `exp_select_finance` would show it either
  /// way, but leaving the flag false would misreport it as pending forever.
  Future<void> logDirectExpense({
    required double amount,
    required String description,
    required String category,
    required int year,
    required int month,
    DateTime? date,
    String? linkedProgramId,
    List<SplitDraft> splits = const [],
    bool flagForNazim = false,
    String? flagNote,
    String? notes,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    final row = await supabase
        .from('expenses')
        .insert({
          'expense_source': 'finance_direct',
          'logged_by': me,
          'amount': amount,
          'description': description,
          'category': category,
          'year': year,
          'month': month,
          'expense_date':
              (date ?? DateTime.now()).toIso8601String().split('T').first,
          'submitted_to_finance': true,
          'submitted_at': DateTime.now().toIso8601String(),
          'linked_program_id': linkedProgramId,
          'is_split': splits.isNotEmpty,
          'flagged_for_nazim': flagForNazim,
          'flagged_note': flagForNazim ? flagNote : null,
          'notes': notes,
        })
        .select('id')
        // ⚠️ maybeSingle, NOT single. `105`'s BEFORE INSERT trigger redirects a
        // Markaz-category expense into `markaz_submissions` and returns NULL,
        // so NO expense row is written and PostgREST returns nothing.
        // `.single()` treats that as a fault and throws PGRST116, which would
        // have shown the Finance Roofka an error for a save that had in fact
        // succeeded — the same shape as the RSVP `.upsert()` bug: a database
        // behaviour the client was never told about.
        .maybeSingle();

    if (row == null) {
      // Redirected. There is no expense to attach splits to, and a submission
      // to the centre is a single payment rather than something split across
      // categories — the form disables splitting for this category.
      ref.invalidate(markazSubmissionsProvider);
      ref.invalidate(expensesForPeriodProvider(year, month));
      return;
    }

    await _writeSplits(row['id'] as String, splits);
    ref.invalidate(expensesForPeriodProvider(year, month));
  }

  /// Correct an existing entry. Finance may edit any row it can see.
  Future<void> updateExpense({
    required Expense expense,
    required Map<String, dynamic> patch,
    List<SplitDraft>? splits,
  }) async {
    await supabase.from('expenses').update({
      ...patch,
      if (splits != null) 'is_split': splits.isNotEmpty,
    }).eq('id', expense.id);

    if (splits != null) {
      // Replaced wholesale rather than diffed: a split is a small set of lines
      // edited as one thing, and reconciling a per-line diff against the parent
      // total is more code than deleting four rows.
      await supabase
          .from('expense_splits')
          .delete()
          .eq('expense_id', expense.id);
      await _writeSplits(expense.id, splits);
      ref.invalidate(expenseSplitsProvider(expense.id));
    }

    ref.invalidate(expensesForPeriodProvider(expense.year, expense.month));
    // Moving an entry between periods empties the old one too.
    final newMonth = patch['month'] as int?;
    final newYear = patch['year'] as int?;
    if (newMonth != null || newYear != null) {
      ref.invalidate(expensesForPeriodProvider(
          newYear ?? expense.year, newMonth ?? expense.month));
    }
  }

  /// Raise or clear the Nazim's attention flag.
  ///
  /// Separate from [updateExpense] because it is the one edit Finance makes
  /// WITHOUT changing the entry — the figures stay as the branch filed them,
  /// and only the question is added.
  Future<void> setFlag({
    required Expense expense,
    required bool flagged,
    String? note,
  }) async {
    await supabase.from('expenses').update({
      'flagged_for_nazim': flagged,
      'flagged_note': flagged ? note : null,
    }).eq('id', expense.id);
    ref.invalidate(expensesForPeriodProvider(expense.year, expense.month));
  }

  Future<void> deleteExpense(Expense expense) async {
    await supabase.from('expenses').delete().eq('id', expense.id);
    ref.invalidate(expensesForPeriodProvider(expense.year, expense.month));
  }

  Future<void> _writeSplits(String expenseId, List<SplitDraft> splits) async {
    if (splits.isEmpty) return;
    await supabase.from('expense_splits').insert([
      for (final s in splits)
        {
          'expense_id': expenseId,
          'category': s.category,
          'amount': s.amount,
          'description': s.description,
        },
    ]);
  }
}

/// Every expense Finance has flagged for the Nazim's attention.
///
/// ⚠️ BUILD_18 item 36 — THE FLAG WAS WRITE-ONLY. `flagged_for_nazim` is set
/// from the expense form and the expense card, rendered on the expense detail
/// screen, and **read by no screen the Nazim has**. So the answer to "how does
/// the Nazim flag for the Nazim" is that they never did: Finance raises the
/// flag, and until this provider existed nobody was on the other end of it.
/// Built at one end and connected at neither — the same shape as the audit log
/// that shipped on no route.
///
/// Unbounded is safe here and nowhere else in `expenses`: this is filtered to
/// flagged rows, which are by nature a handful, and a Nazim with a hundred of
/// them has a problem no pagination would fix. Ordered newest first because a
/// flag is a request for a decision.
@riverpod
Future<List<Expense>> flaggedExpenses(Ref ref) async {
  final data = await supabase
      .from('expenses')
      .select('*, profiles!expenses_logged_by_fkey(full_name), programs(name)')
      .eq('flagged_for_nazim', true)
      .order('expense_date', ascending: false)
      .limit(200);
  return (data as List)
      .map((e) => Expense.fromJson(e as Map<String, dynamic>))
      .toList();
}
