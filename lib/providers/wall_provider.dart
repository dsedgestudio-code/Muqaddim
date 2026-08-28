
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

/// ⚠️ EVERY WALL QUERY MUST HINT ITS `profiles` EMBED.
///
///     .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url)')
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

  /// Whether this post invites an answer (`99u` §1).
  ///
  /// Defaults FALSE, and that default is the point: "Aanat is due on the 5th"
  /// with an *I'll attend* button under it teaches people that the control is
  /// decoration. The In-Charge ticks the box when the post is an invitation.
  final bool asksRsvp;

  const WallPost({
    required this.id,
    required this.content,
    required this.imageUrl,
    required this.authorId,
    required this.authorName,
    required this.authorAvatarUrl,
    required this.postedAt,
    required this.editedAt,
    required this.asksRsvp,
    this.programId,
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
      postedAt: DateTime.parse(j['created_at'] as String),
      editedAt: j['updated_at'] == null
          ? null
          : DateTime.parse(j['updated_at'] as String),
      // Null-safe rather than a cast: a client running against a database
      // where 99u has not been applied yet reads every post as an ordinary
      // announcement instead of throwing on a missing column.
      asksRsvp: (j['asks_rsvp'] as bool?) ?? false,
      programId: j['program_id'] as String?,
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
@riverpod
Future<({Map<String, RsvpTally> counts, Map<String, String> mine})> wallRsvp(
    WallRsvpRef ref) async {
  final me = currentUserId;
  if (me == null) return (counts: <String, RsvpTally>{}, mine: <String, String>{});

  final results = await Future.wait([
    supabase.from('wall_rsvp_counts').select('*').limit(kPageSize),
    supabase
        .from('wall_post_responses')
        .select('post_id, response')
        .eq('user_id', me)
        // ponytail: most-recent page only, which matches the page of posts the
        // wall itself loads. Scroll far enough back and an old answer of your
        // own stops being highlighted — page it alongside the wall if walls
        // ever grow past one page.
        .order('created_at', ascending: false)
        .limit(kPageSize),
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

/// The Nazim's wall — one noticeboard for the whole Jamiyat.
///
/// ⚠️ ROUFKA AND IN-CHARGES ONLY, the owner's decision. `wall_select_org`
/// (99v §4) enforces it; every In-Charge holds the Roufka rank plus a flag, so
/// the rank alone covers them, and ordinary members are reached through their
/// own Circle In-Charge instead.
///
/// Ledger, not roster — bounded so it cannot silently truncate at 1000.
@riverpod
Future<List<Map<String, dynamic>>> orgWall(OrgWallRef ref) async {
  refreshOnChange(ref, table: 'wall_posts');

  final data = await supabase
      .from('wall_posts')
      .select('*, profiles!wall_posts_posted_by_fkey(full_name, avatar_url)')
      .eq('wall_type', 'org')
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

    await supabase.from('wall_posts').insert({
      'posted_by': me,
      'wall_type': wallType,
      if (wallType == 'circle') 'circle_id': scopeId,
      if (wallType == 'pocket') 'pocket_id': scopeId,
      'content': content,
      'image_url': imageUrl,
      'asks_rsvp': asksRsvp,
      'program_id': programId,
    });
    _refresh();
  }

  /// Rewrite a post's text, and optionally its image.
  ///
  /// [removeImage] is separate from `image == null` because those are two
  /// different intentions: null means "leave the picture alone", true means
  /// "take it off". Collapsing them would make every text-only edit silently
  /// strip the photo.
  Future<void> edit({
    required String postId,
    required String content,
    XFile? image,
    bool removeImage = false,
    required bool asksRsvp,
  }) async {
    final me = currentUserId;
    if (me == null) return;

    final patch = <String, dynamic>{
      'content': content,
      // Editable, but nobody is re-notified — `wall_posts_notify` is AFTER
      // INSERT only. So turning this ON after the fact only helps people who
      // come back to the wall; the composer says as much.
      'asks_rsvp': asksRsvp,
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
  /// Upsert rather than insert-then-update: the primary key is
  /// `(post_id, user_id)`, so changing your mind is one round trip and cannot
  /// race with itself into a duplicate-key error.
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
    } else {
      await supabase.from('wall_post_responses').upsert({
        'post_id': postId,
        'user_id': me,
        'response': response,
      });
    }
    ref.invalidate(wallRsvpProvider);
  }

  /// Every wall query, because a post can be visible on more than one of them
  /// at once — a Circle In-Charge's own wall screen and a member's view of the
  /// same circle are two different providers over one table.
  void _refresh() {
    ref.invalidate(circleWallProvider);
    ref.invalidate(myPocketWallProvider);
    ref.invalidate(myCircleWallProvider);
    ref.invalidate(orgWallProvider);
    // A deleted post takes its answers with it (ON DELETE CASCADE), and a new
    // one starts with none — either way the tallies on screen are stale.
    ref.invalidate(wallRsvpProvider);
  }
}
