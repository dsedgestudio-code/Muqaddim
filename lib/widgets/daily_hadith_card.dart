import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';
import 'icon_medallion.dart';
import '../core/supabase_service.dart';

/// A stable number for one person.
///
/// NOT `userId.hashCode`. Dart makes no promise that a String's hash is the
/// same between runs or across platforms, so the hadith would have changed
/// every time the app restarted — and a card that reshuffles while you are
/// reading it is worse than one that never varies at all. Summing code units
/// is deterministic forever, which is the only property needed here.
/// See [hadithSeed] below; [_seedSource] is how it is obtained safely.

/// The signed-in user's id, or null, and NEVER an exception.
///
/// ⚠️ THIS CARD DISAPPEARED BECAUSE OF THIS LINE.
///
/// `currentUserId` reaches `Supabase.instance`, which THROWS when the client
/// has not been initialised — and the load below catches everything and
/// renders nothing, by design, so a dashboard with a broken asset is not a
/// dashboard with a red box on it. Together those two correct decisions meant
/// an auth lookup could silently delete the hadith from every screen.
///
/// Whose hadith it is cannot be allowed to decide WHETHER there is one. No
/// user, no session, no Supabase at all: seed 0, and the card still draws.
String? _seedSource() {
  try {
    return currentUserId;
  } catch (_) {
    return null;
  }
}

int hadithSeed(String? userId) {
  if (userId == null || userId.isEmpty) return 0;
  var s = 0;
  for (final c in userId.codeUnits) {
    s = (s + c) % 100003; // prime, keeps the running total small
  }
  return s;
}

/// The hadith for ONE PERSON on ONE DAY.
///
/// ⚠️ THIS USED TO BE `list[dayOfYear % list.length]` — one hadith, identical
/// for the entire organisation, with `category` ignored even though every
/// entry in `hadiths.json` carries one. Three hundred people opened the app
/// and read the same line, and the finance hadiths (40 of 100) came up twice
/// as often as they should for someone who never handles money.
///
/// Now: the category rotates, and the person is part of the seed.
///
/// Deterministic in both, which is the point of doing the arithmetic rather
/// than calling `Random()`. It holds still all day — so it can be shared, and
/// it does not change under the reader on a rebuild — while two people sitting
/// together see different ones. No table, no query, no round trip.
///
/// The index advances once per full rotation of the categories rather than
/// once per day, so each category walks its own list evenly instead of
/// skipping two entries every time it comes round.
///
/// Dart's `%` returns a non-negative result for a positive divisor, so a seed
/// derived from anything cannot index backwards off the list.
Map<String, dynamic>? pickHadith(
  List<dynamic> all, {
  required int dayOfYear,
  required int seed,
}) {
  if (all.isEmpty) return null;
  final items = all.cast<Map<String, dynamic>>();

  String categoryOf(Map<String, dynamic> h) =>
      (h['category'] as String?) ?? 'general';

  // Sorted so the rotation does not depend on the order rows happen to sit in
  // the JSON — re-exporting the file must not shuffle everyone's hadith.
  final categories = items.map(categoryOf).toSet().toList()..sort();
  if (categories.isEmpty) return items[(dayOfYear + seed) % items.length];

  final category = categories[(dayOfYear + seed) % categories.length];
  final pool = items.where((h) => categoryOf(h) == category).toList();

  // An untagged file, or a category that exists in the list and nowhere in the
  // data, must still produce a hadith rather than an empty card.
  if (pool.isEmpty) return items[(dayOfYear + seed) % items.length];

  return pool[(dayOfYear ~/ categories.length + seed) % pool.length];
}

