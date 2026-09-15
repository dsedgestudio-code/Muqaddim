import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/leaderboard_period.dart';
import '../../core/ordinal.dart';
import '../../models/leaderboard_standing.dart';
import '../../providers/leaderboard_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/avatar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/lottie_player.dart';
import '../../widgets/streak_badge.dart';
import 'leaderboard_reveal.dart';
import 'leaderboard_summary_sheet.dart';
import 'member_standing_sheet.dart';
import 'role_shell.dart';

/// The three boards, in the segmented control's own order — Spec §4's table.
enum LeaderboardBoard {
  members('Members'),
  circles('Circles'),
  pockets('Pockets');

  final String label;
  const LeaderboardBoard(this.label);

  /// What patch 125's `leaderboard_standing_detail` calls this board. Kept
  /// beside the label so the two names for one board live together rather
  /// than a string literal being typed out at the call site.
  ///
  /// ⚠️ 'member' IS NOT A VALID ARGUMENT TO THAT RPC — it raises 22023. The
  /// member board is live rather than sealed, so there is no snapshot row to
  /// explain. The value exists for completeness; guard on the board before
  /// using it.
  String get rpcBoard => switch (this) {
        LeaderboardBoard.members => 'member',
        LeaderboardBoard.circles => 'circle',
        LeaderboardBoard.pockets => 'pocket',
      };

  /// Whether this board's standings carry a breakdown worth opening.
  /// Every board opens a breakdown now — but not the SAME one.
  ///
  /// ⚠️ THIS WAS `this != LeaderboardBoard.members` AND THE REASON WAS
  /// SOUND: `leaderboard_standing_detail` raises 22023 on the member board
  /// by design, because that board is live and a member has no sealed
  /// snapshot row to explain. What changed is not the reason — it is that
  /// patch 146 added `member_standing_detail()`, a different RPC reading
  /// current figures. So the member board has a sheet at last; it simply is
  /// not this one. See `_openDetail` on the screen.
  bool get hasDetail => true;

  /// True where the breakdown comes from a SEALED snapshot rather than from
  /// figures that move. Only the copy differs — both sheets are real.
  bool get isSealed => this != LeaderboardBoard.members;
}

/// One screen, three boards, one podium.
///
/// ── WHERE THIS SCREEN'S LOOK COMES FROM ───────────────────────────────────
/// Structure, typography, composition and rhythm follow the owner's own
/// reference; colour does not. That is their standing rule — "reference
/// material informs structure… it does not supply colour. Colour comes from
/// the product's own palette" — and it is why the page is Swan Wing and navy
/// rather than the reference's ivory, and why every fill, text and edge below
/// resolves through `theme.dart`.
///
/// The three metals are the one deliberate exception, and a narrow one: gold,
/// silver and bronze are not brand colours, they are what a podium is made of,
/// and the owner asked for them by name. They appear only as edges, caps and
/// numerals — never as a fill behind text — and gold in particular is confined
/// to first place, the laurel and this screen's own standing-card rule. See
/// `_PodiumTier` for the exact division.
///
/// ── THE COMPOSITION, TOP TO BOTTOM ────────────────────────────────────────
///   A flat navy app bar. Then the viewer's own standing as a quiet card with
///   a gold leading rule — NOT a second gradient hero, which is what it was
///   until the podium became the screen's only centrepiece. Then the reveal
///   countdown, then three underlined tabs, then the podium on its own soft
///   ground band, then the ranked list and the building list as ONE grouped
///   card each, then a single hairline close.
///
///   The rule the whole page is tuned to: one object at a time should be
///   loud. Every rejected version of this screen broke it somewhere — a
///   gradient card competing with a gradient podium, three serif names of
///   equal weight under a podium whose job is to name one winner, gold in
///   seven places, or seven floating cards where two would do.
///
/// ── WHY `now` IS A CONSTRUCTOR PARAMETER ──────────────────────────────────
/// The countdown line depends on the calendar day, and the preview goldens'
/// clock is pinned (see `design_preview_test.dart`) precisely because a
/// widget that reads `DateTime.now()` internally rots those goldens the
/// moment the wall clock disagrees with the pin. `DashboardHeader` solves the
/// same problem the same way — a `now` argument the router never has to pass,
/// defaulting to the live clock, that a test can override.
class LeaderboardScreen extends ConsumerStatefulWidget {
  final DateTime? now;

