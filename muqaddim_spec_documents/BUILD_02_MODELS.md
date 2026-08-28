# BUILD_02 — Dart Models

Build all models before touching providers or screens.
Each model maps exactly to a Supabase table. Use `fromJson` factory constructors.
No business logic in models — that belongs in providers.

---

## lib/models/profile.dart

```dart
import 'package:flutter/foundation.dart';

class Profile {
  final String id;
  final String fullName;
  final String? phone;
  final String role;             // 'nazim' | 'roofka'
  final bool isCircleIncharge;
  final bool isBazmIncharge;
  final bool isPocketIncharge;
  final String department;       // 'general' | 'finance' | 'library'
  final String? circleId;
  final String? pocketId;
  final DateTime createdAt;

  const Profile({
    required this.id,
    required this.fullName,
    this.phone,
    required this.role,
    required this.isCircleIncharge,
    required this.isBazmIncharge,
    required this.isPocketIncharge,
    required this.department,
    this.circleId,
    this.pocketId,
    required this.createdAt,
  });

  // ── Computed flags ────────────────────────────────────────────
  bool get isNazim          => role == 'nazim';
  bool get isRoofka         => role == 'roofka';
  bool get isFinanceRoofka  => department == 'finance';
  bool get isLibraryRoofka  => department == 'library';

  // Can submit Rudad?
  bool get canSubmitRudad =>
    isNazim || isCircleIncharge || isBazmIncharge || isPocketIncharge;

  // Can view Finance screens?
  bool get canViewFinance => isNazim || isFinanceRoofka;

  // Can view Library screens?
  bool get canViewLibrary => isNazim || isLibraryRoofka;

  // Can manage circle members?
  bool get canManageCircleMembers => isNazim || isCircleIncharge;

  // Can manage pocket members?
  bool get canManagePocketMembers => isNazim || isBazmIncharge || isPocketIncharge;

  // Has any leadership role?
  bool get isAnyIncharge =>
    isCircleIncharge || isBazmIncharge || isPocketIncharge;

  // Regular member (circle, no leadership role)
  bool get isRegularMember =>
    isRoofka && !isAnyIncharge && !isFinanceRoofka && !isLibraryRoofka;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id:                  json['id'] as String,
    fullName:            json['full_name'] as String,
    phone:               json['phone'] as String?,
    role:                json['role'] as String,
    isCircleIncharge:    (json['is_circle_incharge'] as bool?) ?? false,
    isBazmIncharge:      (json['is_bazm_incharge'] as bool?) ?? false,
    isPocketIncharge:    (json['is_pocket_incharge'] as bool?) ?? false,
    department:          (json['department'] as String?) ?? 'general',
    circleId:            json['circle_id'] as String?,
    pocketId:            json['pocket_id'] as String?,
    createdAt:           DateTime.parse(json['created_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id':                 id,
    'full_name':          fullName,
    'phone':              phone,
    'role':               role,
    'is_circle_incharge': isCircleIncharge,
    'is_bazm_incharge':   isBazmIncharge,
    'is_pocket_incharge': isPocketIncharge,
    'department':         department,
    'circle_id':          circleId,
    'pocket_id':          pocketId,
  };
}
```

---

## lib/models/org_member.dart

Unified model for both circle members and pocket members.

