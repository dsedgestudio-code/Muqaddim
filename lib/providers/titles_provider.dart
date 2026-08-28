import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/supabase_service.dart';
import '../models/ceremonial_title.dart';

part 'titles_provider.g.dart';

/// Ceremonial titles and who holds them.
///
/// Titles are DISPLAY ONLY — holding one grants nothing (see [CeremonialTitle]).
/// Authority comes from `role` and the In-Charge flags, never from here.
///
/// ⚠️ These two tables were unreachable until `99a_build08_gaps.sql`. They had
/// RLS enabled with zero policies, which in PostgreSQL is deny-all rather than
/// allow-all, so every query returned an empty list with no error. Run that
/// patch or nothing below works — silently.

/// The title vocabulary. Readable by every signed-in user; only Nazim edits it.
@riverpod
Future<List<CeremonialTitle>> ceremonialTitles(CeremonialTitlesRef ref) async {
  final data =
      await supabase.from('ceremonial_titles').select('*').order('name');
  return (data as List)
      .map((e) => CeremonialTitle.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Titles held by one org member.
///
/// `member_title_assignments` has a real foreign key to `ceremonial_titles`, so
/// unlike `member_engagement` this one PostgREST can embed directly.
@riverpod
Future<List<CeremonialTitle>> memberTitles(
    MemberTitlesRef ref, String orgMemberId) async {
  final data = await supabase
      .from('member_title_assignments')
      .select('ceremonial_titles(*)')
      .eq('entity_type', 'org_member')
      .eq('entity_id', orgMemberId);

  return (data as List)
      .map((e) => (e as Map<String, dynamic>)['ceremonial_titles'])
      .whereType<Map<String, dynamic>>()
      .map(CeremonialTitle.fromJson)
      .toList();
}

@riverpod
class TitleActions extends _$TitleActions {
  @override
  void build() {}

  /// Give a member a title.
  ///
  /// `may_title_entity()` decides whether this caller has authority over this
  /// member — Bazm over pocket members, Circle IC over their own circle's.
  /// A wrong id fails at the database, not here.
  ///
  /// `assigned_by` must be the caller: `mta_write`'s WITH CHECK rejects any
  /// other value, so the credit on a title cannot be forged.
  Future<void> assign({
    required String titleId,
    required String orgMemberId,
  }) async {
    await supabase.from('member_title_assignments').insert({
      'title_id': titleId,
      'entity_type': 'org_member',
      'entity_id': orgMemberId,
      'assigned_by': currentUserId,
    });
    ref.invalidate(memberTitlesProvider(orgMemberId));
  }

  /// Take a title back. Keyed by (title, member) rather than the assignment id,
  /// which is what the UNIQUE constraint on the table makes unambiguous.
  Future<void> remove({
    required String titleId,
    required String orgMemberId,
  }) async {
    await supabase
        .from('member_title_assignments')
        .delete()
        .eq('title_id', titleId)
        .eq('entity_type', 'org_member')
        .eq('entity_id', orgMemberId);
    ref.invalidate(memberTitlesProvider(orgMemberId));
  }
}
