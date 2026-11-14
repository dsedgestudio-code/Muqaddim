
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/paged.dart';
import '../core/realtime.dart';
import '../core/storage.dart';
import '../core/supabase_service.dart';
import 'circle_ic_provider.dart';
import 'member_provider.dart';
import 'pocket_ic_provider.dart';
import 'realtime_scope.dart';

part 'wall_provider.g.dart';

/// Writing to a circle or pocket wall: post, edit, delete.
///
/// ── WHY ONE FILE FOR BOTH SCOPES ──────────────────────────────────────────
/// `postToWall` existed twice — once in `circle_ic_provider`, once in
/// `pocket_ic_provider` — differing only in which two columns they set. Edit
/// and delete existed in NEITHER, so adding them would have meant writing each
/// of them twice as well, and a wall is one feature whichever wall it is.
///
/// ── WHAT WAS ACTUALLY MISSING ─────────────────────────────────────────────
/// Editing was impossible at the DATABASE level: `wall_posts` had no UPDATE
/// policy at all, and RLS denies by default. `99t` §2 adds one, scoped to the
/// author and the Nazim.
///
/// Deleting was possible — `wall_delete_scoped` has existed since 99 — and
/// `WallPostCard` even had an `onDelete` hook. Not one of the three wall
/// screens ever passed it. The capability was built at both ends and connected
/// at neither.
///
///
/// ⚠️ EVERY WALL QUERY MUST HINT ITS `profiles` EMBED.
///     .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), '
///          'programs(name, held_on), circles(name, avatar_url), '
///          'pockets(name, avatar_url)')
///
/// A bare `profiles(...)` fails the WHOLE query with PGRST201:
///
///     Could not embed because more than one relationship was found
///     for 'wall_posts' and 'profiles'
///
/// The second relationship is `wall_post_responses`, which 99u added. It holds
/// an FK to `wall_posts` AND an FK to `profiles`, so PostgREST reads it as a
/// many-to-many bridge between the two — on top of the plain many-to-one
/// through `posted_by`. Two paths, so the name is ambiguous and the request is
/// rejected rather than guessed at.
///
/// This is the same trap already documented for `expenses`, `tasks`,
/// `circle_join_requests` and `pocket_to_circle_requests` — with one twist
/// worth remembering: those have two DIRECT foreign keys, whereas here a
/// perfectly innocent junction table made a one-FK table ambiguous. Adding any
/// table that references both ends of an existing embed does the same thing.

/// One post, as the wall screens read it.
class WallPost {
  final String id;
  final String content;
  final String? imageUrl;
  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;

  /// The WALL's own picture — the circle's or the pocket's (patch 126).
  ///
  /// ⚠️ THIS REPLACES THE AUTHOR'S FACE ON A CIRCLE OR POCKET WALL, AND THAT
  /// IS NOT THE D-017 VIOLATION IT LOOKS LIKE. D-017 says a wall post shows
  /// who is acting in an official capacity — and on these walls EVERY post
  /// already is: the wall_insert policy (99v) lets only that circle's own
  /// In-Charge, or that pocket's, write one. So the picture IS the official
  /// identity, and the author's NAME still heads the post, which is the part
  /// D-017 is actually protecting.
  ///
  /// Null on the ORG wall, which belongs to no circle — there the author's own
  /// face is the only identity there is.
  final String? wallAvatarUrl;

  /// The wall's own name, for the monogram when [wallAvatarUrl] is null.
  final String? wallName;
  final DateTime postedAt;

  /// Null until someone edits it — `99t` §1's trigger only fires on UPDATE, so
  /// the column itself is the "edited" flag and no timestamp comparison is
  /// needed to decide whether to show the badge.
  final DateTime? editedAt;

  /// The programme this post announces, if it announces one (`99v` §3).
  ///
  /// What turns "twelve people said yes" into a pre-ticked attendance roster.
  /// Null on an ordinary announcement.
  final String? programId;

  /// The programme's name, when the reader may see the programme row.
  final String? programName;