  const LeaderboardScreen({this.now, super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  LeaderboardBoard _board = LeaderboardBoard.members;

  /// Which people the Members tab shows. Defaults to the whole halqa because
  /// that is the board the prizes are decided on; his own circle is the view
  /// he opts into. Remembered for the life of the screen.
  BoardScope _scope = BoardScope.halqa;

  @override
  void initState() {
    super.initState();
    // ⚠️ WITHOUT THIS THE CHAMPION SOMETIMES APPEARS BARE — and looks finished
    // while doing so.
    //
    // The three wreaths are Lotties pinned to their last frame, so there is no
    // motion whose absence would give the game away, and `Lottie.asset` paints
    // NOTHING at all until the JSON is parsed — no placeholder, no fallback.
    // A parse that loses the race to the first paint therefore shows a podium
    // with no laurels, which reads as a design that never had any. Two
    // captures of this screen from identical code, one wreathed and one not,
    // are what surfaced it.
    //
    // Warming on mount overlaps the parse with the standings query this screen
    // is already waiting on, so the artwork is ready by the time there is a
    // podium to sit behind. All three metals, because second and third are
    // separate files and a silver wreath that lost the race is the same bug.
    for (final tier in _PodiumTier.values) {
      warmLottie(tier.laurel);
    }
  }

  /// Guards against a second push within one mount. `LeaderboardRevealGate`
  /// already guarantees once per PERIOD across launches; this is the narrower
  /// in-session guarantee, because `build` runs on every rebuild and the
  /// circle board can deliver data more than once (a pull-to-refresh, a
  /// provider invalidation) inside a single period.
  bool _revealHandled = false;

  /// The crowning, on the first open of a new period.
  ///
  /// ⚠️ SCHEDULED POST-FRAME, NOT PUSHED FROM `build`. Navigating during a
  /// build is an error in itself, and the board's data arrives during one.
  ///
  /// ⚠️ IT NEEDS A CHAMPION, AND ONLY THEN CLAIMS THE PERIOD. An org whose
  /// board has no ranked circle yet has nothing to crown, and claiming the
  /// period there would burn the ceremony on an empty stage — the next period
  /// would be the first one anyone ever saw. So the champion check comes
  /// first and `claim` is only called when there is something to show.
  void _maybeReveal(List<LeaderboardStanding> circles, DateTime now) {
    if (_revealHandled) return;
    // ⚠️ THE TOP THREE, NOT THE CHAMPION. The crowning rises three and tugs
    // them out to a podium, so one standing cannot describe it. Fewer than
    // three is a small org, not an error — the ceremony crowns whoever there
    // is.
    final podium = circles.where((c) => c.isRanked).take(3).toList();
    if (podium.isEmpty) return;
    _revealHandled = true;
    if (!LeaderboardRevealGate.claim(now)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showLeaderboardReveal(
        context,
        podium: podium,
        board: LeaderboardBoard.circles.rpcBoard,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final circles = ref.watch(circleBoardProvider);
    final own = circles.valueOrNull?.where((s) => s.isMine).firstOrNull;

    final clock = widget.now ?? DateTime.now();
    final daysLeft = daysUntilNextLeaderboardReveal(clock);

    // Reads the CIRCLE board whatever tab is showing: the crowning is about
    // the organisation's champion, not about whichever board the viewer
    // happens to have open when they arrive.
    final loaded = circles.valueOrNull;
    if (loaded != null) _maybeReveal(loaded, clock);

    final header = LeaderboardAppBar(
      onHonours: () => context.push(Routes.honours),
    );

    // ── ⚠️ THIS USED TO BE THREE SCAFFOLDS AND A HAZARD NOTE ─────────────
    //
    // The screen had to work out its own chrome: a member's Leaderboard tab
    // sits at index 1, a Nazim's at index 2, and every other role reaches the
    // board by pushing and has no such tab at all. Guessing wrong lit up the
    // wrong tab, and falling through to the plain branch for a role that could
    // only arrive by tab left them with no nav and no back button — no way out
    // short of a force-quit. That actually shipped once.
    //
    // None of it is this screen's problem any more. The two roles that own the
    // board as a tab have their own branch pointing at it (`/nazim/leaderboard`
    // and `/member/leaderboard`), so the shell supplies the nav and marks the
    // right tab; everyone else pushes `/leaderboard` onto the root navigator
    // and `AppHeader` draws them a back button because there is something to
    // pop. One Scaffold, and a third role gaining this tab now costs a branch
    // rather than a case in here.
    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: header,
      body: Column(
        children: [
          // ── ⚠️ ON EVERY TAB, AND IT NAMES WHAT THAT TAB IS ABOUT ───────
          //
          // Two wrong versions preceded this one. First it showed the top
          // MEMBER on all three boards, so the Circles tab named a person
          // above a list of circles and said "Leading the organisation" a
          // third time. Then it was hidden on Circles and Pockets entirely —
          // which fixed the wrong sentence by leaving a hole where the
          // screen's first element should be. Owner, 2026-09-06: "it looks
          // broken."
          //
          // Both were the same mistake: treating the card as decoration
          // rather than as the line of address for whatever board is open.
          // It now follows the tab — the leading circle on Circles, the
          // leading pocket on Pockets, the leading member on Members — and
          // says which of those it is.
          LeaderboardHeaderCard(
            standing: own,
            board: _board,
            topEntity: switch (_board) {
              LeaderboardBoard.circles =>
                ref.watch(circleBoardProvider).valueOrNull?.firstOrNull,
              LeaderboardBoard.pockets =>
                ref.watch(pocketBoardProvider).valueOrNull?.firstOrNull,
              // The scope the reader has chosen — his own circle or the whole
              // halqa. The headline names whoever leads the board he is
              // actually looking at.
              LeaderboardBoard.members => ref
                  .watch(memberBoardProvider(scope: _scope))
                  .valueOrNull
                  ?.firstOrNull,
            },
            topLabel: switch (_board) {
              LeaderboardBoard.circles => 'Leading circle',
              LeaderboardBoard.pockets => 'Leading pocket',
              // ⚠️ THE MEMBERS BOARD IS NOT ALWAYS THE ORGANISATION, AND THIS
              // LABEL USED TO SAY IT WAS.
              //
              // `leaderboard_members()` scopes to the caller's circle when
              // they have one and goes org-wide only when they do not — the
              // comment ten lines above says exactly that. The label did not
              // follow: a member topping their own circle of five was told
              // they were "leading the organisation", and so was a Circle
              // In-Charge looking at a board that contained nobody but their
              // own circle.
              //
              // Overstating someone's standing is not a copy nit. The whole
              // board is a claim about where you stand, and a claim that
              // inflates itself is one nobody can trust the second time.
              LeaderboardBoard.members => profile.circleId == null
                  ? 'Leading the organisation'
                  : 'Leading your circle',
            },
          ),
          // ⚠️ HIDDEN ON THE MEMBERS BOARD, AND THE REASON HAS EXPIRED.
          //
          // It was hidden because `leaderboard_members()` read no snapshot and
          // re-ranked on every call, so "Next ranking in N days" was simply
          // false there. Patch 205 seals the member ranking on the same
          // half-month cycle as the circle and pocket boards, which makes the
          // line TRUE here for the first time.
          //
          // Left hidden on purpose rather than flipped: showing it is a UI
          // decision for the owner, not a consequence of a database patch. The
          // cost of leaving it is that a reader has no way to tell the ranking
          // is sealed — his own numbers move while his place does not.
          if (_board != LeaderboardBoard.members)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  spaceScreen, spaceMedium, spaceScreen, 0),
              child: LeaderboardCountdownLine(daysLeft: daysLeft),
            ),
          LeaderboardTabs(
            selected: _board,
            onSelected: (b) => setState(() => _board = b),
          ),
          // ⚠️ MEMBERS ONLY. Circles and Pockets are org-wide by definition —
          // there is no narrower view of them to switch to, and a toggle that
          // did nothing on two tabs out of three would read as broken.
          if (_board == LeaderboardBoard.members)
            _ScopeToggle(
              selected: _scope,
              onSelected: (s) => setState(() => _scope = s),
            ),
          Expanded(
            child: _BoardBody(
              board: _board,
              async: switch (_board) {
                LeaderboardBoard.members =>
                  ref.watch(memberBoardProvider(scope: _scope)),
                LeaderboardBoard.circles => circles,
                LeaderboardBoard.pockets => ref.watch(pocketBoardProvider),
              },
              onRetry: () => switch (_board) {
                LeaderboardBoard.members =>
                  ref.invalidate(memberBoardProvider(scope: _scope)),
                LeaderboardBoard.circles => ref.invalidate(circleBoardProvider),
                LeaderboardBoard.pockets => ref.invalidate(pocketBoardProvider),
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The screen's own app bar — solid, not the navy→ocean gradient `AppHeader`
/// wears on every other secondary screen.
///
/// ⚠️ A DELIBERATE DEPARTURE FROM `AppHeader`, not an oversight. Every other
/// list screen wears that gradient precisely so the design carries over from
/// the dashboards (see `AppHeader`'s own doc comment). This screen already
/// spends a second gradient two widgets down, on [LeaderboardHeaderCard] —
/// stacking a THIRD gradient band directly above it would have the two
/// fighting for the same attention, which is exactly the "shoved together"
/// look `AppHeader` exists to prevent elsewhere. A flat, solid navy band reads
/// as a frame around the gradient beneath it instead of a competitor to it,
/// and it is what the owner's own reworked mock shows.
///
/// The single action is the screen's one other entry point into
/// `MemberHonoursScreen` — besides the bottom nav and `SharedMoreTiles`, this
/// button is the only way back to a member's own badge grid, now that the
/// member bottom-nav tab that used to open Honours opens this screen instead.
///
/// Public (not `_LeaderboardAppBar`) so the preview golden in
/// `design_preview_test.dart` can render this exact bar — the same reasoning
/// [LeaderboardHeaderCard] and [LeaderboardPodium] are public for.
class LeaderboardAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onHonours;

  const LeaderboardAppBar({required this.onHonours, super.key});

  // ⚠️ `AppHeader`, NOT A BARE `AppBar`, AND THAT IS THE WHOLE FIX.
  //
  // This screen wore a flat deep-navy `AppBar` of its own, which made it one
  // of only two screens in the app with bespoke chrome. It was then changed
  // to inherit the shared `appBarTheme` — and that was WORSE, not better:
  // the theme is the bare fallback, a pale band the colour of the page, while
  // every real screen in this app uses `AppHeader`, the curved navy gradient
  // with the back button. Stripping the navy did not make the leaderboard
  // match the others; it made it match nothing, with no header and no way
  // back. Owner, 2026-09-06: "there is no back button, the curved header is
  // gone, it looks broken."
  //
  // Consistency here means using the same WIDGET the rest of the app uses,
  // not deleting this one's overrides and hoping the default matches.
  AppHeader get _header => AppHeader(
        title: 'Leaderboard',
        actions: [
          IconButton(
            onPressed: onHonours,
            // The owner's mock marks this exact spot with a gold hexagon
            // outline holding a star — see `_HexStarMark` below, shared with
            // `LeaderboardClosingOrnament` at the bottom of the screen so the
            // one motif is built once rather than twice.
            icon: const _HexStarMark(size: 24),
            tooltip: 'My honours',
          ),
        ],
      );

  @override
  Size get preferredSize => _header.preferredSize;

  @override
  Widget build(BuildContext context) {
    return _header;
  }
}

/// The hexagon-outline-holding-a-star mark from the owner's mock — the
/// app-bar action here, and the small closing flourish on
/// [LeaderboardClosingOrnament]. Built from two stock Material glyphs rather
/// than a bespoke asset: at the sizes either call site uses it (14–24px) a
/// drawn badge icon and an outline star centred on it is indistinguishable
/// from a custom glyph, and there is exactly one of these in the app, which
/// does not clear the bar for sourcing a dedicated SVG.
class _HexStarMark extends StatelessWidget {
  final double size;

  /// The colour is the season's highlight, resolved in [build] rather than
  /// passed in: this mark is built inside an app bar getter that has no
  /// context of its own.
  const _HexStarMark({required this.size});

  @override
  Widget build(BuildContext context) {
    final c = context.highlight;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.hexagon_outlined, size: size, color: c),
          Icon(Icons.star_rounded, size: size * 0.46, color: c),
        ],
      ),
    );
  }
}

/// "Next ranking in X days" — computed entirely offline from
/// [leaderboardPeriodIndex]'s arithmetic. No server call and no loading
/// state: unlike the boards themselves this never fails, because it never
/// asks anyone for anything.
///
/// ⚠️ NOT SHOWN ON THE MEMBERS BOARD — see the conditional in
/// `LeaderboardScreen.build` for why. This widget itself stays honest about
/// only the two boards where a reveal date is a true thing to say; it is the
/// call site's job to not call it where it is not.
///
/// Public (not `_CountdownLine`) so the preview golden in
/// `design_preview_test.dart` renders this exact widget rather than a
/// hand-copied approximation of it — the same reasoning [LeaderboardHeaderCard]
/// and [LeaderboardRow] are public for.
class LeaderboardCountdownLine extends StatelessWidget {
  final int daysLeft;

  const LeaderboardCountdownLine({required this.daysLeft, super.key});

  @override
  Widget build(BuildContext context) {
    final text = switch (daysLeft) {
      0 => 'Rankings are in today',
      1 => 'Next ranking in 1 day',
      _ => 'Next ranking in $daysLeft days',
    };
    // ⚠️ `textSecondary`, NOT `textMuted` — measured, not eyeballed.
    // `colorTextMuted` (#6B7C90) on `colorSurface` (#F7FAFD), the light-mode
    // pair this line actually renders on, is **4.08:1** against the WCAG AA
    // floor of 4.5:1 for normal text — it fails, despite `theme.dart`'s own
    // comment on the token claiming 4.6:1 (that figure was not reproduced
    // here and this line does not rely on it). `textSecondary` (#5A6E85) on
    // the same surface measures **5.01:1**, comfortably clearing AA, and its
    // dark-mode pairing (`colorDarkTextSec` on `colorDarkBg`) is nowhere close
    // to the floor either (~9.5:1), so this is safe in both themes.
    final color = context.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule_rounded, size: 14, color: color),
        const SizedBox(width: spaceMicro),
        Text(text, style: AppTextStyles.labelSmall.copyWith(color: color)),
      ],
    );
  }
}

/// The standing card at the top of the screen — the viewer's own position.
///
/// [standing] is the caller's own row on the CIRCLE board specifically,
/// whatever board is currently selected below — the header answers "where do
/// I stand", not "what am I looking at". It is null for a Nazim, Finance, a
/// Library Rufqa, a Bazm In-Charge or a pocket-only member: none of them
/// belongs to a circle.
///
/// ── ⚠️ AND THAT USED TO BE THE END OF IT ─────────────────────────────────
/// This card spent that case apologising — "You are not part of a circle, so
/// there is no standing to show here" — at the top of the screen, above an
/// empty members board (patch 139 fixed the board). The most senior account
/// in the organisation opened the leaderboard onto a dead end that was
/// accurate and worth nothing.
///
/// So when there is no own-standing to show, [topMember] takes the slot: the
/// person leading the whole organisation. The card still answers a question
/// the viewer actually has, and for a Nazim it is a better question than the
/// one they cannot ask. Owner instruction, 2026-09-05.
///
/// ⚠️ IT MUST NOT READ AS THE VIEWER'S OWN RANK. The "YOUR CURRENT RANK"
/// ordinal is deliberately absent from that branch — a big numeral beside
/// somebody else's name is the one way this card could lie.
///
/// ── IT USED TO BE A NAVY GRADIENT WALL. IT IS NOT ANY MORE ────────────────
/// Two things forced that: the podium below is now a navy stage, so a navy
/// gradient card directly above it put two dark slabs back to back with the
/// eye unable to say which was the subject; and the trophy watermark bleeding
/// off its right edge was named in the owner's brief specifically — "no giant
/// obvious trophy watermark". Both are gone.
///
/// What replaces them is quieter and does more work: a plain card, a gold rule
/// down its leading edge, and the ordinal set large in the display face on the
/// right. The screen now has exactly one hero, which is the podium, and this
/// card reads as the line of address before it rather than a rival to it.
/// The header card's no-circle branch: who is leading the organisation.

/// The standing's entity id when it names a PERSON, else null.
///
/// ⚠️ `entityId` MEANS THREE DIFFERENT THINGS depending on the tab: a profile
/// on Members, a circle on Circles, a pocket on Pockets. Only the first can
/// wear the Nazim's insignia, and only the first may be passed to
/// `Avatar.person`. Passing a circle id would never match and so would never
/// misdraw — but it would put a false claim in the code, and the next reader
/// would believe it.
String? _personIdOf(LeaderboardStanding s, LeaderboardBoard board) =>
    board == LeaderboardBoard.members ? s.entityId : null;

/// A standing's face, as a person or as an entity — never guessed.
Widget _face(LeaderboardStanding s, LeaderboardBoard board, MedallionSize size) {
  final id = _personIdOf(s, board);
  return id == null
      ? Avatar.entity(url: s.avatarUrl, name: s.displayName, size: size)
      : Avatar.person(
          url: s.avatarUrl, name: s.displayName, profileId: id, size: size);
}

class _LeadingTheOrg extends StatelessWidget {
  final LeaderboardStanding? top;
  final String label;

