import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart'
    show CupertinoAlertDialog, CupertinoDialogAction, showCupertinoDialog;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../models/office_overview.dart';
import '../../providers/office_overview_provider.dart';
import '../../providers/settings_provider.dart' show appPrefs;
import '../../widgets/shimmer_list.dart';

/// Whether this device has already shown the orientation for the office the
/// signed-in person holds.
///
/// ── KEYED ON THE OFFICE, NOT ON A DATE OR A PERSON ────────────────────────
/// The key is [OfficeOverview.signature] — `office:scope`. Somebody moved from
/// one circle to another is a different office and is oriented again; somebody
/// opening the app twice in a day is not.
///
/// ⚠️ NOT THE SAME RULE AS `LeaderboardRevealGate`, AND THE DIFFERENCE IS THE
/// OWNER'S. That gate records a fresh install without celebrating it, because
/// a crowning nobody competed in reads as a splash screen. This one fires on
/// the first read: every person already holding an office when this ships has
/// never seen their orientation, and the owner's ruling is that they get it
/// once. A gate that stayed silent on first read would make the whole feature
/// invisible until the next appointment — which for most seats is a year away.
///
/// One device, one store. A second phone shows it again; that is a courtesy
/// screen, not a receipt, so paying for cross-device state would buy nothing.
class OfficeOrientationGate {
  static const _key = 'office_orientation_signature';

  /// Test seam. Production leaves this null and reads the app's own
  /// `SharedPreferences`; a test hands in a map instead of standing up the
  /// plugin, and can read back what was written.
  static Map<String, String>? debugStore;

  static String? _read() =>
      debugStore != null ? debugStore![_key] : appPrefs?.getString(_key);

  static void _write(String v) {
    if (debugStore != null) {
      debugStore![_key] = v;
      return;
    }
    // Fire and forget: the write is a courtesy to the next launch, and a
    // failed write costs one repeated orientation, not correctness.
    unawaited(appPrefs?.setString(_key, v) ?? Future<bool>.value(false));
  }

  /// True exactly once per office, on the first call while holding it.
  ///
  /// ⚠️ NOT A PURE PREDICATE — IT MARKS AS IT ANSWERS, the same reasoning as
  /// `LeaderboardRevealGate.claim`. A separate `markSeen` would have to be
  /// called by whoever shows the screen, and any caller that returned early
  /// would leave the office unmarked and re-fire the orientation on every
  /// open. Marking here means the worst failure is a missed orientation rather
  /// than a screen somebody cannot get past.
  ///
  /// Null [overview] is somebody who holds no office. Nothing is written: they
  /// may be given one tomorrow, and stamping their store now would swallow the
  /// orientation that appointment is supposed to fire.
  static bool claim(OfficeOverview? overview) {
    if (overview == null) return false;
    final signature = overview.signature;
    if (_read() == signature) return false;
    _write(signature);
    return true;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// DIRECTION CONTRACT — the office you have just been given, 2026-09-12.
//
// WORLD: the Year in Review's, unchanged and deliberately so. The owner's
//   instruction is that the two ceremonies share a design language: the
//   product's own light palette (`colorSurface` ground, `colorNavy` ink,
//   `colorBorder` hairline, one live accent), oversized Poppins as the single
//   graphic mark, small tracked Inter as the voice around it, enormous
//   negative space, no cards, no fills, no shadows, no gradients. Every colour
//   below is a token out of `theme.dart`; nothing is mixed or "chosen" here.
//
// DEVICE: its own, and the difference is the content's. The year is an ARC —
//   a curve, because a year passes. An office is a PLUMB LINE: a seat is
//   handed straight down, and what hangs off it is what you now answer for.
//   The chapters stack down a single hairline rule as a contents list you
//   descend; the line closes up behind you and opens in front of you.
//
// ⚠️ AND THE BIG MARK IS THE FIGURE, NOT AN ORDINAL. The year set 01, 02, 03
//   at enormous size because its subject WAS sequence. This screen's subject
//   is quantity in your care, so the mark is the real number — 24 members,
//   PKR 61,985, 3 of 5 Rudad. Copying the ordinals across would have made
//   this a reskin of a screen it only shares a world with.
//
// STORY: a seat, who held it before you, what is in it, and what is yours.
// CHOREOGRAPHY: one authored moment — the ladder sliding, the block crossing
//   through nothing rather than dissolving into its own successor. Restrained
//   on purpose: the owner rejected the crowning's first cut as clunky and
//   asked for graceful and relaxed.
// ═══════════════════════════════════════════════════════════════════════════

/// Opens the orientation. One push, full screen, no route of its own needed by
/// the caller — see `Routes.officeOrientation` for the registered path.
Future<void> showOfficeOrientation(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const OfficeOrientationScreen(),
      ),
    );

/// The office somebody has just been given, told to them once.
///
/// ── ⚠️ ONCE, AND THEN GONE ────────────────────────────────────────────────
/// Owner instruction: it is shown the moment a role is assigned, and it is NOT
/// in the More menu afterwards. `OfficeOrientationGate` is the whole of that
/// promise — there is no second way in, by design, so a reader who closes it
/// has closed it.
class OfficeOrientationScreen extends ConsumerStatefulWidget {
  const OfficeOrientationScreen({super.key});