  /// The day the programme is held.
  ///
  /// ⚠️ WHAT MAKES AN INVITATION EXPIRE. Without it the RSVP strip stayed live
  /// forever, so scrolling an old wall and tapping "I'll be there" on a
  /// gathering held last month recorded an answer — and that answer feeds the
  /// In-Charge's expected count for something that already happened.
  final DateTime? programHeldOn;

  /// Whether this invitation is still open.
  ///
  /// Date-only comparison: a programme held TODAY is still answerable all day,
  /// because somebody deciding at noon whether they can make the evening is the
  /// normal case. It closes the day after.
  bool get invitationClosed {
    final held = programHeldOn;
    if (held == null) return false;
    final now = DateTime.now();
    return DateTime(held.year, held.month, held.day)
        .isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Whether this post invites an answer (`99u` §1).
  ///
  /// Defaults FALSE, and that default is the point: "Aanat is due on the 5th"
  /// with an *I'll attend* button under it teaches people that the control is
  /// decoration. The In-Charge ticks the box when the post is an invitation.
  final bool asksRsvp;
  final bool isPinned;
  final DateTime? eventDate;
  final String? eventLocation;
  final String wallType;
  final String? circleId;
  final String? pocketId;

  bool get isEvent =>
      eventDate != null || (eventLocation != null && eventLocation!.isNotEmpty);

  bool get hasPoll => false;

  const WallPost({
    required this.id,
    required this.content,
    required this.imageUrl,
    required this.authorId,
    required this.authorName,
    required this.authorAvatarUrl,
    this.wallAvatarUrl,
    this.wallName,
    required this.postedAt,
    required this.editedAt,
    required this.asksRsvp,
    this.isPinned = false,
    this.eventDate,
    this.eventLocation,
    this.wallType = 'circle',
    this.circleId,
    this.pocketId,
    this.programId,
    this.programName,
    this.programHeldOn,
  });

  factory WallPost.fromJson(Map<String, dynamic> j) {
    final author = j['profiles'] as Map<String, dynamic>?;
    return WallPost(
      id: j['id'] as String,
      content: j['content'] as String? ?? '',
      imageUrl: j['image_url'] as String?,
      authorId: j['posted_by'] as String? ?? '',
      authorName: author?['full_name'] as String? ?? 'Unknown',
      authorAvatarUrl: author?['avatar_url'] as String?,
      // Embedded only where the query asks for it. A wall query that has
      // not been updated reads null here and the card falls back to the
      // author's face, which is what every wall did before 126 — a stale
      // caller degrades to the old behaviour rather than to a blank tile.
      wallAvatarUrl: (j['circles'] as Map<String, dynamic>?)?['avatar_url']
              as String? ??
          (j['pockets'] as Map<String, dynamic>?)?['avatar_url'] as String?,
      wallName: (j['circles'] as Map<String, dynamic>?)?['name'] as String? ??
          (j['pockets'] as Map<String, dynamic>?)?['name'] as String?,
      postedAt: DateTime.parse(j['created_at'] as String),
      editedAt: j['updated_at'] == null
          ? null
          : DateTime.parse(j['updated_at'] as String),
      // Null-safe rather than a cast: a client running against a database
      // where 99u has not been applied yet reads every post as an ordinary
      // announcement instead of throwing on a missing column.
      asksRsvp: (j['asks_rsvp'] as bool?) ?? false,
      isPinned: (j['is_pinned'] as bool?) ?? false,
      eventDate: switch (j['event_date']) {
        final String d => DateTime.tryParse(d),
        _ => null,
      },
      eventLocation: j['event_location'] as String?,
      wallType: j['wall_type'] as String? ?? 'circle',
      circleId: j['circle_id'] as String?,
      pocketId: j['pocket_id'] as String?,
      programId: j['program_id'] as String?,
      // BUILD_18 item 10b — the RSVP strip has to name what is being answered.
      // Null-safe like `asksRsvp` above, and for a second reason too: the
      // embed is subject to the reader's own RLS on `programs`, so somebody
      // who can see the POST but not the programme row gets a null here rather
      // than a failed query. The strip falls back to counts alone.
      programName: (j['programs'] as Map<String, dynamic>?)?['name'] as String?,
      programHeldOn: switch ((j['programs'] as Map<String, dynamic>?)?['held_on']) {
        final String d => DateTime.tryParse(d),
        _ => null,
      },
    );
  }

  /// Whether [viewer] may rewrite this post.
  ///
  /// Mirrors `wall_update_scoped` exactly. An In-Charge may DELETE another
  /// member's post — that is moderation — but may not edit it, because that
  /// would leave their name on words they did not write. The database is what
  /// enforces this; the app agreeing is what keeps the buttons honest.
  bool canEdit({required String viewerId, required bool isNazim}) =>
      authorId == viewerId || isNazim;

  /// Whether [viewer] may remove this post. Mirrors `wall_delete_scoped`.
  bool canDelete({
    required String viewerId,
    required bool isNazim,
    required bool isScopeIncharge,
  }) =>
      authorId == viewerId || isNazim || isScopeIncharge;
}

/// The five things a member can say back, and what each one asks of the reader.
///
/// ── WHY A FIXED SET AND NOT FREE TEXT ─────────────────────────────────────
/// This IS the app's whole reply mechanism. Free text would have meant a thread
/// per post, a notification per reply, a moderation story for what people write
/// about each other, and a screen to read it in — a messaging product bolted to
/// a noticeboard. A fixed set needs none of that, and every answer aggregates,
/// so twelve people become one number the In-Charge can act on.
///
/// Each option has to CHANGE WHAT THE IN-CHARGE DOES or it is decoration.
/// [callMe] is the one a yes/no/maybe set cannot express: "I cannot come and
/// there is a reason you should hear" is a different act from "no", and the
/// difference is a person who would otherwise never get a phone call.
enum RsvpAnswer {
  yes('yes', "I'll be there", Icons.check_rounded),
  late$('late', "I'll be late", Icons.schedule_rounded),
  maybe('maybe', 'Not sure yet', Icons.help_outline_rounded),
  no('no', "Can't make it", Icons.close_rounded),
  callMe('call_me', 'Please call me', Icons.phone_in_talk_rounded);

