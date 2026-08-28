/// Maps to the `book_loans` table.
///
/// The borrower is polymorphic: [borrowerType] is 'profile' for someone with
/// an app account, or 'org_member' for a pocket member who may have none.
/// That is why [borrowerName] is denormalised onto the row — there is no
/// foreign key to follow, and rule 20 says handle the account-less case
/// everywhere.
///
/// [bookTitle] comes from the embedded `books(title)`; `book_id` is a real
/// foreign key, so `select('*, books(title)')` resolves.
class BookLoan {
  final String id;
  final String bookId;
  final String bookTitle;          // joined
  final String borrowerType;       // 'profile' | 'org_member'
  final String borrowerId;
  final String borrowerName;       // denormalised
  final String issuedBy;
  final DateTime issuedAt;
  final DateTime? dueDate;
  final DateTime? returnedAt;
  final bool isReturned;
  final String? notes;

  const BookLoan({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.borrowerType,
    required this.borrowerId,
    required this.borrowerName,
    required this.issuedBy,
    required this.issuedAt,
    this.dueDate,
    this.returnedAt,
    required this.isReturned,
    this.notes,
  });

  bool get borrowerHasAccount => borrowerType == 'profile';

  /// Display-only. Overdue status shown to a librarian is a UI cue, not an
  /// authorization decision, so a device clock is acceptable here.
  bool get isOverdue =>
    !isReturned && dueDate != null && DateTime.now().isAfter(dueDate!);

  int get daysOnLoan =>
    DateTime.now().difference(issuedAt).inDays;

  /// How late this loan is. Zero when it is not overdue at all, so callers can
  /// render it without checking [isOverdue] first — and so a loan due today
  /// never reads as "0 days late", which would be alarming and wrong.
  int get daysOverdue =>
    isOverdue ? DateTime.now().difference(dueDate!).inDays : 0;

  /// Negative once overdue. Null when the loan has no due date.
  int? get daysUntilDue => dueDate?.difference(DateTime.now()).inDays;

  factory BookLoan.fromJson(Map<String, dynamic> json) => BookLoan(
    id:            json['id'] as String,
    bookId:        json['book_id'] as String,
    bookTitle:     (json['books'] as Map?)?['title'] as String?
                   ?? json['book_title'] as String? ?? '',
    borrowerType:  json['borrower_type'] as String,
    borrowerId:    json['borrower_id'] as String,
    borrowerName:  json['borrower_name'] as String,
    issuedBy:      json['issued_by'] as String,
    issuedAt:      DateTime.parse(json['issued_at'] as String),
    dueDate:       json['due_date'] != null
                   ? DateTime.parse(json['due_date'] as String) : null,
    returnedAt:    json['returned_at'] != null
                   ? DateTime.parse(json['returned_at'] as String) : null,
    isReturned:    (json['is_returned'] as bool?) ?? false,
    notes:         json['notes'] as String?,
  );
}
