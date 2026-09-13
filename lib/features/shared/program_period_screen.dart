import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/program.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/month_chips.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';
import '../../core/plural.dart';

/// Programmes, one month at a time, for one circle or one pocket.
///
/// ── Why this screen exists ────────────────────────────────────────────────
///
/// Three screens showed programmes and all three did it the same wrong way:
/// download the scope's ENTIRE history, then filter a month out of it in Dart.
/// That is the pattern `paged.dart` calls a correctness bug rather than a slow
/// one — `programs` is a ledger, PostgREST truncates at 1000 rows without
/// saying so, and the oldest gatherings would have gone missing with no error
/// anywhere. Meanwhile `forPeriod` had been sitting in the provider since the
/// Rudad canvas, doing exactly this, called by nobody.
///
/// So the fix and the feature are the same change: ask the database for a
/// period, and let the period be something the reader picks.
///
/// ── Why a YEAR is fetched to show a MONTH ─────────────────────────────────
///
/// A year of one scope's programmes is roughly fifty rows. Fetching the year
/// buys two things a month-at-a-time query cannot have at any price: stepping
/// between months costs no round trip, and the chip row can mark WHICH months
/// hold something. Without that mark this screen is twelve closed doors and
/// the reader opens empty ones until they give up — the picker has to say
/// where the content is, or picking is guesswork.
///
/// Only the year change is a request. That is the one moment a spinner is
/// honest here, and it is also the only moment the reader expects to wait.
class ProgramPeriodScreen extends StatelessWidget {
  /// Exactly one of these is set — the other stays null and the query simply
  /// does not filter on it.
  final String? circleId;
  final String? pocketId;

  /// The circle or pocket's own name, shown under the title. Without it two
  /// pockets' programme lists are indistinguishable once you have pushed a
  /// screen or two.
  final String scopeName;

  const ProgramPeriodScreen({
    this.circleId,
    this.pocketId,
    required this.scopeName,
    super.key,
  });

  /// Pushed rather than routed. The browser is a leaf with several parents —
  /// the Nazim's circle detail, their pocket detail, and the Bazm In-Charge's
  /// — and a route would need a path under each of them. `MemberDetailScreen`
  /// solved the same problem the same way.
  static Future<void> open(
    BuildContext context, {
    String? circleId,
    String? pocketId,
    required String scopeName,
  }) =>
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ProgramPeriodScreen(
          circleId: circleId,
          pocketId: pocketId,
          scopeName: scopeName,
        ),
      ));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppHeader(title: 'Programmes', subtitle: scopeName),
      body: ProgramPeriodView(circleId: circleId, pocketId: pocketId),
    );
  }
}

/// The browser without a Scaffold, for a screen that already has one.
///
/// The Bazm In-Charge's pocket detail is a tab bar, so its programmes tab
/// takes this directly instead of pushing — same picker, same list, no second
/// header stacked on the tabs.
class ProgramPeriodView extends ConsumerStatefulWidget {
  final String? circleId;
  final String? pocketId;

  const ProgramPeriodView({this.circleId, this.pocketId, super.key});

  @override
  ConsumerState<ProgramPeriodView> createState() => _ProgramPeriodViewState();
}

class _ProgramPeriodViewState extends ConsumerState<ProgramPeriodView> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  @override
  Widget build(BuildContext context) {
    final yearAsync = ref.watch(programsInYearProvider(
      year: _year,
      circleId: widget.circleId,
      pocketId: widget.pocketId,
    ));

    final all = yearAsync.valueOrNull ?? const <Program>[];

    // Months that hold something, so the chips lead rather than hide. Built
    // from what already arrived — no second query, and it stays correct when
    // the year changes because it is derived, not stored.
    final months = {for (final p in all) p.heldOn.month};

    final inMonth = all.where((p) => p.heldOn.month == _month).toList()
      // Newest first, as every other programme list in the app is. `forPeriod`
      // returns ascending for the Rudad canvas, which reads a month forwards.
      ..sort((a, b) => b.heldOn.compareTo(a.heldOn));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        YearStepper(year: _year, onChanged: (y) => setState(() => _year = y)),
        MonthChips(
          selected: _month,
          highlighted: months,
          onSelected: (m) => setState(() => _month = m),
        ),
        Expanded(
          child: yearAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e,
                () => ref.invalidate(programsInYearProvider(
                      year: _year,
                      circleId: widget.circleId,
                      pocketId: widget.pocketId,
                    ))),
            data: (_) {
              if (inMonth.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.programs,
                  title: 'Nothing in ${MonthChips.nameOf(_month)} $_year',
                  // Names the recovery, and the recovery is visible on screen:
                  // the marked chips are the months worth opening. When the
                  // whole year is empty there is nothing to point at, so it
                  // says that instead of sending them on a tour of twelve
                  // empty months.
                  subtitle: months.isEmpty
                      ? 'No programmes were logged anywhere in $_year.'
                      : 'The marked months are the ones with programmes in '
                          'them.',
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: spaceXL),
                // The header scrolls with the list rather than pinning above
                // it: the chips are already a fixed band, and a third stuck
                // row would leave the content a letterbox on a small phone.
                itemCount: inMonth.length + 1,
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return SectionHeader(
                      tight: true,
                      title: '${MonthChips.nameOf(_month)} $_year  ·  '
                          '${inMonth.length} programme'
                          '${inMonth.length == 1 ? '' : 's'}',
                    );
                  }

                  final p = inMonth[i - 1];
                  return AppCard(
                    title: p.name,
                    // Word for word the circle programmes list's subtitle. The
                    // same fact must not be phrased two ways in one app, and
                    // "nobody marked yet" is the phrasing that reads as
                    // unfinished work rather than as an empty gathering.
                    subtitle: [
                      '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}',
                      if (p.attendance == 0)
                        'Nobody marked yet'
                      else if (p.guestCount > 0)
                        '${p.markedCount} marked  ·  '
                            '${plural(p.guestCount, 'other')}'
                      else
                        '${p.attendance} present',
                    ].join('  ·  '),
                    trailingText: '${p.attendance}',
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