  /// The value stored in `wall_post_responses.response`. `yes`, `no` and
  /// `maybe` keep their 99u spelling so answers already given still parse.
  final String value;
  final String label;
  final IconData icon;

  const RsvpAnswer(this.value, this.label, this.icon);

  static RsvpAnswer? fromValue(String? v) =>
      v == null ? null : values.where((a) => a.value == v).firstOrNull;
}

/// How a post has been answered so far.
class RsvpTally {
  final int yes;
  final int late;
  final int maybe;
  final int no;
  final int callMe;

  const RsvpTally({
    this.yes = 0,
    this.late = 0,
    this.maybe = 0,
    this.no = 0,
    this.callMe = 0,
  });

  /// The planning number. Someone arriving late is still someone to lay a place
  /// for, so the two are one figure everywhere the In-Charge is counting heads.
  int get expected => yes + late;

  int get total => yes + late + maybe + no + callMe;

  factory RsvpTally.fromJson(Map<String, dynamic> j) => RsvpTally(
        yes: (j['yes_count'] as num?)?.toInt() ?? 0,
        late: (j['late_count'] as num?)?.toInt() ?? 0,
        maybe: (j['maybe_count'] as num?)?.toInt() ?? 0,
        no: (j['no_count'] as num?)?.toInt() ?? 0,
        callMe: (j['call_me_count'] as num?)?.toInt() ?? 0,
      );
}

/// People who asked to be phoned, with the number already attached.
///
/// The only answer that is a JOB rather than a number. Without a list of its
/// own, acting on it would mean opening every post, reading the answers and
/// looking each person up — which is how a feature ends up unused.
///
/// `wall_callback_requests` (99x §3) is `security_invoker`, so RLS scopes it:
/// an ordinary member sees only themselves, an In-Charge sees the people they
/// are responsible for.
@riverpod
Future<List<CallbackRequest>> callbackRequests(CallbackRequestsRef ref) async {
  final data = await supabase
      .from('wall_callback_requests')
      .select('*')
      .order('created_at', ascending: false)
      .limit(kPageSize);

  return (data as List)
      .cast<Map<String, dynamic>>()
      .map(CallbackRequest.fromJson)
      .toList();
}

class CallbackRequest {
  final String postId;
  final String postContent;
  final String userId;
  final String fullName;
  final String? phone;
  final DateTime askedAt;