/// The day's Hadith — the first card under the dashboard header.
///
/// ── IT IS BUILT LIKE `ProgressCard`, ON PURPOSE ───────────────────────────
///
/// It occupies the slot `ProgressCard` occupies on the Nazim dashboard, so it
/// is the same object: house padding, `Material` over `InkWell` over a
/// `Container` carrying `shadowCard` and a hairline, a leading medallion, and
/// left-aligned text at the ordinary type scale. Same position, same card.
///
/// ⚠️ IT WAS NONE OF THOSE THINGS, AND IT LOOKED BETTER ALONE FOR IT.
///
/// An earlier pass gave it a bespoke navy shadow, a negative offset floating
/// it over the header's edge, and centred body copy. In isolation it was the
/// handsomest card in the app. In the app it was wrong: nothing else floats,
/// nothing else centres body copy, and a card mixing its own shadow recipe is
/// precisely the "random design" the brief rules out. One system everywhere
/// beats one handsome exception — and the exception is always the card
/// somebody spent the longest on.
///
/// It used to be a navy gradient, which was fine at the bottom of the activity
/// band where it once lived. Under the header it stacked two gradients and the
/// top third of the screen read as a single mass, so it inverted to light.
///
/// ── IT IS SHORT UNTIL SOMEBODY WANTS IT LONG ──────────────────────────────
///
/// ⚠️ THREE LANGUAGES AND AN ATTRIBUTION IS NOT A CARD, IT IS A PAGE.
///
/// Arabic, English, Urdu and a source ran past four hundred logical pixels —
/// above the prayer check, above the cockpit, above everything a person opens
/// this app to actually do. Something that long at the top is scrolled past,
/// which is a worse outcome for scripture than being one line shorter.
///
/// Closed it shows one passage, clamped to three lines. Tapping opens the
/// rest. Nothing is hidden that was not already a tap from being read.
class DailyHadithCard extends StatefulWidget {
  /// Supplies the entries instead of reading the asset.
  ///
  /// The app never passes this. Tests and the design previews do, because
  /// `rootBundle.loadString` is real asynchronous IO and `pumpAndSettle` does
  /// not wait for it — so a card that loads its own asset draws NOTHING in a
  /// widget test and nothing in a golden. That is how this card sat invisible
  /// in the preview harness, which is the one place the design is looked at.
  final List<dynamic>? hadiths;

  const DailyHadithCard({this.hadiths, super.key});

  @override
  State<DailyHadithCard> createState() => _DailyHadithCardState();
}