  /// Which board this is naming the leader of — the insignia may only be drawn
  /// when that leader is a person. See [_personIdOf].
  final LeaderboardBoard board;

  const _LeadingTheOrg(
      {required this.top, required this.label, required this.board});

  @override
  Widget build(BuildContext context) {
    final t = top;
    if (t == null) {
      // Nobody to name yet — a fresh organisation, or a board still loading.
      // A plain line is still the honest answer HERE, where there is
      // genuinely nothing to put in its place.
      return Row(
        children: [
          IconMedallion(
            icon: Icons.emoji_events_rounded,
            color: context.accent,
            size: MedallionSize.medium,
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Text(
              'Nothing ranked yet. This is where the leader will appear.',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.textSecondary),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        _face(t, board, MedallionSize.medium),
        const SizedBox(width: spaceMedium),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headlineMedium
                    .copyWith(color: context.textPrimary),
              ),
              const SizedBox(height: spaceMicro),
              // ⚠️ THIS LINE IS LOAD-BEARING. It is the only thing telling
              // the viewer that the name above is not their own standing.
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: spaceMedium),
        // The streak, not an ordinal. `topMember` is always first place, so
        // a "1st" here would carry no information — the streak is the figure
        // that says how far ahead they actually are.
        Flexible(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: StreakBadge(streak: t.streak),
          ),
        ),
      ],
    );
  }
}

class LeaderboardHeaderCard extends StatelessWidget {
  final LeaderboardStanding? standing;

  /// Whoever leads the board currently open. Shown only when [standing] is
  /// null. Null itself on a board that has nobody yet, which is a real state
  /// on a fresh org — the card falls back to a plain line in that case.
  final LeaderboardStanding? topEntity;

  /// What that leader is leading — "Leading circle", "Leading pocket",
  /// "Leading the organisation".
  ///
  /// ⚠️ PASSED IN RATHER THAN HARDCODED. It said "Leading the organisation"
  /// on all three boards, which is only true on one of them.
  final String topLabel;

  /// Which board is open. Decides whether the face on this card belongs to a
  /// PERSON, and so whether it may carry the Nazim's insignia — see
  /// [_personIdOf].
  final LeaderboardBoard board;