  const CallbackRequest({
    required this.postId,
    required this.postContent,
    required this.userId,
    required this.fullName,
    required this.phone,
    required this.askedAt,
  });

  factory CallbackRequest.fromJson(Map<String, dynamic> j) => CallbackRequest(
        postId: j['post_id'] as String,
        postContent: j['post_content'] as String? ?? '',
        userId: j['user_id'] as String,
        fullName: j['full_name'] as String? ?? 'Someone',
        phone: j['phone'] as String?,
        askedAt: DateTime.parse(j['created_at'] as String),
      );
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
@riverpod
Future<({Map<String, RsvpTally> counts, Map<String, String> mine})> wallRsvp(
    WallRsvpRef ref, String postIds) async {
  final me = currentUserId;
  if (me == null) return (counts: <String, RsvpTally>{}, mine: <String, String>{});

  final ids = postIds.isEmpty ? const <String>[] : postIds.split(',');
  if (ids.isEmpty) {
    return (counts: <String, RsvpTally>{}, mine: <String, String>{});
  }

  final results = await Future.wait([
    supabase.from('wall_rsvp_counts').select('*').inFilter('post_id', ids),
    supabase
        .from('wall_post_responses')
        .select('post_id, response')
        .eq('user_id', me)
        .inFilter('post_id', ids),
  ]);

  return (
    counts: {
      for (final r in (results[0] as List).cast<Map<String, dynamic>>())
        r['post_id'] as String: RsvpTally.fromJson(r),
    },
    mine: {
      for (final r in (results[1] as List).cast<Map<String, dynamic>>())
        r['post_id'] as String: r['response'] as String,
    },
  );
}

/// The Nazim's wall — one noticeboard for the whole Jamiat.
///
/// ⚠️ RUFQA AND IN-CHARGES ONLY, the owner's decision. `wall_select_org`
/// (99v §4) enforces it; every In-Charge holds the Rufqa rank plus a flag, so
/// the rank alone covers them, and ordinary members are reached through their
/// own Circle In-Charge instead.
///
/// Ledger, not roster — bounded so it cannot silently truncate at 1000.
/// The unified Wall feed — one noticeboard for the app.
///
/// Visibility is determined by PostgreSQL RLS:
/// - `halqa_seal`: Restrictive policy scoping every row to `can_see_halqa(halqa_id)`.
/// - `wall_select_halqa`: Halqa posts are visible to every active member of the halqa.
/// - `wall_select_circle`: Circle posts are visible to members/IC of that circle (and the Nazim).
/// - `wall_select_pocket` & `wall_select_bazm`: Scoped to pocket/bazm members.
@riverpod
Future<List<Map<String, dynamic>>> wallFeed(WallFeedRef ref) async {
  refreshOnMyHalqaChange(ref, table: 'wall_posts');

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), '
          'programs(name, held_on), circles(name, avatar_url), '
          'pockets(name, avatar_url)')
      .order('created_at', ascending: false)
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
}

@riverpod
Future<List<Map<String, dynamic>>> orgWall(OrgWallRef ref) async {
  refreshOnMyHalqaChange(ref, table: 'wall_posts');

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), '
          'programs(name, held_on), circles(name, avatar_url), '
          'pockets(name, avatar_url)')
      .eq('wall_type', 'halqa')
      .order('created_at', ascending: false)
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
}

@riverpod
class WallActions extends _$WallActions {
  @override
  void build() {}

