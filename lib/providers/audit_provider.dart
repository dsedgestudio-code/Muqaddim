import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/paged.dart';
import '../core/supabase_service.dart';

part 'audit_provider.g.dart';

/// A single row in the audit log.
class AuditEntry {
  final String id;
  final String actorName;
  final String action;
  final String targetDescription;
  final DateTime createdAt;

  /// BUILD_18 item 33 — the row summarises, the drill-down has to be able to
  /// answer "what exactly changed". These three were parsed and thrown away.
  final String? targetTable;
  final String? targetId;
  final Map<String, dynamic> details;

  const AuditEntry({
    required this.id,
    required this.actorName,
    required this.action,
    required this.targetDescription,
    required this.createdAt,
    this.targetTable,
    this.targetId,
    this.details = const {},
  });

  factory AuditEntry.fromJson(Map<String, dynamic> json) {
    final details = json['details'];
    return AuditEntry(
      id: json['id'] as String,
      actorName: json['profiles']?['full_name'] as String? ?? 'Unknown',
      action: json['action'] as String,
      targetDescription: _describe(json),
      createdAt: DateTime.parse(json['created_at'] as String),
      targetTable: json['target_table'] as String?,
      targetId: json['target_id']?.toString(),
      // `details` is JSONB and may legitimately be null, a scalar, or a list.
      // Only a map has key/value pairs worth rendering; anything else becomes
      // an empty map so the sheet falls back to the summary line.
      details: details is Map
          ? details.map((k, v) => MapEntry(k.toString(), v))
          : const {},
    );
  }
}

/// What the row was ABOUT, in one line.
///
/// ⚠️ There is no `target_description` column — the model used to read one and
/// therefore always got the empty string, so every entry rendered as
/// "role_change — " with nothing after the dash. `audit_log` stores
/// `target_table`, `target_id` and a JSONB `details`, and the useful words are
/// in `details`. This picks the ones worth showing and falls back to the table
/// name rather than to nothing.
String _describe(Map<String, dynamic> json) {
  final details = json['details'];
  if (details is Map) {
    for (final key in const [
      'scope_name',
      'target_name',
      'full_name',
      'name',
      'reason',
    ]) {
      final v = details[key];
      if (v is String && v.isNotEmpty) return v;
    }
    // Budget rows carry figures rather than a name.
    final from = details['from'] ?? details['previous_amount'];
    final to = details['to'] ?? details['amount'];
    if (to != null) return from == null ? '$to' : '$from → $to';
  }
  return (json['target_table'] as String?) ?? '';
}

/// `role_assigned` → "Role assigned". `champion_title_conferred` → "Champion
/// title conferred".
///
/// Generic formatting, not a lookup table keyed on every action string a SQL
/// trigger has ever written — `_AuditDetailSheet._label` makes the same call
/// for `details` keys, for the same reason: a new action added in SQL (there
/// are eleven and counting — role, rank, activation, budgets, month close,
/// Rudad, titles) renders as a readable sentence with no Dart change, instead
/// of the raw snake_case the screen used to show verbatim.
String describeAuditAction(String action) {
  final words = action.replaceAll('_', ' ').trim();
  if (words.isEmpty) return action;
  return words[0].toUpperCase() + words.substring(1);
}

/// The audit log, newest first, one page at a time.
///
/// A notifier rather than a plain future so the screen can reach the end of the
/// list and pull the next page — `audit_log` is a ledger that grows with time
/// and never shrinks, so it must be bounded (see `core/paged.dart`).
@riverpod
class AuditLog extends _$AuditLog {
  @override
  Future<Paged<AuditEntry>> build({String filter = 'all'}) =>
      firstPage(_fetch, AuditEntry.fromJson);

  Future<List<Object?>> _fetch(int from, int to) async {
    var query = supabase.from('audit_log').select('*, profiles(full_name)');
    // A filter value is one or more real `action` strings joined with a
    // comma — see `AuditLogScreen._filters`. Several actions share a category
    // a Nazim would actually go looking for ("Active status" is both
    // `profile_deactivated` and `profile_reactivated`), so this is `.eq` for
    // the common single-action case and `.inFilter` for the rest rather than
    // one round trip per action.
    if (filter != 'all') {
      final actions = filter.split(',');
      query = actions.length == 1
          ? query.eq('action', actions.single)
          : query.inFilter('action', actions);
    }
    return await query.order('created_at', ascending: false).range(from, to);
  }

  /// Pull the next page. A no-op when everything is loaded.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      state = AsyncData(await nextPage(current, _fetch, AuditEntry.fromJson));
    } catch (_) {
      // ⚠️ NO RETHROW. This used to rethrow after resetting the flag, and the
      // only caller is a scroll listener that does not await — so a failed page
      // became an UNHANDLED ASYNC ERROR with no UI attached to it. The list
      // simply stops growing, which is the honest outcome, and scrolling again
      // retries because the flag is cleared.
      state = AsyncData(current.copyWith(isLoadingMore: false));
    }
  }
}

/// Audit rows for CSV. Header first — `exportCsv` requires it.
List<List<Object?>> auditCsvRows(List<AuditEntry> entries) => [
      ['When', 'Who', 'Action', 'Target'],
      for (final e in entries)
        [
          e.createdAt.toIso8601String(),
          e.actorName,
          e.action,
          e.targetDescription,
        ],
    ];