  const LeaderboardHeaderCard({
    required this.standing,
    required this.board,
    this.topEntity,
    this.topLabel = 'Leading the organisation',
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final isDark = context.isDark;

    return Container(
      margin:
          const EdgeInsets.fromLTRB(spaceScreen, spaceLarge, spaceScreen, 0),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
        boxShadow: isDark ? null : context.shadowSoft,
      ),
      // The gold rule is drawn by the clip, not by a `Border` — a `Border`
      // with one thick side rounds its own corners against the card's radius
      // and produces a tapering wedge rather than a rule.
      clipBehavior: Clip.antiAlias,
      // ⚠️ A `Stack`, NOT AN `IntrinsicHeight` + `Row`. The rule has to run the
      // card's full height, and a Row of [rule, content] only does that under
      // `IntrinsicHeight` — which puts the whole card into intrinsic sizing,
      // where `Expanded` no longer absorbs the remainder and `FittedBox` no
      // longer sees a bounded width. Both stop working exactly when they are
      // needed: the card overflowed by 83px at 320dp × 1.6 text, and
      // `layout_overflow_test.dart` caught it. A positioned strip behind
      // ordinary padded content stretches to whatever height the content
      // takes, with no intrinsic pass at all.
      child: Stack(
        children: [
          // 4px of gold down the leading edge. Gold as a STROKE on a light
          // ground is safe — it is gold as TEXT that measures 1.25:1 there,
          // which is the distinction the rest of this file keeps.
          const Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: ColoredBox(color: _goldLeaf),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                4 + spaceStandard, spaceStandard, spaceStandard, spaceStandard),
            child: s == null
                ? _LeadingTheOrg(top: topEntity, label: topLabel, board: board)
                : Row(
                    children: [
                      _face(s, board, MedallionSize.medium),
                      const SizedBox(width: spaceMedium),
                      Expanded(
                        flex: 5,
                        // ⚠️ NO EYEBROW LABEL ABOVE THE CIRCLE NAME. A
                        // kicker over a heading is banned outright in this
                        // app's quality bar — "the heading carries its own
                        // weight" — and this card is doubly redundant
                        // about it: it is the top card of the viewer's OWN
                        // leaderboard, so "your circle" is the only thing
                        // it could possibly be showing.
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.headlineMedium
                                  .copyWith(color: context.textPrimary),
                            ),
                            const SizedBox(height: spaceMicro),
                            Text(
                              // ⚠️ NEVER `s.rankPosition` UNGUARDED — it
                              // is null whenever `isRanked` is false, by
                              // construction (see the model's doc
                              // comment), so this branch is the only thing
                              // standing between a real number and a
                              // building circle rendering a misleading one.
                              s.isRanked
                                  ? 'Keep pushing. The top is close.'
                                  : 'Building — not yet ranked',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall
                                  .copyWith(color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      // The ordinal, set large in the display face — the
                      // one figure this card exists to deliver. A building
                      // circle has no position, so it gets nothing here
                      // rather than a placeholder: the line above already
                      // says what state it is in.
                      //
                      // ⚠️ THE OVERLINE IS NOT THE BANNED KICKER. This
                      // app's quality bar forbids a label stacked over a
                      // HEADING — "the heading carries its own weight" —
                      // and the circle name to the left still obeys that.
                      // A bare "2nd" is not a heading, it is a numeral
                      // floating at the card's right edge with nothing
                      // saying what it counts; labelling it is what turns
                      // it from a detached figure into a status indicator
                      // attached to the circle beside it.
                      //
                      // NAVY, NOT GOLD AND NOT CYAN. Gold on this screen
                      // belongs to first place, the laurel and this card's
                      // own leading rule; the viewer's own standing is
                      // second place today and would be claiming the
                      // winner's colour.
                      if (s.isRanked) ...[
                        const SizedBox(width: spaceMedium),
                        // ⚠️ `FittedBox`, NOT A FIXED BLOCK. "YOUR CURRENT
                        // RANK" is 17 characters of tracked uppercase; at
                        // 1.6x text scale on a 320dp phone it is wider
                        // than the card, and the name beside it has
                        // already given up everything it can. Scaling the
                        // whole indicator down keeps the label and the
                        // ordinal in proportion to each other, which
                        // shrinking only the label would not — see
                        // `layout_overflow_test.dart`'s header-card cases,
                        // which caught this.
                        // `Flexible`, so the `FittedBox` inside it has a
                        // BOUNDED width to scale into. A `Row` hands its
                        // non-flexible children unbounded main-axis
                        // constraints, and a `FittedBox` under those never
                        // shrinks — it reports its natural size and the row
                        // overflows anyway, which is exactly what shipped.
                        Flexible(
                          flex: 4,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'YOUR CURRENT RANK',
                                  // Smaller and tighter than the shared
                                  // `overline` token: at its default size this
                                  // label is wider than the circle name beside
                                  // it, which pushed the line of address onto
                                  // two lines and made the card taller than
                                  // anything on it warranted.
                                  style: AppTextStyles.overline.copyWith(
                                    color: context.textMuted,
                                    fontSize: 9,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: spaceMicro),
                                Text(
                                  ordinal(s.rankPosition!),
                                  style: AppTextStyles.podiumName.copyWith(
                                    color: context.textPrimary,
                                    fontSize: 27,
                                    height: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The three boards, as an underlined tab row.
///
/// ⚠️ NOT A `SegmentedButton` ANY MORE. Material's segmented control is a
/// chrome-heavy widget — a filled capsule, a full-height outline, a 40pt
/// minimum row — and on this screen it rendered as the loudest object above
/// the fold, competing with the podium it is only meant to introduce. Six
/// other screens still use the shared `segmentedButtonTheme` and are untouched;
/// this one screen swaps it for three labels and a gold underline, which is
/// what the owner's brief asked for by name ("elegant, integrated tabs").
///
/// Public so the preview golden renders this exact widget rather than a
/// hand-built approximation — the same reasoning [LeaderboardHeaderCard] and
/// [LeaderboardPodium] are public for. The previews previously assembled a
/// `SegmentedButton` inline with a copy of the screen's own styling, which is
/// precisely how a golden stops describing the screen it is named after.
class LeaderboardTabs extends StatelessWidget {
  final LeaderboardBoard selected;
  final ValueChanged<LeaderboardBoard> onSelected;

  const LeaderboardTabs({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      // No bottom padding: the podium's own wreath needs to sit close under the
      // tabs, and the underline already separates them.
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceLarge, spaceScreen, 0),
      child: Row(
        children: [
          for (final b in LeaderboardBoard.values)
            Expanded(
              child: InkWell(
                onTap: () => onSelected(b),
                borderRadius: BorderRadius.circular(radiusSmall),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: spaceSmall),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        b.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: b == selected
                              ? context.textPrimary
                              : context.textMuted,
                          fontWeight:
                              b == selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: spaceSmall),
                      // The unselected tabs keep a hairline rather than
                      // nothing, so the row reads as one rule with a lit
                      // segment — not three labels one of which happens to be
                      // underlined.
                      Container(
                        height: 2,
                        color: b == selected
                            ? context.textPrimary
                            : context.hairline,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The top three, as three platforms standing on the page.
///
/// ── IT WAS A NAVY CARD FOR ONE ROUND, AND THAT WAS THE WRONG FIX ──────────
/// The diagnosis behind that version was real — gold, silver and bronze are
/// all light values and the light page is lighter still, so metal painted flat
/// on it washes out. The remedy was wrong: putting the whole top three on a
/// dark panel solved the contrast problem by making the podium a single giant
/// container, which then dominated the screen and read as boxed in. The
/// owner's words: "let the 3 podium levels exist as separate architectural
/// elements on the light background… a composed award stage rather than a
/// card."
///
/// So the metal problem is solved where it actually lives instead. A platform
/// is not a flat swatch of its metal: it is an ivory or pale-blue or warm-grey
/// SURFACE with a thin structural edge, a lighter cap along its top, and its
/// metal spent only on the numeral and (for first place alone) that cap. Metal
/// as an edge and a figure holds against a light ground; metal as a fill never
/// did.
///
/// ── HOW THE COMPOSITION IS HELD TOGETHER ──────────────────────────────────
/// TWO ROWS, NOT THREE COLUMNS. Platforms in one row, names and figures in a
/// second. A single row of full-height columns cannot keep both baselines: the
/// moment one circle's name wraps to two lines, a bottom-aligned column pushes
/// its own platform upward and the podium's shared floor breaks. Splitting the
/// rows fixes both baselines independently, and both rows carry the same
/// flexes so every column stays in one vertical line.
///
/// A SUBTLE GROUND, NOT A CARD. The band behind the podium is a three-stop
/// gradient that fades in from the page and back out to it, with no border and
/// no radius. It gives the hero somewhere to stand — the "large light areas
/// feel unfinished" note — without becoming another rectangle.
///
/// EVERY SLOT IS ALWAYS EMITTED, EVEN WHEN EMPTY. An org with one ranked
/// circle used to hand its whole width to the champion, whose laurel then
/// scaled to the full screen. Emitting an empty `Expanded` for a missing place
/// keeps the champion at its own share of the width and centred, so two
/// circles read as a podium missing its third step rather than as a different
/// layout. See `leaderboard_podium_test.dart` for the 1-, 2- and 3-entry
/// cases.
class LeaderboardPodium extends StatelessWidget {
  final List<LeaderboardStanding> standings;
  final LeaderboardBoard board;

  const LeaderboardPodium({
    required this.standings,
    required this.board,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final champion = standings.elementAtOrNull(0);
    // No first place means no podium at all — not an empty stage. Callers only
    // pass ranked rows, so this is the "board has nothing ranked yet" case.
    if (champion == null) return const SizedBox.shrink();
    final second = standings.elementAtOrNull(1);
    final third = standings.elementAtOrNull(2);

    final isDark = context.isDark;
    final band = isDark
        ? context.insetSurface.withValues(alpha: 0.9)
        : context.insetSurface.withValues(alpha: 0.85);

    // ⚠️ ALL THREE PLINTHS OPEN THE BREAKDOWN, ON A SEALED BOARD ONLY.
    // The member board is live, so a member has no snapshot row to explain and
    // `leaderboard_standing_detail` raises 22023 on it by design — which is
    // what `board.hasDetail` still guards.
    //
    // Second and third used to be inert, on the reasoning that "a podium where
    // every plinth is tappable but only one has something to say is worse than
    // one obvious affordance". The premise was wrong: the RPC is keyed on
    // `(board, entity_id)` and never on rank, so second and third always had
    // exactly as much to say as first. Owner instruction, 2026-09-05.
    // ⚠️ TWO SHEETS, CHOSEN BY BOARD. The circle and pocket boards are
    // sealed, so their sheet explains the frozen figures the rank was
    // computed from. The member board is live, so its sheet reads current
    // ones and says so. Sending a member id to the sealed RPC raises 22023
    // — deliberately, and this is the branch that keeps that promise.
    void openSummary(LeaderboardStanding s) {
      if (board == LeaderboardBoard.members) {
        showMemberStanding(
          context,
          profileId: s.entityId,
          rank: s.isRanked ? s.rankPosition : null,
        );
      } else {
        showLeaderboardSummary(context, standing: s, board: board.rpcBoard);
      }
    }

    Widget platform(LeaderboardStanding? s, _PodiumTier tier) => Expanded(
          flex: tier.flex,
          child: s == null
              ? const SizedBox.shrink()
              : _PodiumPlatform(
                  standing: s,
                  tier: tier,
                  onTap: board.hasDetail ? () => openSummary(s) : null,
                ),
        );

    Widget caption(LeaderboardStanding? s, _PodiumTier tier) => Expanded(
          flex: tier.flex,
          child: s == null
              ? const SizedBox.shrink()
              : _PodiumCaption(
                  standing: s,
                  tier: tier,
                  board: board,
                  onTap: board.hasDetail ? () => openSummary(s) : null,
                ),
        );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // ⚠️ NEVER `Colors.transparent` AS A GRADIENT STOP. It is
          // transparent BLACK, so interpolating to it drags every pixel in
          // between through grey — this band shipped once looking like a
          // dirty slab laid over the page, which is worse than the card it
          // replaced. The same colour at zero alpha fades to nothing.
          colors: [band.withValues(alpha: 0), band, band.withValues(alpha: 0)],
          stops: const [0.0, 0.58, 1.0],
        ),
      ),
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, 0, spaceScreen, spaceMedium),
      child: Column(
        children: [
          Row(
            // The platforms' floor. Every plinth's BASE lands on this line;
            // their tops step because their heights differ, which is the
            // whole reason a podium reads as a hierarchy.
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              platform(second, _PodiumTier.second),
              platform(champion, _PodiumTier.champion),
              platform(third, _PodiumTier.third),
            ],
          ),
          const SizedBox(height: spaceMedium),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              caption(second, _PodiumTier.second),
              caption(champion, _PodiumTier.champion),
              caption(third, _PodiumTier.third),
            ],
          ),
        ],
      ),
    );
  }
}

/// ── THE THREE METALS ARE FIXED HEXES, DELIBERATELY ────────────────────────
/// An earlier pass derived them from palette tokens — bronze was
/// `colorDarkTextSec`, silver was `colorTextMuted` lerped toward white. That
/// held right up until the palette was reverted, at which point
/// `colorDarkTextSec` became `#9FB4D0` and third place quietly started
/// rendering in cool blue-grey. Bronze had stopped being bronze and nothing
/// failed.
///
/// Gold, silver and bronze are not brand colours that should track a theme;
/// they are the same three metals on every podium ever built, and a palette
/// change must not silently repaint them.
///
/// ⚠️ GOLD IS SPENT IN EXACTLY THREE PLACES ON THIS SCREEN, AND NOWHERE ELSE:
/// first place's numeral, first place's platform cap and tile ring, and the
/// laurel. The standing card's leading rule is the one deliberate exception —
/// it is the viewer's own line of address. Everything else is navy, blue,
/// ivory or muted grey. Gold sprayed wider was the note "risks making the
/// interface feel themed rather than premium", and the app bar mark, the tab
/// underline and the closing ornament were each carrying some of it.
const Color _goldLeaf = Color(0xFFE0B54F);

/// The three tiers: how tall the plinth stands, how wide the column is, and
/// what each surface is made of. One place to change a platform rather than
/// several call sites agreeing by hand.
///
/// The faces are SURFACES, not tinted metal — see [LeaderboardPodium]'s doc
/// comment. `faceTop`/`faceBottom` are the plinth's own lit gradient, `edge`
/// is its structural hairline, `cap` is the line along its top, and `numeral`
/// is the only place each tier's colour reads as a colour.
enum _PodiumTier {
  champion(
    flex: 4,
    height: 76,
    laurel: 'assets/lottie/laurels.json',
    faceTop: Color(0xFFFFFFFF),
    faceBottom: Color(0xFFEDF2F8),
    edge: Color(0xFFDCE4EF),
    cap: _goldLeaf,
    // Deeper than `_goldLeaf` — this is the one place a metal is spent as a
    // GLYPH on a near-white face, and #E0B54F there measures about 1.9:1.
    // The cap, the ring and the laurel keep the lighter gold because they are
    // strokes and shapes; a numeral has to be read.
    numeral: Color(0xFFB98A2E),
    darkEdge: Color(0x59E0B54F),
    darkNumeral: _goldLeaf,
  ),
  second(
    flex: 3,
    height: 56,
    laurel: 'assets/lottie/muqaddim_laurel_silver.json',
    faceTop: Color(0xFFF3F6FA),
    faceBottom: Color(0xFFE0E7F0),
    edge: Color(0xFFCFD9E6),
    cap: Color(0xFFD8E0EA),
    numeral: Color(0xFF8B9CB2),
    darkEdge: Color(0xFF33415A),
    darkNumeral: Color(0xFF8B9CB2),
  ),
  third(
    flex: 3,
    height: 44,
    laurel: 'assets/lottie/muqaddim_laurel_bronze.json',
    faceTop: Color(0xFFF8F2EA),
    faceBottom: Color(0xFFEBE0D0),
    edge: Color(0xFFDCCDB8),
    cap: Color(0xFFE4D6C2),
    numeral: Color(0xFFB08A62),
    darkEdge: Color(0xFF4E4133),
    darkNumeral: Color(0xFFB08A62),
  );

  final int flex;
  final double height;

  /// The wreath behind this tier's tile — one Lottie per metal, all three the
  /// same artwork in a different colour. Second and third are NOT a tinted
  /// copy of the gold one: a Lottie's fills are baked into its JSON, and
  /// retinting one at runtime means a `ValueDelegate` matching layer names
  /// that the next re-export can rename without anything failing. Three files
  /// is the smaller risk.
  final String laurel;
  final Color faceTop;
  final Color faceBottom;
  final Color edge;
  final Color cap;
  final Color numeral;
  final Color darkEdge;
  final Color darkNumeral;

  const _PodiumTier({
    required this.flex,
    required this.height,
    required this.laurel,
    required this.faceTop,
    required this.faceBottom,
    required this.edge,
    required this.cap,
    required this.numeral,
    required this.darkEdge,
    required this.darkNumeral,
  });

  bool get isChampion => this == _PodiumTier.champion;
}

/// One plinth, with its tile resting on it and its metal's laurel behind both.
///
/// ⚠️ THE PLATFORM IS PAINTED LAST, AND THAT IS WHAT MAKES IT ARCHITECTURE.
/// The laurel's base and the tile's foot both pass BEHIND it. A wreath whose
/// every leaf is fully visible reads as a sticker applied next to the winner;
/// one whose lower branches disappear into the plinth reads as part of the
/// structure — which is the difference the owner named between "decorative"
/// and "structural". Same for the tile: overlapping the cap by a couple of
/// pixels is what anchors it to its own step instead of leaving it floating
/// above one.
class _PodiumPlatform extends StatelessWidget {
  final LeaderboardStanding standing;
  final _PodiumTier tier;

  /// Non-null only for first place on a sealed board — see
  /// [LeaderboardPodium]'s own comment on why the other two are inert.
  final VoidCallback? onTap;

  const _PodiumPlatform({
    required this.standing,
    required this.tier,
    this.onTap,
  });

  // Headroom above the tile comes from `_Laurel.airAbove` — the wreath's own
  // arithmetic, not a constant guessed here. A fixed 14 was correct for the
  // old 612×452 SVG and silently wrong for the square Lottie that replaced it:
  // the wreath simply drew over the tabs above.

  @override
  Widget build(BuildContext context) {
    final isChampion = tier.isChampion;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        // First place's tile is sized from its own column so the laurel around
        // it always fits; the other two are fixed, because a tile that grows
        // with the screen and one that does not would drift apart.
        final tileBox = isChampion ? (w * 0.42).clamp(46.0, 72.0) : 46.0;
        final air = _Laurel.airAbove(width: w, tileBox: tileBox);
        // 2px of overlap: the tile sits ON the cap, not above it.
        final tileBottom = tier.height - 2;

        return GestureDetector(
          onTap: onTap,
          // `opaque`, so the transparent margin of the wreath's own square is
          // not a live target: without it the champion's hit area would be a
          // 190pt box overlapping second and third place's columns, and a tap
          // aimed at second place would open first place's breakdown.
          behavior: onTap == null
              ? HitTestBehavior.deferToChild
              : HitTestBehavior.opaque,
          child: SizedBox(
            height: tileBottom + tileBox + air,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                // ⚠️ ALL THREE ARE WREATHED, AND THE WREATHS OVERLAP EACH OTHER'S
                // COLUMNS — ON PURPOSE, AND SAFELY.
                //
                // Each wreath's frame is 3.1× its tile because the Lottie is
                // drawn inside a square with a wide transparent margin; only
                // about 62% of that frame is artwork. The frames do overlap
                // horizontally at these sizes. The DRAWN parts do not: champion
                // 119pt and second 88pt of artwork, centre-to-centre 130pt, so
                // there are ~27pt of clear air between the nearest leaves. The
                // margins that cross are transparent, and the `Stack` is
                // `Clip.none`, so nothing is cut and nothing overflows.
                //
                // If a tile size or the flexes change, that is the sum to redo:
                // (drawn_champion + drawn_neighbour) / 2 must stay under half the
                // two columns' combined width.
                Positioned(
                  // Centred on the tile's own centre, so the wreath closes
                  // around it rather than sitting above or behind its foot.
                  bottom: tileBottom +
                      tileBox / 2 -
                      _Laurel.sideFor(width: w, tileBox: tileBox) / 2,
                  child: _Laurel(
                    asset: tier.laurel,
                    metal: context.isDark ? tier.darkNumeral : tier.numeral,
                    width: w,
                    tileBox: tileBox,
                  ),
                ),
                Positioned(
                  bottom: tileBottom,
                  child:
                      _PodiumTile(standing: standing, tier: tier, box: tileBox),
                ),
                // Last child, so it occludes the laurel's base and the tile's
                // foot — see this class's own doc comment.
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: _Plinth(tier: tier, rank: standing.rankPosition),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The plinth itself: a lit face, a thin structural edge, a cap along the top,
/// and the rank set into it.
class _Plinth extends StatelessWidget {
  final _PodiumTier tier;
  final int? rank;

  const _Plinth({required this.tier, required this.rank});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final numeral = isDark ? tier.darkNumeral : tier.numeral;

    return Container(
      height: tier.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [context.hairline, context.cardSurface]
              : [tier.faceTop, tier.faceBottom],
        ),
        border: Border.all(color: isDark ? tier.darkEdge : tier.edge),
        borderRadius: const BorderRadius.vertical(
            top: Radius.circular(6), bottom: Radius.circular(3)),
        // Restrained, and light mode only. A navy shadow is invisible on a
        // near-black page, and faking one lighter gives away a dark theme
        // built by tinting a light one — the rule `AppCard` already documents.
        boxShadow: isDark ? null : context.shadowSoft,
      ),
      child: Column(
        children: [
          // The cap. Gold on first place, a neutral hairline on the other two —
          // the tier's own colour appears at full strength exactly once, and on
          // second and third that once is the numeral.
          Container(
            height: tier.isChampion ? 3 : 2,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            color: isDark && !tier.isChampion ? tier.darkEdge : tier.cap,
          ),
          Expanded(
            child: Center(
              // ⚠️ NOT AN OVERSIZED DECORATIVE FIGURE. It was 40pt for a round
              // and read as a graphic bolted onto the plinth rather than a
              // number cut into it. `rank` is only ever null for a building
              // entry, which never reaches the podium.
              child: Text(
                rank == null ? '—' : '$rank',
                style: AppTextStyles.podiumName.copyWith(
                  color: numeral,
                  fontSize: tier.isChampion ? 26 : 19,
                  height: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The gold laurel behind first place's tile.
///
/// ── SIZED AGAINST THE TILE, NOT AGAINST THE COLUMN ────────────────────────
/// This has been wrong at 1.42×, 1.9×, 2.15× and again at "the full column
/// width with the tile sized to the opening between the branches". The last of
/// those was arithmetic aimed at the wrong target: it kept the tile clear of
/// both branches, which produced a wreath standing beside the winner rather
/// than around them. The owner's own reference has the tile IN FRONT, covering
/// the branches' inner tips, and the note is explicit — "partially hidden
/// behind the avatar/platform".
///
/// So the wreath is [_spread]× the tile and centred on it: wide enough that
/// both branches clear the tile's edges and close above it, tight enough that
/// it reads as one emblem. Its base runs behind the plinth, which is what
/// stops it looking like two branches parked either side.
///
/// The asset ships filled `#E0B54F` and is left authored — no `colorFilter`.
/// The one applied earlier repainted it in Quicksand, which measures 1.25:1 on
/// the light page and rendered the whole wreath invisible.
/// The gold laurel behind first place's tile — one Lottie, played two ways.
///
/// ── STILL ON THE PODIUM, ANIMATED AT THE CROWNING ─────────────────────────
/// `assets/lottie/laurels.json` replaced the flat SVG, and the resting podium
/// does NOT play it. A wreath that redraws itself every time someone opens the
/// Leaderboard is a party trick that gets old on the second visit, and it
/// competes with the reveal ceremony — which is the one moment the animation
/// is actually for.
///
/// So [animate] false pins the controller at the composition's last frame and
/// leaves it there: the same artwork as the animation, held still, which is
/// what "a static version of the same animation" means without shipping a
/// second asset that could drift from the first. [animate] true runs it once,
/// for the crowning, and calls [onComplete] when it lands.
///
/// ── SIZED AGAINST THE TILE, NOT AGAINST THE COLUMN ────────────────────────
/// This was wrong at 1.42×, 1.9×, 2.15× and again at "the full column width
/// with the tile sized to the opening between the branches". The last of those
/// was arithmetic aimed at the wrong target: it kept the tile clear of both
/// branches, which produced a wreath standing beside the winner rather than
/// around them. The owner's reference has the tile IN FRONT, covering the
/// branches' inner tips — "partially hidden behind the avatar/platform".
///
/// The Lottie's composition is SQUARE (1080×1080), where the SVG's viewBox was
/// 612×452. A square wreath at the same spread stands much taller than the old
/// one, so [_spread] is lower than the SVG's 2.45 and [heightFor] is what the
/// platform reserves above the tile — the call site must not re-derive it, or
/// the two go out of step the next time either changes.
class _Laurel extends StatefulWidget {
  /// Which metal's wreath — see `_PodiumTier.laurel`.
  final String asset;

  /// The tier's metal, for the fallback glyph only. A bronze wreath that
  /// failed to load must not degrade to a gold mark.
  final Color metal;

  /// The column's own width — the wreath never exceeds it, or at 320dp it
  /// would overhang into second place's column.
  final double width;
  final double tileBox;

  // ⚠️ NO `animate` FLAG YET, DELIBERATELY. The obvious next parameter here is
  // `animate: true` for the crowning — and adding it now would ship a switch
  // nothing can flip, which is the "built at both ends, connected at neither"
  // failure this project keeps finding (and `101` deleted two honours over).
  // The controller split below is already the whole mechanism: whoever builds
  // the reveal ceremony passes `controller: null` and gets a play-once with a
  // completion callback for free. The flag arrives in the same change that
  // calls it.
  const _Laurel({
    required this.asset,
    required this.metal,
    required this.width,
    required this.tileBox,
  });

  /// The wreath's side as a multiple of the tile it frames. Square, so this
  /// is both its width and its height.
  ///
  /// Higher than the SVG's 2.45 even though the wreath looks the same size:
  /// the Lottie is drawn INSIDE a 1080x1080 frame with its own margin, and
  /// `BoxFit.contain` fits the frame, not the artwork. At the SVG's multiple
  /// the tile covered everything but the leaf tips.
  static const double _spread = 3.1;

  /// The wreath's rendered side for a given tile.
  ///
  /// ⚠️ DELIBERATELY NOT CLAMPED TO THE COLUMN. Clamping is what capped the
  /// wreath at 2.4x the tile and left it hidden behind it. It overhangs into
  /// second and third place's columns, which is safe because at that height
  /// those columns are empty — their tiles sit on shorter plinths, lower down
  /// — and the podium's `Stack` is `Clip.none`, so nothing is cut and nothing
  /// overflows. [width] is still taken so the caller cannot pass a column
  /// this has not been reasoned about.
  static double sideFor({required double width, required double tileBox}) =>
      tileBox * _spread;

  /// How far the wreath rises ABOVE the tile's top edge. The platform reserves
  /// exactly this much headroom; anything less and the top of the wreath is
  /// laid out over the tabs above it.
  /// How far the wreath rises ABOVE the tile's top edge — the headroom the
  /// platform reserves.
  ///
  /// Reserved against the ARTWORK, not the frame. The composition is a square
  /// with its own transparent margin, so reserving half the frame left a band
  /// of empty page above the podium the size of the wreath itself. The margin
  /// overflows upward instead, which costs nothing: it is transparent, and the
  /// podium's `Stack` is `Clip.none`.
  static double airAbove({required double width, required double tileBox}) {
    final drawn = sideFor(width: width, tileBox: tileBox) * _drawnFraction;
    final above = drawn / 2 - tileBox / 2;
    return above < 0 ? 0 : above;
  }

  /// Share of the square composition the wreath is actually drawn in.
  // Measured off the rendered golden, not taken from the composition's
  // nominal bounds: the artwork occupies about 62%% of its square frame.
  static const double _drawnFraction = 0.62;

  @override
  State<_Laurel> createState() => _LaurelState();
}

class _LaurelState extends State<_Laurel> with SingleTickerProviderStateMixin {
  /// Held at the composition's last frame for the resting podium. Null when
  /// animating: `LottiePlayer` makes and drives its own controller in that
  /// case, sets its duration from the composition, and reports completion —
  /// none of which it does for a controller handed in from outside, because a
  /// supplied controller means "the caller positions this", which is exactly
  /// what the still frame needs and exactly what the crowning does not.
  AnimationController? _pinned;

  @override
  void initState() {
    super.initState();
    _pinned = AnimationController(vsync: this)..value = 1;
  }

  @override
  void dispose() {
    _pinned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final side = _Laurel.sideFor(width: widget.width, tileBox: widget.tileBox);
    return LottiePlayer(
      asset: widget.asset,
      size: side,
      controller: _pinned,
      // A missing wreath must not leave the champion bare — the plinth's gold
      // cap and the tile's gold ring still read as first place without it, so
      // the fallback is nothing at all rather than a stand-in glyph that would
      // look like a broken image.
      fallbackIcon: Icons.workspace_premium_rounded,
      fallbackColor: widget.metal,
    );
  }
}

/// A podium tile: the entity's photo or initial, ringed in its tier's metal.
///
/// The ring is a STROKE, which is why gold is safe here and never is as text
/// on this page. First place is filled navy — the darkest object in the
/// composition, sitting at its centre — while second and third are pale, so
/// the hierarchy survives even in greyscale.
class _PodiumTile extends StatelessWidget {
  final LeaderboardStanding standing;
  final _PodiumTier tier;
  final double box;

  const _PodiumTile({
    required this.standing,
    required this.tier,
    required this.box,
  });

  @override
  Widget build(BuildContext context) {
    final isChampion = tier.isChampion;
    final isDark = context.isDark;
    final ring = isChampion ? _goldLeaf : (isDark ? tier.darkEdge : tier.edge);
    final fill =
        isChampion ? context.deep : (isDark ? context.hairline : tier.faceTop);
    final ink =
        isChampion ? context.onHeader : context.textPrimary;

    final url = standing.avatarUrl;
    final trimmed = standing.displayName.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();

    // ⚠️ THE INITIAL IS THE FALLBACK, NOT JUST THE NO-PHOTO CASE.
    //
    // This tile drew its photo with a bare `Image.network` while `Avatar` —
    // the widget every other list in the app uses — carries an `errorBuilder`
    // and a `frameBuilder` and says why: rule 14, this app works in airplane
    // mode. So offline, mid-load, or against a URL left behind by a cleared
    // bucket, the champion's tile rendered as an empty navy square inside a
    // gold ring: the largest element on the screen, blank. Second and third
    // only looked right because neither of them had uploaded a photo.
    //
    // Not `Avatar` itself: that draws its own medallion frame and the Nazim
    // insignia, and this tile is a gold-ringed plinth cap, not a roster row.
    // What it needed was the two builders, and the initial was already sitting
    // one line above.
    final initial = Text(
      letter,
      style: AppTextStyles.numberInline.copyWith(
        color: ink,
        fontSize: box * 0.4,
        fontWeight: FontWeight.w700,
        height: 1,
      ),
    );

    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(box * 0.3),
        border: Border.all(color: ring, width: isChampion ? 2.5 : 1.5),
        boxShadow: isDark ? null : context.shadowSoft,
      ),
      child: url == null || url.isEmpty
          ? initial
          : Image.network(
              url,
              width: box,
              height: box,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => initial,
              // `frameBuilder` rather than `loadingBuilder`, for the reason
              // `Avatar` gives: the latter never fires for an image served
              // from cache, so a cached face would flash the initial.
              frameBuilder: (_, child, frame, wasSyncLoaded) =>
                  wasSyncLoaded || frame != null ? child : initial,
            ),
    );
  }
}

/// The name and figure beneath one platform.
///
/// ⚠️ ONLY THE WINNER GETS THE DISPLAY FACE. Second and third used to be set
/// in the same serif at nearly the same size, which put three names of equal
/// weight under a podium whose entire job is to say one of them came first.
/// They are now quieter sans-serif, and the contest is over before a reader
/// has read a word.
class _PodiumCaption extends StatelessWidget {
  final LeaderboardStanding standing;
  final _PodiumTier tier;
  final LeaderboardBoard board;

  /// Non-null only for first place on a sealed board. When set, the caption
  /// gains a hint line — without one the plinth above is a tap target with no
  /// sign that it is one, which is the dead-affordance defect running the
  /// other way: an action nobody discovers is as good as absent.
  final VoidCallback? onTap;

  const _PodiumCaption({
    required this.standing,
    required this.tier,
    required this.board,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final isChampion = tier.isChampion;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: spaceMicro),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            s.displayName,
            // Two lines, not one: one line truncated "CIRCLE FIRDAUS" to
            // "CIRCLE FIRD…", and on a leaderboard that is worse than a wrap —
            // the reader can no longer tell which entry placed third.
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: isChampion
                ? AppTextStyles.podiumName.copyWith(
                    color: s.isMine ? context.accent : context.textPrimary,
                    fontSize: 18,
                  )
                : AppTextStyles.labelSmall.copyWith(
                    color: s.isMine ? context.accent : context.textSecondary,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
          ),
          const SizedBox(height: spaceSmall),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: board == LeaderboardBoard.members
                ? StreakBadge(streak: s.streak)
                : _ConsistencyPill(consistency: s.consistency),
          ),
          if (onTap != null) ...[
            const SizedBox(height: spaceSmall),
            // The hint, and the second half of the tap target. One quiet line
            // rather than a button or a chevron: the plinth is the affordance,
            // this only says that it is one.
            //
            // ⚠️ WORDED PER TIER, NOT REPEATED VERBATIM. "Why they lead" under
            // the runner-up would be false — they are not leading. Three
            // identical lines would also read as chrome, which is what kept
            // this under first place alone while it was the only tappable one.
            GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Text(
                tier.isChampion ? 'Why they lead' : 'See the figures',
                textAlign: TextAlign.center,
                style: AppTextStyles.labelSmall.copyWith(
                  color: context.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The column header above the 4th-place-and-below list. The podium above
/// needs no equivalent — the numeral on each plinth and the figure under each
/// name already say what these two words are labelling here.
///
/// Public so the preview golden renders this exact widget — see
/// [LeaderboardHeaderCard]'s doc comment for why that matters.
class RankProgressHeader extends StatelessWidget {
  const RankProgressHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.textMuted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceScreen + spaceMedium, spaceSmall,
          spaceScreen + spaceMedium, spaceSmall),
      child: Row(
        children: [
          Text('RANK', style: AppTextStyles.overline.copyWith(color: color)),
          const Spacer(),
          Text('PROGRESS',
              style: AppTextStyles.overline.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// The ranked list and the building list, each as ONE card with hairline
/// dividers.
///
/// ⚠️ THESE USED TO BE ONE FLOATING CARD PER ROW, AND THAT IS WHAT MADE THE
/// SCREEN READ AS ASSEMBLED RATHER THAN COMPOSED. Six separate cards down the
/// page put six shadows, six borders and six radii between the podium and the
/// footer, and the Building card at the bottom looked like a component from a
/// different screen because — visually — it was one. A single grouped card per
/// section gives the page two objects below the podium instead of seven, and
/// Building becomes the natural continuation of the ranking it belongs to.
class LeaderboardListCard extends StatelessWidget {
  final List<LeaderboardStanding> rows;
  final LeaderboardBoard board;

  const LeaderboardListCard({
    required this.rows,
    required this.board,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        border: Border.all(color: context.hairline),
        boxShadow: isDark ? null : context.shadowSoft,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                // Indented past the rank column and the avatar, so the rule
                // starts where the content does — a full-bleed divider inside
                // a card cuts it into slices.
                indent: spaceMedium + 26 + spaceSmall + MedallionSize.small.box,
                color: context.hairline,
              ),
            LeaderboardRow(standing: rows[i], board: board),
          ],
        ],
      ),
    );
  }
}

/// One row: rank, avatar, name, trailing figure — everyone from 4th place down
/// on a ranked board, and everyone on the BUILDING list beneath it.
/// Streak on the members board, consistency on circles and pockets.
///
/// A flush row inside [LeaderboardListCard], not a card of its own.
class LeaderboardRow extends StatelessWidget {
  final LeaderboardStanding standing;
  final LeaderboardBoard board;

  const LeaderboardRow({
    required this.standing,
    required this.board,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final isMine = s.isMine;
    final isDark = context.isDark;
    // A row with no rank is the BUILDING state — Spec §4's "appears below the
    // board as building."
    //
    // ⚠️ IT USED TO BE AMBER-TINTED, AND THAT WAS WRONG TWICE OVER.
    // `colorWarning` at 8% over the light page is not amber, it is mud — the
    // rendered card read as a dirty tan slab with an orange outline. And
    // semantically amber says "something needs your attention", which a circle
    // quietly filling up to three members does not. Building is not pending
    // and not a fault; it is simply not yet ranked. The section header above
    // names the state, and the row itself only goes quieter.
    final isBuilding = !s.isRanked;

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceMedium, vertical: spaceMedium),
      // The viewer's own row is tinted INSIDE the grouped card rather than
      // pulled out of it — the marker, the accent rank and the tint together
      // are the tell, and the row stays part of the list it is ranked in.
      color: isMine
          ? context.accent.withValues(alpha: isDark ? 0.14 : 0.07)
          : null,
      child: Row(
        children: [
          SizedBox(
            // Fixed width AND tabular figures (numberInline already carries
            // `FontFeature.tabularFigures()`) — together they are what keeps
            // the avatar column aligned once a rank reaches two digits.
            width: 26,
            child: s.isRanked
                ? Text(
                    '${s.rankPosition}',
                    style: AppTextStyles.numberInline.copyWith(
                      color: isMine ? context.accent : context.textSecondary,
                    ),
                  )
                // No rank number for a building entry — Spec §4: "rather than
                // being given a misleading position." `rankPosition` is null
                // here regardless of what the RPC sent.
                : Icon(Icons.trending_up_rounded,
                    size: 16, color: context.textMuted),
          ),
          const SizedBox(width: spaceSmall),
          _face(standing, board, MedallionSize.small),
          const SizedBox(width: spaceSmall),
          Expanded(
            // ⚠️ THE "(you)"/"(yours)" MARKER IS A SEPARATE, NON-FLEXIBLE
            // WIDGET, NOT PART OF THE ELLIPSIZING TEXT. It used to be appended
            // inside the one `Text` that truncates, so on any name long enough
            // to need the ellipsis it became `(...` — identifying nothing.
            // `Flexible` on the name and a plain sibling for the marker gives
            // the marker its full width first: it is the one piece of
            // information on this row that cannot be inferred from anything
            // else in it, and the only one that survives for a reader who
            // cannot use colour.
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    s.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyLarge.copyWith(
                      color: isBuilding
                          ? context.textSecondary
                          : context.textPrimary,
                    ),
                  ),
                ),
                if (isMine) ...[
                  const SizedBox(width: spaceMicro),
                  Text(
                    // Worded per board: a MEMBERS row is a person, so "you" is
                    // right. A CIRCLES or POCKETS row is your circle or your
                    // pocket — "yours" is the accurate word, not a stylistic
                    // variation of the same one.
                    board == LeaderboardBoard.members ? '(you)' : '(yours)',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: spaceSmall),
          // ⚠️ NO TRAILING CHEVRON. It is in the owner's reference and was
          // built once as pure decoration — this row has no `onTap`, so the
          // chevron pointed at nothing. A chevron on an inert row is the same
          // "dead affordance" defect this project has now fixed five times on
          // other screens; copying one in from a reference does not make it a
          // different bug. It comes back the day the row opens something.
          //
          // Scaled down rather than left to overflow — the lesson `_Plinth` on
          // the Honours podium already learned: a `StreakBadge` runs over a
          // narrow phone at 1.6x text scale without room to shrink into.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: board == LeaderboardBoard.members
                ? StreakBadge(streak: s.streak)
                : _ConsistencyPill(consistency: s.consistency, dim: isBuilding),
          ),
        ],
      ),
    );
  }
}

/// Share of members with a live streak, as a small pill — the same grammar as
/// [StreakBadge] (tinted fill, hairline border, a trend glyph) so the trailing
/// slot reads as one family whichever board is showing, and so the podium's
/// figure and the list's figure are visibly the same measure.
///
/// ⚠️ NEVER GOLD. This is the figure on every row and both non-champion
/// plinths; gold here is precisely the "gold in too many places" that makes an
/// interface read as themed. It is the app's accent, like every other quantity
/// in the product.
///
/// [dim] is the BUILDING state: a circle below the three-member floor has a
/// real consistency worth showing, but it must not compete with the ranked
/// rows above it.
class _ConsistencyPill extends StatelessWidget {
  final double consistency;
  final bool dim;

  const _ConsistencyPill({required this.consistency, this.dim = false});

  @override
  Widget build(BuildContext context) {
    final pct = (consistency.clamp(0, 1) * 100).round();
    final color = dim ? context.textMuted : context.accent;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceSmall, vertical: spaceMicro),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.trending_up_rounded, size: 13, color: color),
          const SizedBox(width: spaceMicro),
          Text(
            '$pct%',
            style: AppTextStyles.labelSmall
                .copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// The close beneath the last card on a board.
///
/// ⚠️ IT WAS A HEX-STAR FLANKED BY TWO DIAMONDS AND IT IS NOW ONE DIAMOND ON A
/// RULE. Three marks in a row is an ornament a reader stops and looks at, and
/// the note was exact: "subtle enough that users barely notice it, but its
/// absence would make the page feel less complete." One small mark centred on
/// a hairline does that; three did not. It is also the last of the gold this
/// screen was spending outside first place — the diamond is the page's own
/// hairline colour now, not metal.
///
/// Public so the preview golden renders this exact widget — see
/// [LeaderboardHeaderCard]'s doc comment for why that matters.
class LeaderboardClosingOrnament extends StatelessWidget {
  const LeaderboardClosingOrnament({super.key});

  @override
  Widget build(BuildContext context) {
    final line = context.hairline;
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceXL, spaceXL, spaceXL, spaceSmall),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Divider(color: line, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceMedium),
                child: Transform.rotate(
                  angle: 0.785398, // 45°, a diamond rather than a square.
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      border: Border.all(color: context.textMuted, width: 1),
                    ),
                  ),
                ),
              ),
              Expanded(child: Divider(color: line, height: 1)),
            ],
          ),
          const SizedBox(height: spaceMedium),
          Text(
            'Keep building. Every step counts.',
            textAlign: TextAlign.center,
            style: AppTextStyles.labelSmall.copyWith(color: context.textMuted),
          ),
        ],
      ),
    );
  }
}

/// The currently selected board, in every state it can be in.
class _BoardBody extends StatelessWidget {
  final LeaderboardBoard board;
  final AsyncValue<List<LeaderboardStanding>> async;
  final VoidCallback onRetry;

  const _BoardBody({
    required this.board,
    required this.async,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const ShimmerList(),
      error: (e, _) => ErrorState.fromError(e, onRetry),
      data: (rows) {
        if (rows.isEmpty) {
          final (title, subtitle) = switch (board) {
            LeaderboardBoard.members => (
                'No one to rank yet',
                'This board shows the people in your own circle, ranked '
                    'live on their attendance streak.',
              ),
            LeaderboardBoard.circles => (
                'No circles yet',
                'Circles will appear here once the organisation has some.',
              ),
            // Matches `pocketBoardProvider`'s own doc comment: empty is the
            // ordinary state until pocket scores are written, not a fault.
            LeaderboardBoard.pockets => (
                'No pockets yet',
                'Pocket standings appear here once pockets exist.',
              ),
          };
          return EmptyState(
            illustration: EmptyStateArt.members,
            title: title,
            subtitle: subtitle,
          );
        }

        final ranked = rows.where((r) => r.isRanked).toList();
        final building = rows.where((r) => !r.isRanked).toList();

        // The podium takes the first three BY LIST ORDER, not by assuming
        // unique positions 1/2/3 exist — the members fixture in
        // `design_preview_test.dart` contains a genuine `RANK()` tie at
        // position 2, and a map keyed on position would silently drop one of
        // the tied rows. Each plinth still shows its OWN `rankPosition`, so a
        // tie renders as two plinths reading "2", truthfully, rather than as
        // an invented "2" and "3".
        final podium = ranked.take(3).toList();
        final rest = ranked.skip(3).toList();

        return RefreshIndicator(
          onRefresh: () async => onRetry(),
          child: ListView(
            padding: const EdgeInsets.only(bottom: navCapsuleHeight + spaceXL),
            children: [
              if (podium.isNotEmpty)
                LeaderboardPodium(standings: podium, board: board),
              if (rest.isNotEmpty) ...[
                const RankProgressHeader(),
                LeaderboardListCard(rows: rest, board: board),
              ],
              // Spec §4: a below-floor entry "appears below the board as
              // building, rather than being given a misleading position."
              //
              // ⚠️ `tight: true` — whatever sits above already ends with its
              // own bottom padding; `SectionHeader`'s default top gap is tuned
              // for separating from a plain page and stacked on top of that it
              // read as a loose void rather than a section break.
              if (building.isNotEmpty) ...[
                const SectionHeader(title: 'Building', tight: true),
                LeaderboardListCard(rows: building, board: board),
              ],
              if (ranked.isNotEmpty || building.isNotEmpty)
                const LeaderboardClosingOrnament(),
            ],
          ),
        );
      },
    );
  }
}

/// Everyone in the halqa, or just my circle.
///
/// ⚠️ IT EXISTS BECAUSE OF A REAL FAILURE, not for symmetry. A member leads
/// his own circle, assumes he leads outright, and does not — and the prizes go
/// to the top of the HALQA. Showing him only one of the two numbers is what
/// made that possible, so he is given both and chooses.
class _ScopeToggle extends StatelessWidget {
  final BoardScope selected;
  final ValueChanged<BoardScope> onSelected;

  const _ScopeToggle({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceSmall, spaceScreen, spaceMicro),
      child: SegmentedButton<BoardScope>(
        segments: [
          for (final s in BoardScope.values)
            ButtonSegment(value: s, label: Text(s.label)),
        ],
        selected: {selected},
        showSelectedIcon: false,
        onSelectionChanged: (v) {
          AppFeedback.tap();
          onSelected(v.first);
        },
      ),
    );
  }
}