  @override
  ConsumerState<OfficeOrientationScreen> createState() =>
      _OfficeOrientationScreenState();
}

class _OfficeOrientationScreenState
    extends ConsumerState<OfficeOrientationScreen>
    with SingleTickerProviderStateMixin {
  /// Where along the ladder the reader is, as a continuous value rather than an
  /// index — the same reasoning as the Year in Review's `_slide`. An int index
  /// would mean each chapter cutting to the next, which is a slideshow.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    lowerBound: 0,
    upperBound: 1,
    duration: const Duration(milliseconds: 520),
  );

  int _index = 0;
  int _from = 0;

  double get _t =>
      _from + (_index - _from) * Curves.easeOutCubic.transform(_slide.value);

  void _goTo(int i, int max) {
    final next = i.clamp(0, max);
    if (next == _index) return;
    setState(() {
      _from = _t.round() == _index ? _index : _t.round();
      _index = next;
    });
    _slide.forward(from: 0);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  /// The × and the Android back button both come through here.
  ///
  /// ⚠️ ONE EXIT, ONE CONFIRMATION. The owner asked for a small iPhone-style
  /// message before it goes. Routing the hardware back button through the same
  /// question is not extra ceremony — it is the difference between "are you
  /// sure" meaning something and it being a speed bump on one of two doors.
  ///
  /// PRODUCT.md: confirmation focus lands on the safe action, so staying is the
  /// default and closing is the destructive one.
  Future<void> _close() async {
    final go = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Close this?'),
        content: const Text('You are only shown it once.'),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep reading'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (go == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myOfficeOverviewProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        // The product's own canvas, exactly as the Year in Review stands on it.
        backgroundColor: context.pageSurface,
        body: async.when(
          loading: () => const ShimmerList(),
          error: (_, __) => _Message(
            title: 'Not just now',
            body: 'Your office could not be loaded. It will keep until the '
                'next time you open the app.',
            onClose: () => Navigator.of(context).pop(),
          ),
          data: (o) {
            if (o == null) {
              return _Message(
                title: 'Nothing to show',
                body: 'You do not hold an office just now.',
                onClose: () => Navigator.of(context).pop(),
              );
            }

            final chapters = _chaptersOf(o);
            final last = chapters.length - 1;

            return SafeArea(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Vertical, because the ladder hangs. A horizontal swipe would
                // fight the direction the eye is already travelling.
                onVerticalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -120) _goTo(_index + 1, last);
                  if (v > 120) _goTo(_index - 1, last);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TopBar(office: officeTitle(o.office), onClose: _close),
                    Expanded(
                      // The rule and the ghosts run past both edges of this
                      // box; without the clip they strike through the masthead
                      // and spill into the footer.
                      child: ClipRect(
                        child: AnimatedBuilder(
                          animation: _slide,
                          builder: (_, __) => _Ladder(
                            chapters: chapters,
                            t: _t,
                            onTapStop: (i) => _goTo(i, last),
                            // No confirmation here — see `_Block.onFinish`.
                            onFinish: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ),
                    ),
                    // ⚠️ `_t.round()`, NOT `_index`, AND DRIVEN BY `_slide` —
                    // the Year in Review shipped a counter that read "03 / 05"
                    // under a mark still showing 02 because `_index` is the
                    // DESTINATION and updates the instant a swipe starts. The
                    // same two mistakes are available here and are avoided the
                    // same way.
                    AnimatedBuilder(
                      animation: _slide,
                      builder: (_, __) => _Footer(
                        count: chapters.length,
                        index: _t.round().clamp(0, last),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// THE CHAPTERS — an office, cut into what it actually carries
// ═══════════════════════════════════════════════════════════════════════════

/// One stop on the line.
class _Leaf {
  final String label;

  /// The large mark. Null on the chapters that carry no figure — the closing
  /// one, and the seat when the office has no scope to name.
  final String? figure;
  final String body;

  const _Leaf(this.label, this.figure, this.body);
}

/// What the office is called in front of the person holding it.
///
/// Public because the wiring in `app.dart` has nothing else to call the seat
/// by, and two spellings of "Bazm In-Charge" in one app is one too many.
String officeTitle(String office) => switch (office) {
      'nazim' => 'Nazim',
      'nazim_ilaqa' => 'Nazim-e-Ilaqa',
      'circle_incharge' => 'Circle In-Charge',
      'bazm_incharge' => 'Bazm In-Charge',
      'pocket_incharge' => 'Pocket In-Charge',
      'finance' => 'Finance Rufqa',
      'library' => 'Library Rufqa',
      // Unreachable from `my_office_overview`, which returns one of the seven
      // or nothing at all. Shown rather than crashed, because a ceremony is
      // not the place to discover a new role name.
      _ => 'Your office',
    };

String _plural(int n, String one, String many) => n == 1 ? one : many;

/// ⚠️ ONLY WHAT THE OFFICE ACTUALLY CARRIES. A chapter with no figure behind it
/// is not written, so a brand-new pocket is a short sequence rather than a long
/// one full of noughts — PRODUCT.md, nothing counts what was missed.
///
/// ⚠️ AND NULL IS NOT ZERO. `OfficeOverview.count` returns null when the office
/// has no such figure at all; zero means the figure exists and is nothing
/// waiting, which is worth saying to somebody starting. The two are tested
/// separately on every line below.
List<_Leaf> _chaptersOf(OfficeOverview o) {
  final out = <_Leaf>[];

  // ── 1. The seat, and who you took it from ──────────────────────────────
  out.add(_Leaf(
    'The seat',
    o.scopeName,
    !o.hasPredecessor
        ? 'A new seat. You are the first to hold it.'
        : o.predecessorSince != null
            ? 'Handed to you by ${o.predecessorName}, who held it from '
                '${DateFormat('MMMM yyyy').format(o.predecessorSince!)}.'
            : 'Handed to you by ${o.predecessorName}.',
  ));

  switch (o.office) {
    case 'nazim':
    case 'nazim_ilaqa':
      final circles = o.count('circles') ?? 0;
      final pockets = o.count('pockets') ?? 0;
      final members = o.count('members');
      if (members != null) {
        out.add(_Leaf('In your care', '$members',
            'Members, across $circles ${_plural(circles, 'circle', 'circles')} '
            'and $pockets ${_plural(pockets, 'pocket', 'pockets')}.'));
      }
      final roofka = o.count('roofka') ?? 0;
      if (roofka > 0) {
        out.add(_Leaf('Rufaqa', '$roofka',
            'Promoted members. These are the people you lean on first.'));
      }
      final programs = o.count('programs_this_month');
      if (programs != null) {
        out.add(_Leaf('This month', '$programs',
            'Programmes held across the halqa so far.'));
      }
      final expected = o.count('rudad_expected') ?? 0;
      if (expected > 0) {
        out.add(_Leaf('Rudad', '${o.count('rudad_filed') ?? 0} of $expected',
            'Reports filed this month. Chasing the rest is yours.'));
      }
      final balance = o.money('balance');
      if (balance != null) {
        out.add(_Leaf('The balance', pkr(balance),
            "Finance's books as they stand today."));
      }

    case 'circle_incharge':
      final members = o.count('members');
      if (members != null) {
        out.add(_Leaf('Your circle', '$members', 'People on your roster.'));
      }
      final programs = o.count('programs_this_month');
      if (programs != null) {
        out.add(_Leaf('This month', '$programs',
            'Programmes you have held, and attendance marked against them.'));
      }
      final pending = o.count('pending_requests');
      if (pending != null) {
        out.add(_Leaf(
            'Waiting on you',
            '$pending',
            pending == 0
                ? 'Nothing waiting. Requests to join your circle land here, '
                    'and only you answer them.'
                : 'Requests to join your circle, to accept or decline.'));
      }

    case 'pocket_incharge':
      final members = o.count('members');
      if (members != null) {
        out.add(_Leaf('Your pocket', '$members', 'People on your roster.'));
      }
      final programs = o.count('programs_this_month');
      if (programs != null) {
        out.add(_Leaf('This month', '$programs',
            'Programmes you have held, and attendance marked against them.'));
      }
      final lastName = o.text('last_program');
      if (lastName != null && lastName.isNotEmpty) {
        final on = o.text('last_program_on');
        out.add(_Leaf(
            'Last gathering',
            lastName,
            on != null
                ? 'Held on ${DateFormat('d MMMM').format(DateTime.parse(on))}.'
                : 'The most recent one on the books.'));
      }

    case 'bazm_incharge':
      final members = o.count('total_members');
      final pockets = o.count('total_pockets') ?? 0;
      if (members != null) {
        out.add(_Leaf('Across your pockets', '$members',
            'Members, in $pockets ${_plural(pockets, 'pocket', 'pockets')}.'));
      }
      // ⚠️ SAID OUT LOUD, ON THE OWNER'S INSTRUCTION. Not "expenses in hand" —
      // these are the pocket expenses THIS Bazm In-Charge has not submitted,
      // and Finance cannot see one of them until he does. That is correct
      // behaviour, which is exactly why it has to be stated rather than left
      // as a number he might read as somebody else's backlog.
      final mine = o.count('pocket_expenses_i_have_not_submitted');
      if (mine != null) {
        final total = o.money('pending_total');
        out.add(_Leaf(
            'Not yet submitted',
            '$mine',
            mine == 0
                ? 'Nothing is sitting with you. Pocket expenses pass through '
                    'here on their way to Finance.'
                : 'Pocket expenses you have not sent on'
                    '${total != null ? ', ${pkr(total)} in all' : ''}. '
                    'Finance cannot see one of them until you submit them.'));
      }

    case 'finance':
      final inflow = o.money('inflow_this_month');
      if (inflow != null) {
        out.add(_Leaf('In, this month', pkr(inflow),
            'Collections and contributions received.'));
      }
      final outflow = o.money('outflow_this_month');
      if (outflow != null) {
        out.add(_Leaf('Out, this month', pkr(outflow),
            'Expenses approved and paid.'));
      }
      // The same figure as the Bazm's, worded from this side of the fence.
      final theirs = o.count('pocket_expenses_the_bazm_has_not_submitted');
      if (theirs != null) {
        out.add(_Leaf(
            'Still with the Bazm',
            '$theirs',
            theirs == 0
                ? 'Nothing is held back. Pocket expenses reach you once the '
                    'Bazm submits them.'
                : 'Pocket expenses the Bazm has not submitted. They do not '
                    'reach your books until it does.'));
      }
      if (o.figures.containsKey('month_is_closed')) {
        final closed = o.figures['month_is_closed'] == true;
        out.add(_Leaf(
            'The month',
            closed ? 'Closed' : 'Open',
            closed
                ? 'This month is closed. Its figures no longer move.'
                : 'Still open. Closing it is yours, and it is the one action '
                    'nobody else can take for you.'));
      }

    case 'library':
      final titles = o.count('titles');
      if (titles != null) {
        out.add(_Leaf('The catalogue', '$titles',
            'Titles, ${o.count('copies') ?? 0} copies in all.'));
      }
      final onLoan = o.count('on_loan');
      if (onLoan != null) {
        final overdue = o.count('overdue') ?? 0;
        out.add(_Leaf(
            'Out on loan',
            '$onLoan',
            overdue == 0
                ? 'Books with readers, none of them overdue.'
                : 'Books with readers. $overdue '
                    '${_plural(overdue, 'is', 'are')} overdue.'));
      }
      final waiting = o.count('requests_waiting');
      if (waiting != null) {
        out.add(_Leaf(
            'Requests waiting',
            '$waiting',
            waiting == 0
                ? 'Nothing waiting. Requests for a book land here.'
                : 'Requests for a book, to approve or refuse.'));
      }
  }

  // ── Last. What the seat lets you do ────────────────────────────────────
  // The owner's reason for the whole screen: "so that they don't get
  // overwhelmed". This is the one chapter every office gets.
  out.add(_Leaf('Yours now', null, _powersOf(o.office)));

  return out;
}

String _powersOf(String office) => switch (office) {
      'nazim' => 'Circles and pockets, who holds every seat under you, the '
          'monthly Rudad, and every wall in the halqa.',
      'nazim_ilaqa' => 'Oversight of every halqa in the ilaqa, and the '
          'appointment of their Nazims. You run none of them yourself.',
      'circle_incharge' => 'Your roster, your programmes, attendance, join '
          'requests, and the circle wall.',
      'bazm_incharge' => 'The pockets and their programmes, and submitting '
          'their expenses on to Finance.',
      'pocket_incharge' => 'Your roster, your programmes, attendance, and the '
          'pocket wall.',
      'finance' => 'Collections, expenses, budgets, and closing the month.',
      'library' => 'The catalogue, every loan, and the requests waiting on '
          'you.',
      _ => 'Your dashboard has everything the seat can reach.',
    };

// ═══════════════════════════════════════════════════════════════════════════
// THE LADDER — the line, its stops, and the one you are standing on
// ═══════════════════════════════════════════════════════════════════════════

/// Everything the composition needs, measured from the real box.
///
/// ⚠️ NOTHING HERE IS A CONSTANT, and the Year in Review is why. Its first
/// build hard-coded the mark at 96px and both columns in raw pixels; at 320dp
/// and 1.6 text scale — this project's binding constraint — the marks piled
/// into a heap and the labels broke into syllables. A composition that does not
/// measure is a composition that only works at the width it was drawn at.
class _Metrics {
  final double w;

  /// Where the active stop sits. Everything is placed relative to it.
  final double readY;

  /// Distance between two resting stops.
  final double gap;

  /// The room the active block is given before the next stop resumes. Bigger
  /// than [gap] — that is what makes the line open around where you are.
  final double reserve;

  /// The hairline's x, and where the words start to its right.
  final double railX;
  final double textLeft;
  final double textWidth;

  /// The active mark's point size, before it is scaled down to fit.
  final double mark;

  const _Metrics({
    required this.w,
    required this.readY,
    required this.gap,
    required this.reserve,
    required this.railX,
    required this.textLeft,
    required this.textWidth,
    required this.mark,
  });

  /// The y of a stop [d] chapters away from the reader.
  ///
  /// Above the reader the stops sit at the plain [gap]; below, the first one is
  /// pushed out to [reserve] to clear the block, and the rest follow at the
  /// plain gap after it. During a slide `d` passes continuously through that
  /// change, so the line visibly closes up behind and opens in front.
  double y(double d) => d <= 0
      ? readY + d * gap
      : readY + reserve * math.min(d, 1) + math.max(d - 1, 0) * gap;

  factory _Metrics.of(BoxConstraints box, double scale) {
    final w = box.maxWidth;
    final h = box.maxHeight;
    const railX = spaceScreen + 10;
    const textLeft = railX + 26;

    return _Metrics(
      w: w,
      readY: h * 0.17,
      gap: math.min(h * 0.11, 66),
      // The block is label + mark + a sentence or two. Generous, because the
      // alternative is a ghost label drawn through the body text.
      reserve: math.max(h * 0.46, 150 * scale),
      railX: railX,
      textLeft: textLeft,
      textWidth: w - spaceScreen - textLeft,
      // ⚠️ THE MARK IS A GRAPHIC, SIZED FROM THE PAGE. A short figure is
      // allowed to shout at full size; a long one — `PKR 61,985` — is scaled
      // down to fit by the FittedBox below rather than wrapped, because a
      // money figure broken across two lines stops being one number.
      mark: math.min(w * 0.26, 96),
    );
  }
}

class _Ladder extends StatelessWidget {
  final List<_Leaf> chapters;
  final double t;
  final ValueChanged<int> onTapStop;
  final VoidCallback onFinish;

  const _Ladder({
    required this.chapters,
    required this.t,
    required this.onTapStop,
    required this.onFinish,
  });

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return LayoutBuilder(
      builder: (context, box) {
        final m = _Metrics.of(box, scale);

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RailPainter(
                  x: m.railX,
                  stops: [for (var i = 0; i < chapters.length; i++) m.y(i - t)],
                  active: t,
                  pal: context.palette,
                ),

              ),
            ),

            // The chapters you have not reached, and the ones behind you, as
            // pale labels down the line. This is the contents list the reader
            // is descending — without it the line is decoration.
            for (var i = 0; i < chapters.length; i++)
              _Ghost(
                label: chapters[i].label,
                offset: i - t,
                m: m,
                onTap: () => onTapStop(i),
              ),

            _Block(
              chapters: chapters,
              t: t,
              m: m,
              onFinish: onFinish,
            ),
          ],
        );
      },
    );
  }
}

/// The hairline the chapters hang on, and a dot at every stop.
class _RailPainter extends CustomPainter {
  final double x;
  final List<double> stops;
  final double active;

  /// ⚠️ HANDED IN, NOT LOOKED UP. A CustomPainter has no BuildContext, so the
  /// season cannot be read inside one — and constants baked in here are what
  /// kept this screen ocean-navy while the rest of the app wore teal.
  final SeasonPalette pal;

  const _RailPainter({
    required this.x,
    required this.stops,
    required this.active,
    required this.pal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // ⚠️ ONE HAIRLINE, AT THE PRODUCT'S OWN BORDER VALUE. `colorBorder` is what
    // every rule in this app is drawn in; a bespoke grey here would be the
    // invented-neutral mistake the Year in Review was rejected for, in
    // miniature.
    //
    // ⚠️ AND IT STOPS AT THE LAST STOP. Run to the bottom edge and the final
    // chapter is a short block with a rule descending into an empty half-page
    // — the line promising more after it has run out. A plumb line ends where
    // the plumb is. Above the first stop it still leaves the frame: the office
    // existed before the reader arrived.
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, math.min(stops.last, size.height)),
      Paint()
        ..strokeWidth = 1
        ..color = pal.hairline,
    );

    for (var i = 0; i < stops.length; i++) {
      final live = (i - active).abs() < 0.5;
      canvas.drawCircle(
        Offset(x, stops[i]),
        live ? 4.5 : 3,
        Paint()
          ..color = live
              ? pal.accent
              // Pale, but never invisible: these are the sequence's own
              // punctuation and a reader counts them.
              : pal.textSecondary.withValues(alpha: 0.28),
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.active != active ||
      old.x != x ||
      old.stops.last != stops.last ||
      // The Nazim can declare the month while this screen is open, and a
      // painter that only watches its geometry would keep drawing last
      // month's accent under the new one.
      old.pal.accent != pal.accent;
}

/// A chapter the reader is not on: its name, small and pale, beside its dot.
class _Ghost extends StatelessWidget {
  final String label;

  /// Distance from the reader, in stops. 0 is the active one.
  final double offset;
  final _Metrics m;
  final VoidCallback onTap;

  const _Ghost({
    required this.label,
    required this.offset,
    required this.m,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // ⚠️ THE CROSSFADE GOES THROUGH NOTHING, NOT THROUGH ITSELF. A ghost below
    // the reader travels straight across the space the active block occupies.
    // Fading it in on distance alone draws a pale label through the body text
    // for most of the slide. It appears only once the block it would collide
    // with is already gone — `_Block`'s own fade reaches zero at 0.31, and this
    // starts at 0.45 — so the two never share the page. The dot on the rail
    // marks the stop throughout, so the line never loses its rhythm.
    final d = offset;
    final near = d.abs();
    if (near < 0.36) return const SizedBox.shrink();
    final alpha = d > 0
        ? ((d - 0.45) / 0.30).clamp(0.0, 1.0)
        : ((near - 0.45) / 0.30).clamp(0.0, 1.0);
    if (alpha <= 0) return const SizedBox.shrink();

    // Fainter the further away, so the line has depth rather than a uniform
    // column of grey.
    final depth = (1 - (near - 1).clamp(0.0, 3.0) * 0.20).clamp(0.35, 1.0);

    return Positioned(
      left: m.textLeft,
      width: math.max(m.textWidth, 96),
      top: m.y(d) - 10,
      child: Opacity(
        opacity: alpha * depth,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Text(label, style: _ghostStyle(context), maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

/// The chapter the reader is standing on: its name, its figure, its sentence.
class _Block extends StatelessWidget {
  final List<_Leaf> chapters;
  final double t;
  final _Metrics m;

  /// Offered on the last chapter only, and it does NOT ask for confirmation.
  ///
  /// ⚠️ DELIBERATELY UNLIKE THE ×. The question at the top exists to catch a
  /// reader who reached for the corner two chapters in; somebody standing on
  /// the last chapter has finished, and asking "are you sure" then is asking
  /// them to confirm a thing they just did. Skipping asks; finishing does not.
  final VoidCallback onFinish;

  const _Block({
    required this.chapters,
    required this.t,
    required this.m,
    required this.onFinish,
  });

  @override
  Widget build(BuildContext context) {
    final i = t.round().clamp(0, chapters.length - 1);
    final c = chapters[i];

    // Faster than the ghosts arrive — see `_Ghost`. Zero at 0.31 of a stop.
    final settle = (1 - (t - i).abs() * 3.2).clamp(0.0, 1.0);
    if (settle <= 0) return const SizedBox.shrink();

    return Positioned(
      left: m.textLeft,
      width: math.max(m.textWidth, 96),
      top: m.y(0) - 10,
      child: Opacity(
        opacity: settle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(c.label, style: _labelStyle(context)),
            if (c.figure != null) ...[
              const SizedBox(height: spaceSmall),
              SizedBox(
                width: math.max(m.textWidth, 96),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    c.figure!,
                    // ⚠️ THE MARK DOES NOT TAKE TEXT SCALE. It is a graphic,
                    // sized from the page's own geometry so two stops can never
                    // collide — letting it grow to 1.6x is what turned the Year
                    // in Review's sequence into a heap. Every WORD on this
                    // screen scales normally.
                    textScaler: TextScaler.noScaling,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: m.mark,
                      height: 1.05,
                      letterSpacing: -m.mark * 0.045,
                      color: context.deep,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: spaceSmall),
            Text(c.body, style: _bodyStyle(context)),
            if (i == chapters.length - 1) ...[
              const SizedBox(height: spaceLarge),
              TextButton(
                onPressed: onFinish,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 44),
                  alignment: Alignment.centerLeft,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('Get to work', style: _finishStyle(context)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// CHROME
// ═══════════════════════════════════════════════════════════════════════════

class _TopBar extends StatelessWidget {
  final String office;
  final VoidCallback onClose;

  const _TopBar({required this.office, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, spaceMedium, spaceSmall, 0),
      child: Row(
        children: [
          // The office is the masthead, set the way the Year in Review sets the
          // year: small, tracked out, a label rather than a headline. What you
          // ARE goes here; what you now HAVE is the first chapter's mark.
          Expanded(
            child: Text(office.toUpperCase(),
                style: _mastheadStyle(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, color: context.textPrimary),
            tooltip: 'Close',
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final int count;
  final int index;

  const _Footer({required this.count, required this.index});

  bool get _atEnd => index >= count - 1;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(spaceScreen, 0, spaceScreen, spaceLarge),
      child: Row(
        children: [
          Text(
              '${(index + 1).toString().padLeft(2, '0')}'
              ' / ${count.toString().padLeft(2, '0')}',
              style: _footerStyle(context)),
          const SizedBox(width: spaceMedium),
          Expanded(child: Divider(height: 1, color: context.hairline)),
          const SizedBox(width: spaceMedium),
          // ⚠️ IT DOES NOT SAY "SWIPE" ON THE LAST CHAPTER. Naming an action
          // the screen cannot perform is the cheapest way to make a reader
          // doubt everything else the screen tells them.
          Text(_atEnd ? 'The end' : 'Swipe', style: _footerStyle(context)),
        ],
      ),
    );
  }
}

/// Loading failed, or there is genuinely no office to describe.
class _Message extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onClose;

  const _Message({
    required this.title,
    required this.body,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(spaceScreen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: _labelStyle(context)),
            const SizedBox(height: spaceSmall),
            Text(body, style: _bodyStyle(context)),
            const SizedBox(height: spaceLarge),
            TextButton(
              onPressed: onClose,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text('Close', style: _labelStyle(context)),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// TYPE — the Year in Review's roles, unchanged. Every colour is a token out of
// `theme.dart`; nothing is mixed, tinted or "chosen" here.
// ═══════════════════════════════════════════════════════════════════════════

TextStyle _mastheadStyle(BuildContext context) => TextStyle(
  fontFamily: 'Inter',
  fontWeight: FontWeight.w600,
  fontSize: 13,
  letterSpacing: 3.4,
  color: context.textPrimary,
);

TextStyle _labelStyle(BuildContext context) => TextStyle(
  fontFamily: 'Poppins',
  fontWeight: FontWeight.w600,
  fontSize: 17,
  height: 1.3,
  color: context.textPrimary,
);

TextStyle _ghostStyle(BuildContext context) => TextStyle(
  fontFamily: 'Poppins',
  fontWeight: FontWeight.w600,
  fontSize: 15,
  height: 1.3,
  color: context.textSecondary,
);

TextStyle _bodyStyle(BuildContext context) => TextStyle(
  fontFamily: 'Poppins',
  fontSize: 15,
  height: 1.55,
  color: context.textSecondary,
);

TextStyle _footerStyle(BuildContext context) => TextStyle(
  fontFamily: 'Inter',
  fontSize: 11,
  letterSpacing: 1.6,
  color: context.textSecondary,
);

/// The one action on the screen, and the only thing on it in the live accent.
TextStyle _finishStyle(BuildContext context) => TextStyle(
  fontFamily: 'Poppins',
  fontWeight: FontWeight.w600,
  fontSize: 15,
  color: context.accent,
);