```dart
class OrgMember {
  final String id;
  final String? profileId;       // NULL for pocket members without app accounts
  final String memberType;       // 'circle' | 'pocket'
  final String? circleId;
  final String? pocketId;
  final String fullName;
  final String? phone;
  final String? address;
  final DateTime? joinedDate;
  final bool isActive;
  final String? notes;
  // Engagement (joined from member_engagement)
  final int streak;
  final int longestStreak;
  final DateTime? lastAttended;

  const OrgMember({
    required this.id,
    this.profileId,
    required this.memberType,
    this.circleId,
    this.pocketId,
    required this.fullName,
    this.phone,
    this.address,
    this.joinedDate,
    required this.isActive,
    this.notes,
    this.streak = 0,
    this.longestStreak = 0,
    this.lastAttended,
  });

  bool get isPocketMember  => memberType == 'pocket';
  bool get isCircleMember  => memberType == 'circle';
  bool get hasAppAccount   => profileId != null;

  factory OrgMember.fromJson(Map<String, dynamic> json) => OrgMember(
    id:            json['id'] as String,
    profileId:     json['profile_id'] as String?,
    memberType:    json['member_type'] as String,
    circleId:      json['circle_id'] as String?,
    pocketId:      json['pocket_id'] as String?,
    fullName:      json['full_name'] as String,
    phone:         json['phone'] as String?,
    address:       json['address'] as String?,
    joinedDate:    json['joined_date'] != null
                   ? DateTime.parse(json['joined_date'] as String) : null,
    isActive:      (json['is_active'] as bool?) ?? true,
    notes:         json['notes'] as String?,
    streak:        (json['streak'] as int?) ?? 0,
    longestStreak: (json['longest_streak'] as int?) ?? 0,
    lastAttended:  json['last_attended'] != null
                   ? DateTime.parse(json['last_attended'] as String) : null,
  );
}
```

---

## lib/models/circle.dart

```dart
class Circle {
  final String id;
  final String name;
  final String? description;
  final DateTime createdAt;

  const Circle({
    required this.id,
    required this.name,
    this.description,
    required this.createdAt,
  });

  factory Circle.fromJson(Map<String, dynamic> json) => Circle(
    id:          json['id'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/pocket.dart

```dart
class Pocket {
  final String id;
  final String circleId;
  final String circleName;    // joined for display
  final String name;
  final String? description;
  final int memberCount;      // joined for display
  final DateTime createdAt;

  const Pocket({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.name,
    this.description,
    this.memberCount = 0,
    required this.createdAt,
  });

