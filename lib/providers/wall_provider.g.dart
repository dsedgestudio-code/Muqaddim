// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'wall_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$callbackRequestsHash() => r'dcd7d5e2fb185a7e326f7db4b571c9f6b505e5f4';

/// People who asked to be phoned, with the number already attached.
///
/// The only answer that is a JOB rather than a number. Without a list of its
/// own, acting on it would mean opening every post, reading the answers and
/// looking each person up — which is how a feature ends up unused.
///
/// `wall_callback_requests` (99x §3) is `security_invoker`, so RLS scopes it:
/// an ordinary member sees only themselves, an In-Charge sees the people they
/// are responsible for.
///
/// Copied from [callbackRequests].
@ProviderFor(callbackRequests)
final callbackRequestsProvider =
    AutoDisposeFutureProvider<List<CallbackRequest>>.internal(
  callbackRequests,
  name: r'callbackRequestsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$callbackRequestsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CallbackRequestsRef
    = AutoDisposeFutureProviderRef<List<CallbackRequest>>;
String _$wallRsvpHash() => r'8ffd157fa665aceff31fc79bd23a7ca01a1c1f74';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// Answers on the walls this viewer can see: the totals, and their own.
///
/// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
/// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
/// not survive contact with this organisation: a 200-member circle answering
/// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
/// SAYING SO. The wall would quietly under-report attendance on exactly the
/// busiest walls, which is the only case where anyone is counting.
///
/// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
/// row per answered post — and the viewer's own answers come back separately.
/// Both are narrowed by RLS to walls this person can see, so neither needs a
/// scope filter that could drift from `wall_select_circle`.
/// ⚠️ KEYED ON THE POSTS ACTUALLY ON SCREEN — bugv2 CORE-02.
///
/// This used to fetch `wall_rsvp_counts` ordered by `post_id` and limited to a
/// page. `wall_rsvp_counts` is grouped by `post_id` and has NO timestamp
/// column, so "newest first" was ordering by a random UUID — the same defect
/// `BUG.md` records as fixed, reintroduced by ordering on the only column
/// available rather than on a meaningful one.
///
/// The consequence scaled with the reader. `wall_rsvp_counts` is
/// `security_invoker`: for a Circle In-Charge RLS narrows it to their own
/// circle and a page was plenty. For the NAZIM, `wall_select_circle` leads
/// with `is_nazim()`, so the view returns answered posts from every wall in
/// the organisation — and the page that came back was a uuid-ordered slice
/// across all of them. Posts on screen showed no tally, tallies arrived for
/// posts nobody was looking at, and nothing anywhere reported a problem.
///
/// Keyed on the ids being rendered, the question stops being "which page of
/// counts" and becomes "the counts for these posts", which has one right
/// answer whatever the role. No limit is needed: the filter is the bound.
///
/// [postIds] is a canonical comma-joined key rather than a `List` because
/// Riverpod families compare arguments with `==`, and two equal lists are not
/// equal objects — every rebuild would have missed the cache and re-queried.
/// Build it with [rsvpKey].
///
/// Copied from [wallRsvp].
@ProviderFor(wallRsvp)
const wallRsvpProvider = WallRsvpFamily();

/// Answers on the walls this viewer can see: the totals, and their own.
///
/// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
/// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
/// not survive contact with this organisation: a 200-member circle answering
/// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
/// SAYING SO. The wall would quietly under-report attendance on exactly the
/// busiest walls, which is the only case where anyone is counting.
///
/// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
/// row per answered post — and the viewer's own answers come back separately.
/// Both are narrowed by RLS to walls this person can see, so neither needs a
/// scope filter that could drift from `wall_select_circle`.
/// ⚠️ KEYED ON THE POSTS ACTUALLY ON SCREEN — bugv2 CORE-02.
///
/// This used to fetch `wall_rsvp_counts` ordered by `post_id` and limited to a
/// page. `wall_rsvp_counts` is grouped by `post_id` and has NO timestamp
/// column, so "newest first" was ordering by a random UUID — the same defect
/// `BUG.md` records as fixed, reintroduced by ordering on the only column
/// available rather than on a meaningful one.
///
/// The consequence scaled with the reader. `wall_rsvp_counts` is
/// `security_invoker`: for a Circle In-Charge RLS narrows it to their own
/// circle and a page was plenty. For the NAZIM, `wall_select_circle` leads
/// with `is_nazim()`, so the view returns answered posts from every wall in
/// the organisation — and the page that came back was a uuid-ordered slice
/// across all of them. Posts on screen showed no tally, tallies arrived for
/// posts nobody was looking at, and nothing anywhere reported a problem.
///
/// Keyed on the ids being rendered, the question stops being "which page of
/// counts" and becomes "the counts for these posts", which has one right
/// answer whatever the role. No limit is needed: the filter is the bound.
///
/// [postIds] is a canonical comma-joined key rather than a `List` because
/// Riverpod families compare arguments with `==`, and two equal lists are not
/// equal objects — every rebuild would have missed the cache and re-queried.
/// Build it with [rsvpKey].
///
/// Copied from [wallRsvp].
class WallRsvpFamily extends Family<
    AsyncValue<({Map<String, RsvpTally> counts, Map<String, String> mine})>> {
  /// Answers on the walls this viewer can see: the totals, and their own.
  ///
  /// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
  /// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
  /// not survive contact with this organisation: a 200-member circle answering
  /// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
  /// SAYING SO. The wall would quietly under-report attendance on exactly the
  /// busiest walls, which is the only case where anyone is counting.
  ///
  /// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
  /// row per answered post — and the viewer's own answers come back separately.
  /// Both are narrowed by RLS to walls this person can see, so neither needs a
  /// scope filter that could drift from `wall_select_circle`.
  /// ⚠️ KEYED ON THE POSTS ACTUALLY ON SCREEN — bugv2 CORE-02.
  ///
  /// This used to fetch `wall_rsvp_counts` ordered by `post_id` and limited to a
  /// page. `wall_rsvp_counts` is grouped by `post_id` and has NO timestamp
  /// column, so "newest first" was ordering by a random UUID — the same defect
  /// `BUG.md` records as fixed, reintroduced by ordering on the only column
  /// available rather than on a meaningful one.
  ///
  /// The consequence scaled with the reader. `wall_rsvp_counts` is
  /// `security_invoker`: for a Circle In-Charge RLS narrows it to their own
  /// circle and a page was plenty. For the NAZIM, `wall_select_circle` leads
  /// with `is_nazim()`, so the view returns answered posts from every wall in
  /// the organisation — and the page that came back was a uuid-ordered slice
  /// across all of them. Posts on screen showed no tally, tallies arrived for
  /// posts nobody was looking at, and nothing anywhere reported a problem.
  ///
  /// Keyed on the ids being rendered, the question stops being "which page of
  /// counts" and becomes "the counts for these posts", which has one right
  /// answer whatever the role. No limit is needed: the filter is the bound.
  ///
  /// [postIds] is a canonical comma-joined key rather than a `List` because
  /// Riverpod families compare arguments with `==`, and two equal lists are not
  /// equal objects — every rebuild would have missed the cache and re-queried.
  /// Build it with [rsvpKey].
  ///
  /// Copied from [wallRsvp].
  const WallRsvpFamily();

  /// Answers on the walls this viewer can see: the totals, and their own.
  ///
  /// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
  /// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
  /// not survive contact with this organisation: a 200-member circle answering
  /// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
  /// SAYING SO. The wall would quietly under-report attendance on exactly the
  /// busiest walls, which is the only case where anyone is counting.
  ///
  /// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
  /// row per answered post — and the viewer's own answers come back separately.
  /// Both are narrowed by RLS to walls this person can see, so neither needs a
  /// scope filter that could drift from `wall_select_circle`.
  /// ⚠️ KEYED ON THE POSTS ACTUALLY ON SCREEN — bugv2 CORE-02.
  ///
  /// This used to fetch `wall_rsvp_counts` ordered by `post_id` and limited to a
  /// page. `wall_rsvp_counts` is grouped by `post_id` and has NO timestamp
  /// column, so "newest first" was ordering by a random UUID — the same defect
  /// `BUG.md` records as fixed, reintroduced by ordering on the only column
  /// available rather than on a meaningful one.
  ///
  /// The consequence scaled with the reader. `wall_rsvp_counts` is
  /// `security_invoker`: for a Circle In-Charge RLS narrows it to their own
  /// circle and a page was plenty. For the NAZIM, `wall_select_circle` leads
  /// with `is_nazim()`, so the view returns answered posts from every wall in
  /// the organisation — and the page that came back was a uuid-ordered slice
  /// across all of them. Posts on screen showed no tally, tallies arrived for
  /// posts nobody was looking at, and nothing anywhere reported a problem.
  ///
  /// Keyed on the ids being rendered, the question stops being "which page of
  /// counts" and becomes "the counts for these posts", which has one right
  /// answer whatever the role. No limit is needed: the filter is the bound.
  ///
  /// [postIds] is a canonical comma-joined key rather than a `List` because
  /// Riverpod families compare arguments with `==`, and two equal lists are not
  /// equal objects — every rebuild would have missed the cache and re-queried.
  /// Build it with [rsvpKey].
  ///
  /// Copied from [wallRsvp].
  WallRsvpProvider call(
    String postIds,
  ) {
    return WallRsvpProvider(
      postIds,
    );
  }

  @override
  WallRsvpProvider getProviderOverride(
    covariant WallRsvpProvider provider,
  ) {
    return call(
      provider.postIds,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'wallRsvpProvider';
}

/// Answers on the walls this viewer can see: the totals, and their own.
///
/// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
/// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
/// not survive contact with this organisation: a 200-member circle answering
/// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
/// SAYING SO. The wall would quietly under-report attendance on exactly the
/// busiest walls, which is the only case where anyone is counting.
///
/// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
/// row per answered post — and the viewer's own answers come back separately.
/// Both are narrowed by RLS to walls this person can see, so neither needs a
/// scope filter that could drift from `wall_select_circle`.
/// ⚠️ KEYED ON THE POSTS ACTUALLY ON SCREEN — bugv2 CORE-02.
///
/// This used to fetch `wall_rsvp_counts` ordered by `post_id` and limited to a
/// page. `wall_rsvp_counts` is grouped by `post_id` and has NO timestamp
/// column, so "newest first" was ordering by a random UUID — the same defect
/// `BUG.md` records as fixed, reintroduced by ordering on the only column
/// available rather than on a meaningful one.
///
/// The consequence scaled with the reader. `wall_rsvp_counts` is
/// `security_invoker`: for a Circle In-Charge RLS narrows it to their own
/// circle and a page was plenty. For the NAZIM, `wall_select_circle` leads
/// with `is_nazim()`, so the view returns answered posts from every wall in
/// the organisation — and the page that came back was a uuid-ordered slice
/// across all of them. Posts on screen showed no tally, tallies arrived for
/// posts nobody was looking at, and nothing anywhere reported a problem.
///
/// Keyed on the ids being rendered, the question stops being "which page of
/// counts" and becomes "the counts for these posts", which has one right
/// answer whatever the role. No limit is needed: the filter is the bound.
///
/// [postIds] is a canonical comma-joined key rather than a `List` because
/// Riverpod families compare arguments with `==`, and two equal lists are not
/// equal objects — every rebuild would have missed the cache and re-queried.
/// Build it with [rsvpKey].
///
/// Copied from [wallRsvp].
class WallRsvpProvider extends AutoDisposeFutureProvider<
    ({Map<String, RsvpTally> counts, Map<String, String> mine})> {
  /// Answers on the walls this viewer can see: the totals, and their own.
  ///
  /// ── WHY TWO FLAT QUERIES AND NOT AN EMBED ─────────────────────────────────
  /// The obvious shape is `wall_posts(..., wall_post_responses(...))`. It does
  /// not survive contact with this organisation: a 200-member circle answering
  /// 50 posts is 10,000 rows, and PostgREST truncates a request at 1000 WITHOUT
  /// SAYING SO. The wall would quietly under-report attendance on exactly the
  /// busiest walls, which is the only case where anyone is counting.
  ///
  /// So the counts come from `wall_rsvp_counts` (99u §4) already grouped — one
  /// row per answered post — and the viewer's own answers come back separately.
  /// Both are narrowed by RLS to walls this person can see, so neither needs a
  /// scope filter that could drift from `wall_select_circle`.
  /// ⚠️ KEYED ON THE POSTS ACTUALLY ON SCREEN — bugv2 CORE-02.
  ///
  /// This used to fetch `wall_rsvp_counts` ordered by `post_id` and limited to a
  /// page. `wall_rsvp_counts` is grouped by `post_id` and has NO timestamp
  /// column, so "newest first" was ordering by a random UUID — the same defect
  /// `BUG.md` records as fixed, reintroduced by ordering on the only column
  /// available rather than on a meaningful one.
  ///
  /// The consequence scaled with the reader. `wall_rsvp_counts` is
  /// `security_invoker`: for a Circle In-Charge RLS narrows it to their own
  /// circle and a page was plenty. For the NAZIM, `wall_select_circle` leads
  /// with `is_nazim()`, so the view returns answered posts from every wall in
  /// the organisation — and the page that came back was a uuid-ordered slice
  /// across all of them. Posts on screen showed no tally, tallies arrived for
  /// posts nobody was looking at, and nothing anywhere reported a problem.
  ///
  /// Keyed on the ids being rendered, the question stops being "which page of
  /// counts" and becomes "the counts for these posts", which has one right
  /// answer whatever the role. No limit is needed: the filter is the bound.
  ///
  /// [postIds] is a canonical comma-joined key rather than a `List` because
  /// Riverpod families compare arguments with `==`, and two equal lists are not
  /// equal objects — every rebuild would have missed the cache and re-queried.
  /// Build it with [rsvpKey].
  ///
  /// Copied from [wallRsvp].
  WallRsvpProvider(
    String postIds,
  ) : this._internal(
          (ref) => wallRsvp(
            ref as WallRsvpRef,
            postIds,
          ),
          from: wallRsvpProvider,
          name: r'wallRsvpProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$wallRsvpHash,
          dependencies: WallRsvpFamily._dependencies,
          allTransitiveDependencies: WallRsvpFamily._allTransitiveDependencies,
          postIds: postIds,
        );

  WallRsvpProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.postIds,
  }) : super.internal();

  final String postIds;

  @override
  Override overrideWith(
    FutureOr<({Map<String, RsvpTally> counts, Map<String, String> mine})>
            Function(WallRsvpRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: WallRsvpProvider._internal(
        (ref) => create(ref as WallRsvpRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        postIds: postIds,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<
          ({Map<String, RsvpTally> counts, Map<String, String> mine})>
      createElement() {
    return _WallRsvpProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is WallRsvpProvider && other.postIds == postIds;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, postIds.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin WallRsvpRef on AutoDisposeFutureProviderRef<
    ({Map<String, RsvpTally> counts, Map<String, String> mine})> {
  /// The parameter `postIds` of this provider.
  String get postIds;
}

class _WallRsvpProviderElement extends AutoDisposeFutureProviderElement<
        ({Map<String, RsvpTally> counts, Map<String, String> mine})>
    with WallRsvpRef {
  _WallRsvpProviderElement(super.provider);

  @override
  String get postIds => (origin as WallRsvpProvider).postIds;
}

String _$orgWallHash() => r'4716e0767b5ff543ac6626f4267ac5b7ac4b15fd';

/// The Nazim's wall — one noticeboard for the whole Jamiyat.
///
/// ⚠️ RUFQA AND IN-CHARGES ONLY, the owner's decision. `wall_select_org`
/// (99v §4) enforces it; every In-Charge holds the Rufqa rank plus a flag, so
/// the rank alone covers them, and ordinary members are reached through their
/// own Circle In-Charge instead.
///
/// Ledger, not roster — bounded so it cannot silently truncate at 1000.
///
/// Copied from [orgWall].
@ProviderFor(orgWall)
final orgWallProvider =
    AutoDisposeFutureProvider<List<Map<String, dynamic>>>.internal(
  orgWall,
  name: r'orgWallProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$orgWallHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OrgWallRef = AutoDisposeFutureProviderRef<List<Map<String, dynamic>>>;
String _$circleWallOverviewHash() =>
    r'f57847432f5c7eaae51f7c1c60087e912a299237';

/// Every circle's wall in one call — the Nazim's look across the org.
///
/// ⚠️ `circle_wall_overview()` IS SECURITY INVOKER (114 §2). It is a
/// convenience over rows the caller may already read, not a way past RLS —
/// which is why no role guard is needed here and why a Circle In-Charge
/// calling it simply gets their own circle back.
///
/// Copied from [circleWallOverview].
@ProviderFor(circleWallOverview)
final circleWallOverviewProvider =
    AutoDisposeFutureProvider<List<CircleWallDigest>>.internal(
  circleWallOverview,
  name: r'circleWallOverviewProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$circleWallOverviewHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef CircleWallOverviewRef
    = AutoDisposeFutureProviderRef<List<CircleWallDigest>>;
String _$rsvpRespondersHash() => r'4948a899385fc1e20b51a864acb6143047b3c4d1';

/// Who answered one post, by name.
///
/// ⚠️ NOT PRIVATE, AND DELIBERATELY SO. `wall_rsvp_select` (99u) is
/// `USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id))` — anyone
/// who can see the post can see its answers, because an RSVP is a public
/// commitment to the people you are meeting and seeing who else is coming is
/// most of the point.
///
/// Family-scoped by post id, so opening one post's list does not hold every
/// other post's list alive behind it.
///
/// Copied from [rsvpResponders].
@ProviderFor(rsvpResponders)
const rsvpRespondersProvider = RsvpRespondersFamily();

/// Who answered one post, by name.
///
/// ⚠️ NOT PRIVATE, AND DELIBERATELY SO. `wall_rsvp_select` (99u) is
/// `USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id))` — anyone
/// who can see the post can see its answers, because an RSVP is a public
/// commitment to the people you are meeting and seeing who else is coming is
/// most of the point.
///
/// Family-scoped by post id, so opening one post's list does not hold every
/// other post's list alive behind it.
///
/// Copied from [rsvpResponders].
class RsvpRespondersFamily extends Family<AsyncValue<List<RsvpResponder>>> {
  /// Who answered one post, by name.
  ///
  /// ⚠️ NOT PRIVATE, AND DELIBERATELY SO. `wall_rsvp_select` (99u) is
  /// `USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id))` — anyone
  /// who can see the post can see its answers, because an RSVP is a public
  /// commitment to the people you are meeting and seeing who else is coming is
  /// most of the point.
  ///
  /// Family-scoped by post id, so opening one post's list does not hold every
  /// other post's list alive behind it.
  ///
  /// Copied from [rsvpResponders].
  const RsvpRespondersFamily();

  /// Who answered one post, by name.
  ///
  /// ⚠️ NOT PRIVATE, AND DELIBERATELY SO. `wall_rsvp_select` (99u) is
  /// `USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id))` — anyone
  /// who can see the post can see its answers, because an RSVP is a public
  /// commitment to the people you are meeting and seeing who else is coming is
  /// most of the point.
  ///
  /// Family-scoped by post id, so opening one post's list does not hold every
  /// other post's list alive behind it.
  ///
  /// Copied from [rsvpResponders].
  RsvpRespondersProvider call(
    String postId,
  ) {
    return RsvpRespondersProvider(
      postId,
    );
  }

  @override
  RsvpRespondersProvider getProviderOverride(
    covariant RsvpRespondersProvider provider,
  ) {
    return call(
      provider.postId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'rsvpRespondersProvider';
}

/// Who answered one post, by name.
///
/// ⚠️ NOT PRIVATE, AND DELIBERATELY SO. `wall_rsvp_select` (99u) is
/// `USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id))` — anyone
/// who can see the post can see its answers, because an RSVP is a public
/// commitment to the people you are meeting and seeing who else is coming is
/// most of the point.
///
/// Family-scoped by post id, so opening one post's list does not hold every
/// other post's list alive behind it.
///
/// Copied from [rsvpResponders].
class RsvpRespondersProvider
    extends AutoDisposeFutureProvider<List<RsvpResponder>> {
  /// Who answered one post, by name.
  ///
  /// ⚠️ NOT PRIVATE, AND DELIBERATELY SO. `wall_rsvp_select` (99u) is
  /// `USING (EXISTS (SELECT 1 FROM wall_posts w WHERE w.id = post_id))` — anyone
  /// who can see the post can see its answers, because an RSVP is a public
  /// commitment to the people you are meeting and seeing who else is coming is
  /// most of the point.
  ///
  /// Family-scoped by post id, so opening one post's list does not hold every
  /// other post's list alive behind it.
  ///
  /// Copied from [rsvpResponders].
  RsvpRespondersProvider(
    String postId,
  ) : this._internal(
          (ref) => rsvpResponders(
            ref as RsvpRespondersRef,
            postId,
          ),
          from: rsvpRespondersProvider,
          name: r'rsvpRespondersProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$rsvpRespondersHash,
          dependencies: RsvpRespondersFamily._dependencies,
          allTransitiveDependencies:
              RsvpRespondersFamily._allTransitiveDependencies,
          postId: postId,
        );

  RsvpRespondersProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.postId,
  }) : super.internal();

  final String postId;

  @override
  Override overrideWith(
    FutureOr<List<RsvpResponder>> Function(RsvpRespondersRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: RsvpRespondersProvider._internal(
        (ref) => create(ref as RsvpRespondersRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        postId: postId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<RsvpResponder>> createElement() {
    return _RsvpRespondersProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is RsvpRespondersProvider && other.postId == postId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, postId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin RsvpRespondersRef on AutoDisposeFutureProviderRef<List<RsvpResponder>> {
  /// The parameter `postId` of this provider.
  String get postId;
}

class _RsvpRespondersProviderElement
    extends AutoDisposeFutureProviderElement<List<RsvpResponder>>
    with RsvpRespondersRef {
  _RsvpRespondersProviderElement(super.provider);

  @override
  String get postId => (origin as RsvpRespondersProvider).postId;
}

String _$wallForCircleHash() => r'e8b6dec7ac8a7be6a5ece980861be37dcd11910a';

/// One named circle's wall, read-only — the Nazim looking into a circle from
/// the circle-walls overview.
///
/// ⚠️ A FAMILY, NOT A REUSE OF `circleWall`. That provider resolves the
/// caller's OWN circle from their profile and is right for a Circle In-Charge;
/// a Nazim has no `circle_id`, so it would return an empty list for them. The
/// circle being read has to be named by the caller.
///
/// RLS already allows this and needs no widening: `wall_select_circle`
/// (00_schema §950) leads with `is_nazim()`. For anyone else this returns only
/// a circle they could already read — a Circle In-Charge passing their own id
/// gets their own wall, and passing someone else's gets nothing rather than an
/// error, which is the correct shape for a policy-enforced read.
///
/// Copied from [wallForCircle].
@ProviderFor(wallForCircle)
const wallForCircleProvider = WallForCircleFamily();

/// One named circle's wall, read-only — the Nazim looking into a circle from
/// the circle-walls overview.
///
/// ⚠️ A FAMILY, NOT A REUSE OF `circleWall`. That provider resolves the
/// caller's OWN circle from their profile and is right for a Circle In-Charge;
/// a Nazim has no `circle_id`, so it would return an empty list for them. The
/// circle being read has to be named by the caller.
///
/// RLS already allows this and needs no widening: `wall_select_circle`
/// (00_schema §950) leads with `is_nazim()`. For anyone else this returns only
/// a circle they could already read — a Circle In-Charge passing their own id
/// gets their own wall, and passing someone else's gets nothing rather than an
/// error, which is the correct shape for a policy-enforced read.
///
/// Copied from [wallForCircle].
class WallForCircleFamily
    extends Family<AsyncValue<List<Map<String, dynamic>>>> {
  /// One named circle's wall, read-only — the Nazim looking into a circle from
  /// the circle-walls overview.
  ///
  /// ⚠️ A FAMILY, NOT A REUSE OF `circleWall`. That provider resolves the
  /// caller's OWN circle from their profile and is right for a Circle In-Charge;
  /// a Nazim has no `circle_id`, so it would return an empty list for them. The
  /// circle being read has to be named by the caller.
  ///
  /// RLS already allows this and needs no widening: `wall_select_circle`
  /// (00_schema §950) leads with `is_nazim()`. For anyone else this returns only
  /// a circle they could already read — a Circle In-Charge passing their own id
  /// gets their own wall, and passing someone else's gets nothing rather than an
  /// error, which is the correct shape for a policy-enforced read.
  ///
  /// Copied from [wallForCircle].
  const WallForCircleFamily();

  /// One named circle's wall, read-only — the Nazim looking into a circle from
  /// the circle-walls overview.
  ///
  /// ⚠️ A FAMILY, NOT A REUSE OF `circleWall`. That provider resolves the
  /// caller's OWN circle from their profile and is right for a Circle In-Charge;
  /// a Nazim has no `circle_id`, so it would return an empty list for them. The
  /// circle being read has to be named by the caller.
  ///
  /// RLS already allows this and needs no widening: `wall_select_circle`
  /// (00_schema §950) leads with `is_nazim()`. For anyone else this returns only
  /// a circle they could already read — a Circle In-Charge passing their own id
  /// gets their own wall, and passing someone else's gets nothing rather than an
  /// error, which is the correct shape for a policy-enforced read.
  ///
  /// Copied from [wallForCircle].
  WallForCircleProvider call(
    String circleId,
  ) {
    return WallForCircleProvider(
      circleId,
    );
  }

  @override
  WallForCircleProvider getProviderOverride(
    covariant WallForCircleProvider provider,
  ) {
    return call(
      provider.circleId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'wallForCircleProvider';
}

/// One named circle's wall, read-only — the Nazim looking into a circle from
/// the circle-walls overview.
///
/// ⚠️ A FAMILY, NOT A REUSE OF `circleWall`. That provider resolves the
/// caller's OWN circle from their profile and is right for a Circle In-Charge;
/// a Nazim has no `circle_id`, so it would return an empty list for them. The
/// circle being read has to be named by the caller.
///
/// RLS already allows this and needs no widening: `wall_select_circle`
/// (00_schema §950) leads with `is_nazim()`. For anyone else this returns only
/// a circle they could already read — a Circle In-Charge passing their own id
/// gets their own wall, and passing someone else's gets nothing rather than an
/// error, which is the correct shape for a policy-enforced read.
///
/// Copied from [wallForCircle].
class WallForCircleProvider
    extends AutoDisposeFutureProvider<List<Map<String, dynamic>>> {
  /// One named circle's wall, read-only — the Nazim looking into a circle from
  /// the circle-walls overview.
  ///
  /// ⚠️ A FAMILY, NOT A REUSE OF `circleWall`. That provider resolves the
  /// caller's OWN circle from their profile and is right for a Circle In-Charge;
  /// a Nazim has no `circle_id`, so it would return an empty list for them. The
  /// circle being read has to be named by the caller.
  ///
  /// RLS already allows this and needs no widening: `wall_select_circle`
  /// (00_schema §950) leads with `is_nazim()`. For anyone else this returns only
  /// a circle they could already read — a Circle In-Charge passing their own id
  /// gets their own wall, and passing someone else's gets nothing rather than an
  /// error, which is the correct shape for a policy-enforced read.
  ///
  /// Copied from [wallForCircle].
  WallForCircleProvider(
    String circleId,
  ) : this._internal(
          (ref) => wallForCircle(
            ref as WallForCircleRef,
            circleId,
          ),
          from: wallForCircleProvider,
          name: r'wallForCircleProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$wallForCircleHash,
          dependencies: WallForCircleFamily._dependencies,
          allTransitiveDependencies:
              WallForCircleFamily._allTransitiveDependencies,
          circleId: circleId,
        );

  WallForCircleProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.circleId,
  }) : super.internal();

  final String circleId;

  @override
  Override overrideWith(
    FutureOr<List<Map<String, dynamic>>> Function(WallForCircleRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: WallForCircleProvider._internal(
        (ref) => create(ref as WallForCircleRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        circleId: circleId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Map<String, dynamic>>> createElement() {
    return _WallForCircleProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is WallForCircleProvider && other.circleId == circleId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin WallForCircleRef
    on AutoDisposeFutureProviderRef<List<Map<String, dynamic>>> {
  /// The parameter `circleId` of this provider.
  String get circleId;
}

class _WallForCircleProviderElement
    extends AutoDisposeFutureProviderElement<List<Map<String, dynamic>>>
    with WallForCircleRef {
  _WallForCircleProviderElement(super.provider);

  @override
  String get circleId => (origin as WallForCircleProvider).circleId;
}

String _$wallActionsHash() => r'4e700df0be7f03ecc287bb21b1208327f5a354be';

/// See also [WallActions].
@ProviderFor(WallActions)
final wallActionsProvider =
    AutoDisposeNotifierProvider<WallActions, void>.internal(
  WallActions.new,
  name: r'wallActionsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$wallActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$WallActions = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