class _DailyHadithCardState extends State<DailyHadithCard> {
  Map<String, dynamic>? _hadith;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadHadith();
  }

  Future<void> _loadHadith() async {
    try {
      final List<dynamic> list;
      if (widget.hadiths != null) {
        list = widget.hadiths!;
      } else {
        final raw = await rootBundle.loadString('assets/content/hadiths.json');
        final decoded = json.decode(raw) as Map<String, dynamic>;
        list = (decoded['hadiths'] as List?) ?? const [];
      }
      if (list.isEmpty) {
        if (mounted) setState(() => _failed = true);
        return;
      }

      final now = DateTime.now();
      final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;

      final picked = pickHadith(
        list,
        dayOfYear: dayOfYear,
        // Signed out — the onboarding screens show this card too — everyone
        // shares seed 0. There is no person to vary by yet, and a stable
        // welcome hadith is the right thing on that screen anyway.
        seed: hadithSeed(_seedSource()),
      );
      if (picked == null) {
        if (mounted) setState(() => _failed = true);
        return;
      }

      if (mounted) setState(() => _hadith = picked);
    } catch (e, st) {
      // ⚠️ RENDER NOTHING, BUT SAY WHY IN DEBUG.
      //
      // Drawing nothing is right: a dashboard with a broken asset should not
      // be a dashboard with a red box on it. Drawing nothing AND leaving no
      // trace is how this card can vanish from every screen in the app with
      // nothing anywhere to explain it — which is exactly what happened, and
      // cost a debugging session to notice.
      //
      // The assert body is stripped from release builds, so this costs a
      // shipped app nothing at all.
      assert(() {
        debugPrint('DailyHadithCard could not load a hadith: $e\n$st');
        return true;
      }());
      if (mounted) setState(() => _failed = true);
    }
  }


  /// Collapsed by default — see the class doc.
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (_failed || _hadith == null) return const SizedBox.shrink();

    final h = _hadith!;
    final arabic = (h['arabic'] as String?)?.trim();
    final english = (h['english_meaning'] as String? ?? '').trim();
    final urdu = (h['urdu_meaning'] as String?)?.trim();
    final narrator = h['narrator'] as String?;
    final collection = h['collection'] as String? ?? '';
    final reference = h['reference'] as String? ?? '';

    final attribution = [
      if (narrator != null && narrator.isNotEmpty) narrator,
      if (collection.isNotEmpty) collection,
      if (reference.isNotEmpty) reference,
    ].join('  ·  ');

    final hasArabic = arabic != null && arabic.isNotEmpty;
    final hasUrdu = urdu != null && urdu.isNotEmpty;

    final fullText = [
      if (hasArabic) arabic,
      english,
      if (hasUrdu) urdu,
      if (attribution.isNotEmpty) '— $attribution',
    ].join('\n\n');

    // ⚠️ MOST ENTRIES CARRY NO ARABIC. `hadiths.json` leaves `arabic` null on
    // the majority of its hundred, so a layout that leads with script and
    // shows nothing without it would be an empty card most days. The English
    // meaning is the reliable line; the Arabic is the privilege when it is
    // there.
    final lead = hasArabic ? arabic : english;

    // ⚠️ THE SAME CARD AS `ProgressCard`, DELIBERATELY.
    //
    // This sits in the slot `ProgressCard` occupies on the Nazim dashboard —
    // first thing under the header — so it is built the same way: the house
    // padding, `Material` over `InkWell` over a `Container` carrying
    // `shadowCard` and a hairline, a leading medallion, and text on the left
    // at the ordinary type scale.
    //
    // An earlier pass gave it a bespoke navy shadow, a negative offset that
    // floated it over the header, and centred text. It looked good alone and
    // wrong in the app: nothing else here floats, nothing else centres body
    // copy, and a card with its own shadow recipe is the "random design" the
    // brief rules out. One system everywhere beats one handsome exception.
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: spaceScreen, vertical: spaceSmall),
      child: Material(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(radiusCard),
        child: InkWell(
          borderRadius: BorderRadius.circular(radiusCard),
          onTap: () {
            AppFeedback.tap();
            setState(() => _open = !_open);
          },
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Container(
              padding: const EdgeInsets.all(spaceStandard),
              decoration: BoxDecoration(
                // ⚠️ The fill goes HERE as well as on the Material above.
                // A BoxDecoration paints its shadow first and its fill
                // second, so with no fill the blur lands straight on the
                // white Material and greys the whole card. `ProgressCard`
                // carries the same comment for the same reason.
                color: context.cardSurface,
                borderRadius: BorderRadius.circular(radiusCard),
                border: Border.all(color: context.hairline),
                boxShadow: context.shadowCard,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IconMedallion(icon: Icons.menu_book_rounded),
                  const SizedBox(width: spaceStandard),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _label(context),
                        const SizedBox(height: spaceMicro),
                        _lead(context, lead, isArabic: hasArabic),
                        if (_open) ...[
                          // The Arabic led, so the meaning follows it. Where
                          // there was none, the meaning has already been read.
                          if (hasArabic && english.isNotEmpty) ...[
                            const SizedBox(height: spaceSmall),
                            Text(
                              english,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: context.textPrimary,
                                height: 1.5,
                              ),
                            ),
                          ],
                          if (hasUrdu) ...[
                            const SizedBox(height: spaceSmall),
                            Text(
                              urdu,
                              // Right-aligned, because Urdu reads right to
                              // left. This is the one place the card breaks
                              // its own alignment, and it is not a style
                              // choice.
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'NotoNaskhArabic',
                                fontSize: 14,
                                height: 1.9,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                          if (attribution.isNotEmpty) ...[
                            const SizedBox(height: spaceSmall),
                            Text(
                              '— $attribution',
                              style: AppTextStyles.labelSmall
                                  .copyWith(color: context.textSecondary),
                            ),
                          ],
                          _actions(context, fullText),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The card's title row: what this is, and that there is more.
  ///
  /// `headlineMedium` is `ProgressCard`'s title style, so the two cards sit
  /// under the header at the same weight instead of one shouting.
  Widget _label(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(
              "Today's Hadith",
              style: AppTextStyles.headlineMedium
                  .copyWith(color: context.textPrimary),
            ),
          ),
          AnimatedRotation(
            turns: _open ? 0.5 : 0,
            duration: const Duration(milliseconds: 220),
            child: Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: context.textSecondary),
          ),
        ],
      );

  /// The passage.
  ///
  /// Clamped to three lines while closed. A hadith is not a headline and
  /// cutting one mid-sentence would be crass — but this sits above everything
  /// a person opens the app to do, and a wall of text there is scrolled past
  /// rather than read. Three lines invite; the rest is one tap away.
  Widget _lead(BuildContext context, String text, {required bool isArabic}) =>
      Text(
        text,
        textAlign: isArabic ? TextAlign.right : TextAlign.start,
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        maxLines: _open ? null : 3,
        overflow: _open ? null : TextOverflow.ellipsis,
        style: isArabic
            ? TextStyle(
                fontFamily: 'NotoNaskhArabic',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 1.9,
                color: context.textPrimary,
              )
            : AppTextStyles.bodyMedium.copyWith(
                color: context.textSecondary,
                height: 1.5,
              ),
      );

  /// Copy and share, and only once the card is open.
  ///
  /// Closed, they were two tap targets competing with the card's own tap, on
  /// the busiest band of the screen, offering to send a passage the reader has
  /// not finished reading.
  Widget _actions(BuildContext context, String fullText) => Row(
        children: [
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 18),
            color: context.textSecondary,
            tooltip: 'Copy',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: fullText));
              AppFeedback.showSuccess(context, message: 'Hadith copied.');
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded, size: 18),
            color: context.textSecondary,
            tooltip: 'Share',
            onPressed: () {
              AppFeedback.tap();
              Share.share(fullText, subject: "Today's Hadith");
            },
          ),
        ],
      );
}
