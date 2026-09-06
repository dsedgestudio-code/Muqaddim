import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../core/supabase_service.dart';

part 'nudge_provider.g.dart';

/// Nazim nudges — a short message pushed to a group or to one person.
///
/// ⚠️ THIS FEATURE HAD NEVER WORKED, AT EITHER END. Five things in this file
/// disagreed with `99n_nudges.sql`, and every one of them fails silently or
/// loudly enough that the whole feature was dead:
///
/// | was | reality |
/// |---|---|
/// | `.eq('is_read', false)` | **no such column** — it is `read_by uuid[]`. PostgREST answers `42703` and the read failed outright |
/// | `.eq('target_id', uid)` | `target_id` is set only for `target_scope = 'specific'`, so an org-wide nudge could never match |
/// | `sender_name as String` | **no such column**, and a non-null cast |
/// | `send()` omitting `target_scope` | the column is `NOT NULL` with no default — **every send failed** |
/// | `markRead` writing `is_read` | no such column |
///
/// And `role_shell.dart` renders the banner for every In-Charge on every
/// screen, so each of them was running a failing query on every dashboard
/// build.
///
/// The table is the source of truth here and the Dart now matches it. Nothing
/// in the schema changed.
class NudgeEntry {
  final String id;
  final String message;
  final DateTime createdAt;

  /// Who it was aimed at — `all`, `circle_incharges`, `bazm_incharge` or
  /// `specific`. RLS already decides whether this row reaches this reader, so
  /// it is carried for display rather than for filtering.
  final String targetScope;

  const NudgeEntry({
    required this.id,
    required this.message,
    required this.createdAt,
    required this.targetScope,
  });

  factory NudgeEntry.fromJson(Map<String, dynamic> json) => NudgeEntry(
        id: json['id'] as String,
        message: json['message'] as String? ?? '',
        // Every field falls back rather than throwing. A nudge is a banner over
        // somebody's dashboard; one malformed row must not take the screen with
        // it, which is what the old non-null `sender_name` cast would have done
        // had the query ever succeeded.
        createdAt: json['created_at'] == null
            ? DateTime.now()
            : DateTime.parse(json['created_at'] as String),
        targetScope: json['target_scope'] as String? ?? 'all',
      );
}

/// Unread nudges addressed to the signed-in user.
///
/// ⚠️ NO CLIENT-SIDE AUDIENCE FILTER, DELIBERATELY. `nazim_nudges_select`
/// resolves all four scopes in the database — everyone sees `all`, Circle
/// In-Charges see `circle_incharges`, the Bazm In-Charge sees
/// `bazm_incharge`, and `specific` reaches only its `target_id`. Filtering
/// again here would put that rule in a second place where it can drift, and the
/// old `.eq('target_id', ...)` filter is exactly what happened when it did: it
/// silently excluded every group nudge ever sent.
///
/// "Unread" is `NOT (auth.uid() = ANY(read_by))`, expressed as a `not.cs`
/// filter on the array — there is no `is_read` boolean on this table.
@riverpod
Future<List<NudgeEntry>> myNudges(MyNudgesRef ref) async {
  final me = currentUserId;
  if (me == null) return const [];

  final res = await supabase
      .from('nazim_nudges')
      .select('id, message, created_at, target_scope, read_by')
      .not('read_by', 'cs', '{$me}')
      .order('created_at', ascending: false)
      // A ledger — it grows with every nudge ever sent and never shrinks.
      .limit(20);

  return (res as List)
      .map((row) => NudgeEntry.fromJson(row as Map<String, dynamic>))
      .toList();
}

/// Scopes that must name what they are aimed at.
///
/// Mirrors `nudge_entity_needs_target` (patch 137 §3). Sending one of these
/// with a null target is refused by the database, and sending a target with
/// any OTHER scope is refused too — the constraint runs both ways.
bool nudgeScopeNeedsTarget(String scope) =>
    const {'circle', 'bazm', 'pocket', 'specific'}.contains(scope);

/// How many people this nudge would reach, excluding the sender.
///
/// ⚠️ WORTH SHOWING BECAUSE SOME AUDIENCES REACH NOBODY. There is no Bazm
/// In-Charge and nobody in the finance or library departments on the live
/// org today, so those nudges send successfully and notify zero people.
/// Counting server-side rather than here: the client cannot see the profiles
/// it would need to count, and `nudge_audience_count` returns a number and
/// never identities.
@riverpod
Future<int?> nudgeAudienceCount(
  NudgeAudienceCountRef ref, {
  required String scope,
  String? targetId,
}) async {
  if (nudgeScopeNeedsTarget(scope) && targetId == null) return null;
  final n = await supabase.rpc(
    'nudge_audience_count',
    params: {'p_scope': scope, 'p_target': targetId},
  );
  return n as int?;
}

@riverpod
class NudgeActions extends _$NudgeActions {
  @override
  void build() {}

  /// Send a nudge. Nazim only — `nazim_nudges_insert` checks `is_nazim()`.
  ///
  /// [scope] must be one of the eleven the CHECK constraint allows, and
  /// [targetId] is REQUIRED for the four that name something.
  /// `sender_id` is left to the database rather than sent from here.
  ///
  /// ⚠️ SINCE PATCH 140 A NUDGE ALSO NOTIFIES. An AFTER INSERT trigger
  /// resolves the audience and writes `in_app_notifications` rows, which
  /// patch 127 fans out to phones. Before that the feature stored a row and
  /// waited for the recipient to open the app of their own accord — which
  /// is the one thing a nudge exists to not rely on.
  Future<void> send({
    required String message,
    String scope = 'all',
    String? targetId,
  }) async {
    await supabase.from('nazim_nudges').insert({
      // ⚠️ NOT NULL WITH NO DEFAULT. Omitting this is why every send failed.
      'target_scope': scope,
      'message': message,
      // ⚠️ FOUR SCOPES, NOT ONE. Patch 137 added `circle`, `bazm` and
      // `pocket`, and `nudge_entity_needs_target` refuses each of them
      // without an id — this used to attach one for `specific` alone, so
      // every entity-targeted nudge would have been rejected outright.
      if (nudgeScopeNeedsTarget(scope)) 'target_id': targetId,
    });
    ref.invalidate(myNudgesProvider);
  }

  /// Mark one nudge read, for this reader only.
  ///
  /// ⚠️ APPENDS TO AN ARRAY — it does not flip a flag. `read_by` is a
  /// `uuid[]` shared by everyone the nudge reached, so an org-wide nudge is
  /// read by one person and still unread for everybody else. Writing
  /// `is_read: true` (as this used to) would have been wrong even if the
  /// column had existed: it would mark the notice read for the whole
  /// organisation the moment one person saw it.
  ///
  /// Read-then-write rather than an atomic `array_append`, because PostgREST
  /// cannot express one without an RPC and the schema is not being changed.
  /// The race — two devices marking the same nudge at once — costs at worst a
  /// banner that reappears, which is the harmless direction.
  Future<void> markRead(String id) async {
    final me = currentUserId;
    if (me == null) return;

    final row = await supabase
        .from('nazim_nudges')
        .select('read_by')
        .eq('id', id)
        .maybeSingle();
    if (row == null) return;

    final readBy = ((row['read_by'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet()
      ..add(me);

    await supabase
        .from('nazim_nudges')
        .update({'read_by': readBy.toList()}).eq('id', id);

    ref.invalidate(myNudgesProvider);
  }
}