  factory Pocket.fromJson(Map<String, dynamic> json) => Pocket(
    id:          json['id'] as String,
    circleId:    json['circle_id'] as String,
    circleName:  (json['circles'] as Map?)?['name'] as String? ?? '',
    name:        json['name'] as String,
    description: json['description'] as String?,
    memberCount: (json['member_count'] as int?) ?? 0,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/program.dart

```dart
class Program {
  final String id;
  final String? circleId;
  final String? pocketId;
  final String loggedBy;
  final String loggedByName;   // joined
  final String? rudadId;
  final String name;
  final DateTime heldOn;
  final int attendance;
  final String? notes;
  final DateTime createdAt;

  const Program({
    required this.id,
    this.circleId,
    this.pocketId,
    required this.loggedBy,
    required this.loggedByName,
    this.rudadId,
    required this.name,
    required this.heldOn,
    required this.attendance,
    this.notes,
    required this.createdAt,
  });

  bool get isPocketProgram  => pocketId != null;
  bool get isCircleProgram  => circleId != null;

  factory Program.fromJson(Map<String, dynamic> json) => Program(
    id:           json['id'] as String,
    circleId:     json['circle_id'] as String?,
    pocketId:     json['pocket_id'] as String?,
    loggedBy:     json['logged_by'] as String,
    loggedByName: (json['profiles'] as Map?)?['full_name'] as String? ?? '',
    rudadId:      json['rudad_id'] as String?,
    name:         json['name'] as String,
    heldOn:       DateTime.parse(json['held_on'] as String),
    attendance:   (json['attendance'] as int?) ?? 0,
    notes:        json['notes'] as String?,
    createdAt:    DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/rudad_report.dart

Unified model — this is both the Rudad canvas report and the org reporting system.

```dart
class RudadReport {
  final String id;
  final String reportType;      // 'circle' | 'pocket' | 'bazm_summary'
  final String submittedBy;
  final String submittedByName; // joined
  final String? circleId;
  final String? circleName;
  final String? pocketId;
  final String? pocketName;
  final int month;
  final int year;
  final Map<String, dynamic>? canvasData;
  final String status;          // 'draft' | 'submitted' | 'seen'
  final bool isAutoAggregated;
  final DateTime? submittedAt;
  final DateTime createdAt;
  // Computed from programs join
  final int programCount;
  final int totalAttendance;

  const RudadReport({
    required this.id,
    required this.reportType,
    required this.submittedBy,
    required this.submittedByName,
    this.circleId,
    this.circleName,
    this.pocketId,
    this.pocketName,
    required this.month,
    required this.year,
    this.canvasData,
    required this.status,
    required this.isAutoAggregated,
    this.submittedAt,
    required this.createdAt,
    this.programCount = 0,
    this.totalAttendance = 0,
  });

  bool get isDraft     => status == 'draft';
  bool get isSubmitted => status == 'submitted';
  bool get isSeen      => status == 'seen';

  String get periodLabel => '$month/$year';

  factory RudadReport.fromJson(Map<String, dynamic> json) => RudadReport(
    id:                json['id'] as String,
    reportType:        json['report_type'] as String,
    submittedBy:       json['submitted_by'] as String,
    submittedByName:   (json['profiles'] as Map?)?['full_name'] as String? ?? '',
    circleId:          json['circle_id'] as String?,
    circleName:        (json['circles'] as Map?)?['name'] as String?,
    pocketId:          json['pocket_id'] as String?,
    pocketName:        (json['pockets'] as Map?)?['name'] as String?,
    month:             json['month'] as int,
    year:              json['year'] as int,
    canvasData:        json['canvas_data'] as Map<String, dynamic>?,
    status:            json['status'] as String,
    isAutoAggregated:  (json['is_auto_aggregated'] as bool?) ?? false,
    submittedAt:       json['submitted_at'] != null
                       ? DateTime.parse(json['submitted_at'] as String) : null,
    createdAt:         DateTime.parse(json['created_at'] as String),
    programCount:      (json['program_count'] as int?) ?? 0,
    totalAttendance:   (json['total_attendance'] as int?) ?? 0,
  );
}
```

---

## lib/models/expense.dart

```dart
class Expense {
  final String id;
  final String expenseSource;    // 'circle' | 'pocket' | 'bazm' | 'nazim'
  final String loggedBy;
  final String loggedByName;
  final String? circleId;
  final String? pocketId;
  final double amount;
  final String description;
  final String? category;
  final DateTime expenseDate;
  final bool submittedToFinance;
  final DateTime? submittedAt;
  final String? notes;
  final DateTime createdAt;

  const Expense({
    required this.id,
    required this.expenseSource,
    required this.loggedBy,
    required this.loggedByName,
    this.circleId,
    this.pocketId,
    required this.amount,
    required this.description,
    this.category,
    required this.expenseDate,
    required this.submittedToFinance,
    this.submittedAt,
    this.notes,
    required this.createdAt,
  });

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id:                   json['id'] as String,
    expenseSource:        json['expense_source'] as String,
    loggedBy:             json['logged_by'] as String,
    loggedByName:         (json['profiles'] as Map?)?['full_name'] as String? ?? '',
    circleId:             json['circle_id'] as String?,
    pocketId:             json['pocket_id'] as String?,
    amount:               (json['amount'] as num).toDouble(),
    description:          json['description'] as String,
    category:             json['category'] as String?,
    expenseDate:          DateTime.parse(json['expense_date'] as String),
    submittedToFinance:   (json['submitted_to_finance'] as bool?) ?? false,
    submittedAt:          json['submitted_at'] != null
                          ? DateTime.parse(json['submitted_at'] as String) : null,
    notes:                json['notes'] as String?,
    createdAt:            DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/donation.dart

```dart
class Donation {
  final String id;
  final String loggedBy;
  final String loggedByName;
  final String donationTypeId;
  final String donationTypeName;
  final String donorName;
  final double amount;
  final String? notes;
  final DateTime donatedAt;
  final DateTime createdAt;

  const Donation({
    required this.id,
    required this.loggedBy,
    required this.loggedByName,
    required this.donationTypeId,
    required this.donationTypeName,
    required this.donorName,
    required this.amount,
    this.notes,
    required this.donatedAt,
    required this.createdAt,
  });

  factory Donation.fromJson(Map<String, dynamic> json) => Donation(
    id:               json['id'] as String,
    loggedBy:         json['logged_by'] as String,
    loggedByName:     (json['profiles'] as Map?)?['full_name'] as String? ?? '',
    donationTypeId:   json['donation_type_id'] as String,
    donationTypeName: (json['donation_types'] as Map?)?['name'] as String? ?? '',
    donorName:        json['donor_name'] as String,
    amount:           (json['amount'] as num).toDouble(),
    notes:            json['notes'] as String?,
    donatedAt:        DateTime.parse(json['donated_at'] as String),
    createdAt:        DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/donation_type.dart

```dart
class DonationType {
  final String id;
  final String name;
  final String? description;
  final bool isActive;
  final int sortOrder;

  const DonationType({
    required this.id,
    required this.name,
    this.description,
    required this.isActive,
    required this.sortOrder,
  });

  factory DonationType.fromJson(Map<String, dynamic> json) => DonationType(
    id:          json['id'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    isActive:    (json['is_active'] as bool?) ?? true,
    sortOrder:   (json['sort_order'] as int?) ?? 0,
  );
}
```

---

## lib/models/book.dart

```dart
class Book {
  final String id;
  final String title;
  final String? author;
  final int totalCopies;
  final int copiesOnLoan;
  final int copiesAvailable;
  final String? description;
  final DateTime createdAt;

  const Book({
    required this.id,
    required this.title,
    this.author,
    required this.totalCopies,
    required this.copiesOnLoan,
    required this.copiesAvailable,
    this.description,
    required this.createdAt,
  });

  bool get hasAvailableCopies => copiesAvailable > 0;

  factory Book.fromJson(Map<String, dynamic> json) => Book(
    id:               json['id'] as String,
    title:            json['title'] as String,
    author:           json['author'] as String?,
    totalCopies:      (json['total_copies'] as int?) ?? 1,
    copiesOnLoan:     (json['copies_on_loan'] as int?) ?? 0,
    copiesAvailable:  (json['copies_available'] as int?) ?? 1,
    description:      json['description'] as String?,
    createdAt:        DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/book_loan.dart

```dart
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

  bool get isOverdue =>
    !isReturned && dueDate != null && DateTime.now().isAfter(dueDate!);

  int get daysOnLoan =>
    DateTime.now().difference(issuedAt).inDays;

  factory BookLoan.fromJson(Map<String, dynamic> json) => BookLoan(
    id:            json['id'] as String,
    bookId:        json['book_id'] as String,
    bookTitle:     (json['books'] as Map?)?['title'] as String? ?? '',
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
```

---

## lib/models/member_engagement.dart

```dart
class MemberEngagement {
  final String id;
  final String entityType;   // 'profile' | 'org_member'
  final String entityId;
  final int streak;
  final int longestStreak;
  final DateTime? lastAttended;
  final int neckiPoints;     // private — never displayed publicly

  const MemberEngagement({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.streak,
    required this.longestStreak,
    this.lastAttended,
    required this.neckiPoints,
  });

  factory MemberEngagement.fromJson(Map<String, dynamic> json) => MemberEngagement(
    id:            json['id'] as String,
    entityType:    json['entity_type'] as String,
    entityId:      json['entity_id'] as String,
    streak:        (json['streak'] as int?) ?? 0,
    longestStreak: (json['longest_streak'] as int?) ?? 0,
    lastAttended:  json['last_attended'] != null
                   ? DateTime.parse(json['last_attended'] as String) : null,
    neckiPoints:   (json['necki_points'] as int?) ?? 0,
  );
}
```

---

## lib/models/achievement.dart

```dart
class Achievement {
  final String id;
  final String code;
  final String name;
  final String? description;
  final String? icon;
  final int points;
  final bool isMajor;        // TRUE = full-screen overlay; FALSE = banner

  const Achievement({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.icon,
    required this.points,
    required this.isMajor,
  });

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
    id:          json['id'] as String,
    code:        json['code'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    icon:        json['icon'] as String?,
    points:      (json['points'] as int?) ?? 0,
    isMajor:     (json['is_major'] as bool?) ?? false,
  );
}
```

---

## lib/models/announcement.dart

```dart
class Announcement {
  final String id;
  final String postedBy;
  final String postedByName;
  final String title;
  final String content;
  final String target;    // 'all' | 'circle' | 'pocket' | 'roofka_only'
  final String? targetId;
  final bool isActive;
  final DateTime createdAt;

  const Announcement({
    required this.id,
    required this.postedBy,
    required this.postedByName,
    required this.title,
    required this.content,
    required this.target,
    this.targetId,
    required this.isActive,
    required this.createdAt,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
    id:           json['id'] as String,
    postedBy:     json['posted_by'] as String,
    postedByName: (json['profiles'] as Map?)?['full_name'] as String? ?? '',
    title:        json['title'] as String,
    content:      json['content'] as String,
    target:       json['target'] as String,
    targetId:     json['target_id'] as String?,
    isActive:     (json['is_active'] as bool?) ?? true,
    createdAt:    DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/task.dart

```dart
class Task {
  final String id;
  final String createdBy;
  final String? assignedTo;
  final String? assignedToName;
  final String title;
  final String? description;
  final DateTime? dueDate;
  final bool isCompleted;
  final DateTime? completedAt;
  final String scope;        // 'personal' | 'circle' | 'pocket' | 'org'
  final DateTime createdAt;

  const Task({
    required this.id,
    required this.createdBy,
    this.assignedTo,
    this.assignedToName,
    required this.title,
    this.description,
    this.dueDate,
    required this.isCompleted,
    this.completedAt,
    required this.scope,
    required this.createdAt,
  });

  bool get isOverdue =>
    !isCompleted && dueDate != null && DateTime.now().isAfter(dueDate!);

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id:              json['id'] as String,
    createdBy:       json['created_by'] as String,
    assignedTo:      json['assigned_to'] as String?,
    assignedToName:  (json['profiles'] as Map?)?['full_name'] as String?,
    title:           json['title'] as String,
    description:     json['description'] as String?,
    dueDate:         json['due_date'] != null
                     ? DateTime.parse(json['due_date'] as String) : null,
    isCompleted:     (json['is_completed'] as bool?) ?? false,
    completedAt:     json['completed_at'] != null
                     ? DateTime.parse(json['completed_at'] as String) : null,
    scope:           json['scope'] as String,
    createdAt:       DateTime.parse(json['created_at'] as String),
  );
}
```

---

## lib/models/ceremonial_title.dart

```dart
class CeremonialTitle {
  final String id;
  final String name;
  final String? description;
  final bool isCustom;
  final String? createdBy;
  final DateTime createdAt;

  const CeremonialTitle({
    required this.id,
    required this.name,
    this.description,
    required this.isCustom,
    this.createdBy,
    required this.createdAt,
  });

  factory CeremonialTitle.fromJson(Map<String, dynamic> json) => CeremonialTitle(
    id:          json['id'] as String,
    name:        json['name'] as String,
    description: json['description'] as String?,
    isCustom:    (json['is_custom'] as bool?) ?? false,
    createdBy:   json['created_by'] as String?,
    createdAt:   DateTime.parse(json['created_at'] as String),
  );
}
```

---

## Acceptance Criteria

- [ ] All model files created in `lib/models/`
- [ ] Every model has a `fromJson` factory constructor
- [ ] `Profile` has all computed flag getters (isNazim, isFinanceRoofka, etc.)
- [ ] `OrgMember` has `isPocketMember`, `isCircleMember`, `hasAppAccount`
- [ ] `BookLoan` has `isOverdue` and `daysOnLoan` computed properties
- [ ] `dart analyze` runs with zero errors on all model files
