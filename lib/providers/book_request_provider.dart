import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/realtime.dart';
import '../core/supabase_service.dart';

part 'book_request_provider.g.dart';

/// A reader asking for a book off the shelf — BUILD_18 items 13 and 42.
///
/// ⚠️ A REQUEST IS NOT A LOAN. `book_loans` records custody of a physical copy
/// and is what `books_availability` subtracts from; this records an intention
/// and must never move a count. See `112_a_reader_may_ask.sql` — the two were
/// deliberately kept apart so that "I would like this" does not take a book
/// off the shelf for everybody else.
class BookRequest {
  final String id;
  final String bookId;
  final String bookTitle;
  final String requesterId;
  final String requesterName;
  final String status;
  final String? note;
  final DateTime createdAt;

  const BookRequest({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.requesterId,
    required this.requesterName,
    required this.status,
    required this.createdAt,
    this.note,
  });

  bool get isPending => status == 'pending';

  factory BookRequest.fromJson(Map<String, dynamic> json) => BookRequest(
        id: json['id'] as String,
        bookId: json['book_id'] as String,
        // The embeds are left joins in practice: a deleted book cascades this
        // row away, but a request read by its own requester before the join
        // resolves must still render rather than throw.
        bookTitle: json['books']?['title'] as String? ?? 'A book',
        requesterId: json['requester_id'] as String,
        requesterName: json['profiles']?['full_name'] as String? ?? 'Someone',
        status: json['status'] as String,
        note: json['note'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

const _select = '*, books(title), profiles(full_name)';

/// What THIS person has asked for. Every role has this, guests included.
@riverpod
Future<List<BookRequest>> myBookRequests(MyBookRequestsRef ref) async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return const [];

  refreshOnChange(ref,
      table: 'book_requests', filter: eqFilter('requester_id', uid));

  final data = await supabase
      .from('book_requests')
      .select(_select)
      .eq('requester_id', uid)
      .order('created_at', ascending: false);
  return (data as List)
      .map((e) => BookRequest.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// The librarian's queue — everything still waiting on a decision.
///
/// Pending only, and therefore self-bounding: a queue that also listed every
/// answered request would grow forever and bury the two rows that need work.
/// Answered requests stay in the table as evidence, and a reader sees their
/// own outcome on their own list.
@riverpod
Future<List<BookRequest>> pendingBookRequests(
    PendingBookRequestsRef ref) async {
  refreshOnChange(ref, table: 'book_requests');

  final data = await supabase
      .from('book_requests')
      .select(_select)
      .eq('status', 'pending')
      .order('created_at');
  return (data as List)
      .map((e) => BookRequest.fromJson(e as Map<String, dynamic>))
      .toList();
}

@riverpod
class BookRequestActions extends _$BookRequestActions {
  @override
  void build() {}

  /// Ask for a book.
  ///
  /// The partial unique index in `112` is what makes a double tap harmless:
  /// the second insert is rejected by the database rather than by a flag on a
  /// screen that may have been rebuilt in between.
  Future<void> request(String bookId, {String? note}) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;

    await supabase.from('book_requests').insert({
      'book_id': bookId,
      'requester_id': uid,
      'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
    });
    ref.invalidate(myBookRequestsProvider);
  }

  /// Change your mind. The only transition a reader owns — see the UPDATE
  /// policy, which admits `withdrawn` and nothing else.
  Future<void> withdraw(String id) async {
    await supabase
        .from('book_requests')
        .update({'status': 'withdrawn'}).eq('id', id);
    ref.invalidate(myBookRequestsProvider);
  }

  /// The librarian's answer. `issued` does NOT create the loan — the In-Charge
  /// still hands over a physical copy through Issue Book, and pretending
  /// otherwise would mark a book as out while it sat on the shelf.
  Future<void> decide(String id, {required bool issued}) async {
    await supabase.from('book_requests').update({
      'status': issued ? 'issued' : 'declined',
      'decided_at': DateTime.now().toUtc().toIso8601String(),
      'decided_by': supabase.auth.currentUser?.id,
    }).eq('id', id);
    ref.invalidate(pendingBookRequestsProvider);
  }
}
