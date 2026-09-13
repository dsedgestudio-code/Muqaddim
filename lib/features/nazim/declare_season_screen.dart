import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/islamic_calendar.dart';
import '../../core/season_window.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/confirm.dart';
import '../../widgets/section_header.dart';

/// Where the Nazim tells the app that the moon was sighted.
///
/// ── ⚠️ WHY THIS SCREEN EXISTS AT ALL ──────────────────────────────────────
///
/// Every generic Islamic app computes Hijri dates from the Umm al-Qura tables,
/// and every generic Islamic app is therefore wrong in Pakistan roughly every
/// other year. Pakistan follows LOCAL SIGHTING: Ruet-e-Hilal is a committee of
/// people looking at the sky, not an API. An app that says "Eid Mubarak" to
/// somebody who is still fasting is not a cosmetic bug — it is the app being
/// wrong about the one thing the month is for.
///
/// Muqaddim can get this right where a generic app cannot, because it has a
/// Nazim. He taps Confirm on the night of sighting and every phone in the
/// halqa turns over together, which is also the correct social shape: a jamaat
/// keeps the same days, not each household its own.
///
/// ── ⚠️ AND IF HE NEVER OPENS THIS SCREEN ──────────────────────────────────
///
/// Nothing breaks. Each row shows the predicted date plus a day — what
/// Pakistan usually keeps — and the app uses it unless he says otherwise. This
/// screen makes the app *right*; it is not what makes it *work*.
class DeclareSeasonScreen extends ConsumerWidget {
  const DeclareSeasonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decl = ref.watch(seasonDeclarationsProvider);
    final season = ref.watch(currentSeasonProvider);

    return Scaffold(
      appBar: const AppHeader(
        title: 'The moon',
        subtitle: 'Tell the app when the month actually began',
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceXL),
        children: [
          _Standing(season: season),
          const SectionHeader(title: 'This year'),
          for (final row in _rows(decl))
            _SeasonRow(
              row: row,
              onSet: (on) => _declare(context, ref, row, on),
              onClear: row.declared == null
                  ? null
                  : () => _declare(context, ref, row, null),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
                spaceScreen, spaceLarge, spaceScreen, 0),
            child: _Explainer(),
          ),
        ],
      ),
    );
  }

  /// The three sightings the app reacts to, each with what it currently
  /// believes and where that belief came from.
  static List<_Row> _rows(SeasonDeclarations d) {
    final cal = HijriCalendar();
    final y = HijriCalendar.now().hYear;
    DateTime predicted(int m, int day) {
      final g = cal.hijriToGregorian(y, m, day);
      // Plus a day: see `_sightingLag` in season_window.dart.
      return DateTime(g.year, g.month, g.day).add(const Duration(days: 1));
    }

    return [
      (
        key: 'ramadan_start',
        title: 'Ramadan begins',
        note: 'The first day of fasting. This one also turns the whole app '
            'to its Ramadan colours.',
        predicted: predicted(9, 1),
        declared: d.ramadanStart,
      ),
      (
        key: 'eid_ul_fitr',
        title: 'Eid ul-Fitr',
        note: 'Ends Ramadan. Leave it alone unless Shawwal is sighted on a '
            'different day than the fasts run to.',
        predicted: predicted(10, 1),
        declared: d.eidUlFitr,
      ),
      (
        key: 'eid_ul_adha',
        title: 'Eid ul-Adha',
        note: '10 Dhu al-Hijjah, as it is actually kept here.',
        predicted: predicted(12, 10),
        declared: d.eidUlAdha,
      ),
    ];
  }

  /// ⚠️ ALWAYS CONFIRMS, AND NAMES WHAT CHANGES. This is the only control in
  /// the app that moves something for every person in the halqa at once, and
  /// it does it to the month they are fasting in. The confirmation says the
  /// date in words and says who it reaches.
  static Future<void> _declare(
    BuildContext context,
    WidgetRef ref,
    _Row row,
    DateTime? on,
  ) async {
    final fmt = DateFormat('EEEE, d MMMM y');
    final ok = await confirm(
      context,
      title: on == null ? 'Withdraw this?' : '${row.title}?',
      body: on == null
          ? 'The app goes back to ${fmt.format(row.predicted)} — the predicted '
              'date. Everyone in the halqa sees the change.'
          : 'Everyone in the halqa will have ${row.title.toLowerCase()} on '
              '${fmt.format(on)}. This happens on their phones straight away.',
      verb: on == null ? 'Withdraw' : 'Confirm',
      danger: on == null,
    );
    if (!ok || !context.mounted) return;

    await ref.read(seasonDeclarationProvider.notifier).declare(row.key, on);
    if (!context.mounted) return;

    final result = ref.read(seasonDeclarationProvider);
    result.when(
      data: (_) => AppFeedback.showSuccess(context,
          message: on == null
              ? 'Withdrawn. The app follows the prediction again.'
              : '${row.title} is set for ${fmt.format(on)}.'),
      // The server's own sentence — `declare_season` writes them to be read
      // ("Only the Nazim can declare when the season begins.", "That date
      // is … — too far away").
      error: (e, _) => AppFeedback.showError(context,
          message: seasonError(e, 'Could not save that. Try again.')),
      loading: () {},
    );
  }
}