  /// Create a post. [image] is uploaded first, so a failed upload means no
  /// post rather than a post with a broken picture.
  /// [scopeId] is null for an `org` wall — an organisation-wide post belongs to
  /// no circle and no pocket, and `wall_posts_one_scope` (99v §3) requires both
  /// columns to be NULL for that type.
  Future<void> post({
    required String wallType,
    String? scopeId,
    required String content,
    XFile? image,
    bool asksRsvp = false,
    String? programId,
    bool isPinned = false,
    DateTime? eventDate,
    String? eventLocation,
    String? pollQuestion,
    List<String>? pollOptions,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    final imageUrl = image == null
        ? null
        : await uploadWallImage(
            userId: me,
            bytes: await image.readAsBytes(),
            filename: image.name,
          );

    final inserted = await supabase.from('wall_posts').insert({
      'posted_by': me,
      'wall_type': wallType,
      if (wallType == 'circle') 'circle_id': scopeId,
      if (wallType == 'pocket') 'pocket_id': scopeId,
      'content': content,
      'image_url': imageUrl,
      'asks_rsvp': asksRsvp,
      'program_id': programId,
      'is_pinned': isPinned,
      if (eventDate != null) 'event_date': eventDate.toIso8601String(),
      if (eventLocation != null && eventLocation.isNotEmpty)
        'event_location': eventLocation,
    }).select('id').single();

    final newPostId = inserted['id'] as String;

    if (pollQuestion != null &&
        pollQuestion.trim().isNotEmpty &&
        pollOptions != null &&
        pollOptions.where((o) => o.trim().isNotEmpty).length >= 2) {
      final validOptions =
          pollOptions.where((o) => o.trim().isNotEmpty).toList();
      await supabase.from('wall_polls').insert({
        'post_id': newPostId,
        'question': pollQuestion.trim(),
        'options': [
          for (int i = 0; i < validOptions.length; i++)
            {'id': '$i', 'text': validOptions[i].trim()}
        ],
      });
    }

    _refresh();
  }

  /// Rewrite a post's text, and optionally its image.
  Future<void> edit({
    required String postId,
    required String content,
    XFile? image,
    bool removeImage = false,
    required bool asksRsvp,
    bool isPinned = false,
    DateTime? eventDate,
    String? eventLocation,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    final patch = <String, dynamic>{
      'content': content,
      'asks_rsvp': asksRsvp,
      'is_pinned': isPinned,
      'event_date': eventDate?.toIso8601String(),
      'event_location': eventLocation,
    };
    if (image != null) {
      patch['image_url'] = await uploadWallImage(
        userId: me,
        bytes: await image.readAsBytes(),
        filename: image.name,
      );
    } else if (removeImage) {
      patch['image_url'] = null;
    }

    await supabase.from('wall_posts').update(patch).eq('id', postId);
    _refresh();
  }

  /// Vote in a locked micro-poll.
  Future<void> votePoll({
    required String pollId,
    required String optionId,
    required String postId,
  }) async {
    final me = currentUserId;
    if (me == null) return;
    await supabase.from('wall_poll_votes').insert({
      'poll_id': pollId,
      'user_id': me,
      'option_id': optionId,
    });
    ref.invalidate(wallPollProvider(postId));
  }

  /// Send an automatic in-app notice reminder (Nazim & In-Charges only).
  Future<void> sendNoticeNudge({
    required String postId,
    required String targetUserId,
  }) async {
    await supabase.rpc('send_wall_nudge', params: {
      'p_post_id': postId,
      'p_target_user_id': targetUserId,
    });
  }

  Future<void> remove(String postId) async {
    await supabase.from('wall_posts').delete().eq('id', postId);
    _refresh();
  }

  /// Answer an invitation, change that answer, or withdraw it.
  ///
  /// [response] null WITHDRAWS. That is deliberately not the same as answering
  /// 'no': "I cannot come" is something the In-Charge can plan around, and
  /// collapsing the two would turn every accidental tap into a head count.
  ///
  /// ⚠️ INSERT, THEN UPDATE ON CLASH — NOT `.upsert()`. THIS WAS BROKEN.
  ///
  /// Every RSVP a member tapped came back "You do not have permission to save
  /// your answer on this wall", including the very first one on a post with no
  /// answers at all.
  ///
  /// `.upsert()` compiles to `INSERT ... ON CONFLICT DO UPDATE SET post_id=…,
  /// user_id=…, response=…` — every column of the payload, not just the one
  /// that changes. And `99u` deliberately revoked table-wide UPDATE here,
  /// granting back only `(response)`, so that nobody can rewrite `post_id` and
  /// move their answer onto a different post. Two of the three columns in that
  /// SET list are therefore forbidden, and Postgres checks column privileges
  /// when it PLANS the statement — not when a conflict actually occurs. So the
  /// refusal did not need an existing row. There never was a first answer.
  ///
  /// This is the second time this exact trap has been sprung: `prayer_log`
  /// failed the same way with `42501` and was fixed with
  /// `.upsert(ignoreDuplicates: true)`. That answer does not work here.
  /// `ON CONFLICT DO NOTHING` needs no UPDATE, but it also does nothing —
  /// changing your mind is the whole point of an RSVP, and it would have
  /// swapped a loud failure for a silent one, which is worse.
  ///
  /// The rule behind both: **a plain `.upsert()` is unusable on any table
  /// whose UPDATE privilege is restricted at all**, whether revoked outright
  /// or narrowed to a column list. Of the nine upserts in this app, the only
  /// two against such tables are the only two that have ever failed.
  ///
  /// So: insert, and fall back to updating the ONE column that may be written.
  /// A first answer stays a single round trip; changing one costs a second.
  /// The clash is also what makes this safe against a double tap — two inserts
  /// race, the loser gets `23505`, and it becomes the update it meant to be.
  ///
  /// The SQL is right and must not be relaxed to suit the client. Granting
  /// table-wide UPDATE back would make `.upsert()` work and would reopen
  /// exactly the hole the column list was written to close.
  Future<void> respond({
    required String postId,
    required String? response,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    if (response == null) {
      await supabase
          .from('wall_post_responses')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', me);
      ref.invalidate(wallRsvpProvider);
      return;
    }

    try {
      await supabase.from('wall_post_responses').insert({
        'post_id': postId,
        'user_id': me,
        'response': response,
      });
    } catch (e) {
      if (!isDuplicateError(e)) rethrow;

      // Only `response`, and only my own row. Both halves matter: the column
      // list is all the grant allows, and the two filters are what
      // `wall_rsvp_update` checks.
      await supabase
          .from('wall_post_responses')
          .update({'response': response})
          .eq('post_id', postId)
          .eq('user_id', me);
    }
    ref.invalidate(wallRsvpProvider);
  }

  /// Every wall query, because a post can be visible on more than one of them
  /// at once — a Circle In-Charge's own wall screen and a member's view of the
  /// same circle are two different providers over one table.
  void _refresh() {
    ref.invalidate(wallFeedProvider);
    ref.invalidate(circleWallProvider);
    ref.invalidate(myPocketWallProvider);
    ref.invalidate(myCircleWallProvider);
    ref.invalidate(orgWallProvider);
    // A deleted post takes its answers with it (ON DELETE CASCADE), and a new
    // one starts with none — either way the tallies on screen are stale.
    ref.invalidate(wallRsvpProvider);
  }
}

/// One circle's wall, summarised — BUILD_18 item 29.
///
/// A circle that has posted nothing still gets a row, with [postId] null. That
/// is the row the Nazim is actually looking for: a wall that has been silent
/// for a month is the finding, and a query that only returned circles WITH a
/// post would hide exactly it.
class CircleWallDigest {
  final String circleId;
  final String circleName;
  final String? postId;
  final String? content;
  final String? authorName;
  final DateTime? postedAt;
  final int replies;

  const CircleWallDigest({
    required this.circleId,
    required this.circleName,
    required this.replies,
    this.postId,
    this.content,
    this.authorName,
    this.postedAt,
  });

  bool get isSilent => postId == null;

  factory CircleWallDigest.fromJson(Map<String, dynamic> json) =>
      CircleWallDigest(
        circleId: json['circle_id'] as String,
        circleName: json['circle_name'] as String? ?? 'Circle',
        postId: json['post_id'] as String?,
        content: json['content'] as String?,
        authorName: json['author_name'] as String?,
        postedAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String),
        replies: (json['replies'] as num?)?.toInt() ?? 0,
      );
}

/// Every circle's wall in one call — the Nazim's look across the org.
///
/// ⚠️ `circle_wall_overview()` IS SECURITY INVOKER (114 §2). It is a
/// convenience over rows the caller may already read, not a way past RLS —
/// which is why no role guard is needed here and why a Circle In-Charge
/// calling it simply gets their own circle back.
@riverpod
Future<List<CircleWallDigest>> circleWallOverview(
    CircleWallOverviewRef ref) async {
  final data = await supabase.rpc('circle_wall_overview');
  return (data as List)
      .map((e) => CircleWallDigest.fromJson(e as Map<String, dynamic>))
      .toList()
    // Newest first, and the silent circles last rather than first: the Nazim
    // opens this to read what is happening, and sorting by "nothing" would put
    // the empty rows at the top of the screen.
    ..sort((a, b) {
      if (a.postedAt == null && b.postedAt == null) {
        return a.circleName.compareTo(b.circleName);
      }
      if (a.postedAt == null) return 1;
      if (b.postedAt == null) return -1;
      return b.postedAt!.compareTo(a.postedAt!);
    });
}

/// One person's answer to one post — BUILD_18 item 10b.
class RsvpResponder {
  final String userId;
  final String name;
  final String? phone;
  final String response;

  const RsvpResponder({
    required this.userId,
    required this.name,
    this.phone,
    required this.response,
  });

  factory RsvpResponder.fromJson(Map<String, dynamic> j) {
    final profile = j['profiles'] as Map<String, dynamic>?;
    return RsvpResponder(
      userId: j['user_id'] as String,
      name: profile?['full_name'] as String? ?? 'Someone',
      phone: profile?['phone'] as String?,
      response: j['response'] as String,
    );
  }
}

/// Who answered one post, by name.
@riverpod
Future<List<RsvpResponder>> rsvpResponders(
    RsvpRespondersRef ref, String postId) async {
  final data = await supabase
      .from('wall_post_responses')
      .select('user_id, response, profiles(full_name, phone)')
      .eq('post_id', postId);

  return (data as List)
      .map((e) => RsvpResponder.fromJson(e as Map<String, dynamic>))
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));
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
@riverpod
Future<List<Map<String, dynamic>>> wallForCircle(
  WallForCircleRef ref,
  String circleId,
) async {
  // Scoped to the circle being read, not to every wall post in the org — see
  // `circleWall`'s own note on why an unfiltered subscription costs a refetch
  // per post per device.
  refreshOnChange(ref,
      table: 'wall_posts', filter: eqFilter('circle_id', circleId));

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url), '
          'programs(name, held_on), circles(name, avatar_url), '
          'pockets(name, avatar_url)')
      .eq('wall_type', 'circle')
      .eq('circle_id', circleId)
      .order('created_at', ascending: false)
      // Ledger, not roster — bounded so it cannot silently truncate at 1000.
      .limit(kPageSize);
  return (data as List).cast<Map<String, dynamic>>();
}

