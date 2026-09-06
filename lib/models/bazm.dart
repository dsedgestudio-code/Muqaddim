/// Maps to the `bazms` table — the tier between the Nazim and the pockets.
///
/// ── A BAZM IS A MINI NAZIM ────────────────────────────────────────────────
/// It sits BESIDE circles, not under them: both branches hang directly off the
/// Nazim. Where the Nazim presides over circles, a Bazm presides over pockets.
///
///     Nazim
///     ├── Circles ──── members
///     └── Bazms   ──── Pockets ──── pocket members
///
/// ⚠️ A BAZM HAS NO MEMBERS OF ITS OWN, only pockets beneath it. So there is no
/// `bazm_id` on `org_members` and no membership list here — a Bazm's people ARE
/// its pockets' people, and a second way to belong would create two answers to
/// one question.
///
/// ⚠️ A POCKET HAS TWO PARENTS AND THEY MEAN DIFFERENT THINGS. `pockets
/// .circle_id` is WHERE IT IS — geography, granting the Circle In-Charge no
/// authority over it, which the `Circle` model has said in prose since it was
/// written. `pockets.bazm_id` is WHO RUNS IT. Reading one for the other is the
/// mistake patch 130 exists to prevent.
///
/// [isActive] is the soft delete, like circles and pockets: a retired Bazm
/// keeps its pockets and their whole history and simply leaves the lists.
/// Nazim only, and there is no hard delete in this app.
class Bazm {
  final String id;
  final String name;
  final String? description;
  final bool isActive;

  /// The Bazm's own picture, set by its own In-Charge through
  /// `set_bazm_avatar()` — not by the Nazim, the same division patch 126
  /// settled for circles and pockets.
  ///
  /// ⚠️ NULL MEANS THE BAZM'S MONOGRAM, never its In-Charge's face. A person
  /// may not hold the office next month; the Bazm outlasts them.
  final String? avatarUrl;

  final DateTime createdAt;

  const Bazm({
    required this.id,
    required this.name,
    this.description,
    this.isActive = true,
    this.avatarUrl,
    required this.createdAt,
  });

  factory Bazm.fromJson(Map<String, dynamic> json) => Bazm(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        // Defaults to true: a row read before the column existed is active.
        isActive: (json['is_active'] as bool?) ?? true,
        avatarUrl: json['avatar_url'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}