typedef _Row = ({
  String key,
  String title,
  String note,
  DateTime predicted,
  DateTime? declared,
});

/// What the app believes right now, said in one line before any controls.
class _Standing extends StatelessWidget {
  final IslamicSeason season;
  const _Standing({required this.season});

  @override
  Widget build(BuildContext context) {
    final (label, detail) = switch (season) {
      IslamicSeason.ramadan => ('It is Ramadan', 'The app is wearing it.'),
      IslamicSeason.eidUlFitr => ('It is Eid ul-Fitr', 'Eid Mubarak.'),
      IslamicSeason.eidUlAdha => ('It is Eid ul-Adha', 'Eid Mubarak.'),
      IslamicSeason.none => (
          'An ordinary month',
          'Nothing is being announced.'
        ),
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, 0),
      padding: const EdgeInsets.all(spaceLarge),
      decoration: BoxDecoration(
        gradient: context.headerGradient,
        borderRadius: BorderRadius.circular(radiusCard),
        boxShadow: context.isDark ? null : context.shadowCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTextStyles.headlineMedium
                  .copyWith(color: context.onHeader)),
          const SizedBox(height: 2),
          Text(detail,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: context.accentSoft)),
        ],
      ),
    );
  }
}

/// One sighting: what the app will use, where that came from, and how to
/// change it.
class _SeasonRow extends StatelessWidget {
  final _Row row;
  final ValueChanged<DateTime> onSet;
  final VoidCallback? onClear;

  const _SeasonRow({
    required this.row,
    required this.onSet,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE, d MMM y');
    final using = row.declared ?? row.predicted;
    final isDeclared = row.declared != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceScreen, 5, spaceScreen, 5),
      child: Container(
        padding: const EdgeInsets.all(spaceLarge),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
          boxShadow: context.isDark ? null : context.shadowCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row.title,
                style: AppTextStyles.bodyLarge.copyWith(
                    color: context.textPrimary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(row.note,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: context.textSecondary)),
            const SizedBox(height: spaceStandard),

            // ⚠️ THE PROVENANCE IS THE POINT. "Confirmed" and "Predicted" are
            // different kinds of fact, and a Nazim deciding whether to act
            // needs to know which one he is looking at — a date with no
            // provenance invites him to re-confirm what he already confirmed,
            // or to leave a prediction standing because it looked settled.
            Row(
              children: [
                Icon(
                  isDeclared
                      ? Icons.check_circle_rounded
                      : Icons.schedule_rounded,
                  size: 16,
                  color: isDeclared ? colorSuccess : context.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${fmt.format(using)}  ·  '
                    '${isDeclared ? 'Confirmed by you' : 'Predicted'}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isDeclared ? context.textPrimary : context.textMuted,
                      fontWeight: isDeclared ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: spaceStandard),

            // Wrap, not Row: two buttons and a long date line do not fit 320dp
            // at 1.6 text scale side by side.
            Wrap(
              spacing: spaceSmall,
              runSpacing: spaceSmall,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pick(context),
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(isDeclared ? 'Change the day' : 'Set the day'),
                ),
                if (onClear != null)
                  TextButton(
                    onPressed: onClear,
                    child: const Text('Withdraw',
                        style: TextStyle(color: colorRed)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final start = row.declared ?? row.predicted;
    final picked = await showDatePicker(
      context: context,
      initialDate: start,
      // The same window `declare_season` enforces server-side, so the picker
      // cannot offer a date the database will refuse.
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now().add(const Duration(days: 400)),
      helpText: row.title,
    );
    if (picked != null) onSet(DateTime(picked.year, picked.month, picked.day));
  }
}

class _Explainer extends StatelessWidget {
  const _Explainer();

  @override
  Widget build(BuildContext context) => Text(
        'The dates above come from the Umm al-Qura tables, plus a day — which '
        'is what Pakistan usually keeps, because the moon is sighted here '
        'rather than calculated. You do not have to touch any of this: if you '
        'never open this screen, the app follows those dates. Confirming one '
        'only makes it certain.',
        style:
            AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
      );
}

/// The readable half of a refused declaration.
///
/// `declare_season` writes its own sentences to be shown — "Only the Nazim can
/// declare when the season begins.", "That date is 2029-03-01 — too far away
/// to be this year's ramadan start" — so the job here is to dig them out of
/// PostgREST's envelope rather than to invent replacements.
String seasonError(Object e, String fallback) {
  final s = e.toString();
  final m = RegExp(r'message: ([^,}]+)').firstMatch(s);
  final text = (m?.group(1) ?? '').trim();
  return text.isEmpty ? fallback : text;
}