/// The cache key for [wallRsvp]: the posts on screen, in a stable order.
///
/// Sorted, so the same page of posts produces the same key whatever order the
/// list happened to arrive in — an unsorted join would miss the cache on every
/// refetch and re-query for nothing.
String rsvpKey(Iterable<String> postIds) {
  final ids = postIds.toList()..sort();
  return ids.join(',');
}

/// Mark a post as read by current user.
Future<void> markPostRead(String postId) async {
  final me = currentUserId;
  if (me == null) return;
  try {
    await supabase.from('wall_post_reads').insert({
      'post_id': postId,
      'user_id': me,
    });
  } catch (_) {}
}

class WallPollOption {
  final String id;
  final String text;
  final int votes;

  const WallPollOption({
    required this.id,
    required this.text,
    this.votes = 0,
  });
}

class WallPoll {
  final String id;
  final String postId;
  final String question;
  final List<WallPollOption> options;
  final String? myVoteOptionId;
  final int totalVotes;

  const WallPoll({
    required this.id,
    required this.postId,
    required this.question,
    required this.options,
    this.myVoteOptionId,
    this.totalVotes = 0,
  });

  bool get hasVoted => myVoteOptionId != null;
}

@riverpod
Future<WallPoll?> wallPoll(WallPollRef ref, String postId) async {
  final me = currentUserId;
  final pollRow = await supabase
      .from('wall_polls')
      .select('*')
      .eq('post_id', postId)
      .maybeSingle();

  if (pollRow == null) return null;

  final pollId = pollRow['id'] as String;
  final question = pollRow['question'] as String;
  final rawOptions =
      (pollRow['options'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

  final votes = await supabase
      .from('wall_poll_votes')
      .select('user_id, option_id')
      .eq('poll_id', pollId);

  String? myVote;
  final voteCounts = <String, int>{};
  for (final v in (votes as List).cast<Map<String, dynamic>>()) {
    final optId = v['option_id'] as String;
    voteCounts[optId] = (voteCounts[optId] ?? 0) + 1;
    if (v['user_id'] == me) {
      myVote = optId;
    }
  }

  final options = rawOptions.map((o) {
    final optId = (o['id'] ?? '').toString();
    return WallPollOption(
      id: optId,
      text: (o['text'] ?? '').toString(),
      votes: voteCounts[optId] ?? 0,
    );
  }).toList();

  return WallPoll(
    id: pollId,
    postId: postId,
    question: question,
    options: options,
    myVoteOptionId: myVote,
    totalVotes: votes.length,
  );
}

class SeenRecord {
  final String userId;
  final String fullName;
  final String? avatarUrl;
  final String? phone;
  final DateTime? readAt;

  const SeenRecord({
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    this.phone,
    this.readAt,
  });
}

class WallSeenData {
  final List<SeenRecord> seen;
  final List<SeenRecord> unseen;

  const WallSeenData({
    this.seen = const [],
    this.unseen = const [],
  });

  int get totalMembers => seen.length + unseen.length;
}

@riverpod
Future<WallSeenData> wallSeenLedger(
  WallSeenLedgerRef ref, {
  required String postId,
  required String wallType,
  String? circleId,
  String? pocketId,
}) async {
  var memberQuery = supabase
      .from('profiles')
      .select('id, full_name, avatar_url, phone')
      .eq('is_active', true);

  if (wallType == 'circle' && circleId != null) {
    memberQuery = memberQuery.eq('circle_id', circleId);
  } else if (wallType == 'pocket' && pocketId != null) {
    memberQuery = memberQuery.eq('pocket_id', pocketId);
  }

  final membersData = await memberQuery;
  final members = (membersData as List).cast<Map<String, dynamic>>();

  final readsData = await supabase
      .from('wall_post_reads')
      .select('user_id, read_at')
      .eq('post_id', postId);

  final readMap = <String, DateTime>{};
  for (final r in (readsData as List).cast<Map<String, dynamic>>()) {
    final uid = r['user_id'] as String;
    readMap[uid] = DateTime.parse(r['read_at'] as String);
  }

  final seenList = <SeenRecord>[];
  final unseenList = <SeenRecord>[];

  for (final m in members) {
    final uid = m['id'] as String;
    final name = m['full_name'] as String? ?? 'Member';
    final avatar = m['avatar_url'] as String?;
    final phone = m['phone'] as String?;
    final readAt = readMap[uid];

    final record = SeenRecord(
      userId: uid,
      fullName: name,
      avatarUrl: avatar,
      phone: phone,
      readAt: readAt,
    );

    if (readAt != null) {
      seenList.add(record);
    } else {
      unseenList.add(record);
    }
  }

  seenList.sort((a, b) =>
      (b.readAt ?? DateTime(0)).compareTo(a.readAt ?? DateTime(0)));
  unseenList.sort((a, b) => a.fullName.compareTo(b.fullName));

  return WallSeenData(seen: seenList, unseen: unseenList);
}
