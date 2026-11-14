import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/program.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';

/// Mark who came to one programme.
///
/// ── WHAT THIS SCREEN COULD NOT DO ─────────────────────────────────────────
/// It was POCKETS ONLY — the roster it read was hardcoded to `org_member`, so
/// a Circle In-Charge had no way to name anybody and instead typed a headcount
/// into the programme form. Bazm and the Nazim had nothing at all. It now takes
/// its roster from [programRosterProvider], which follows the programme's own
/// scope, so one screen covers circle, pocket and organisation-wide.
///
/// ── THE TWO NUMBERS ───────────────────────────────────────────────────────
/// Not everyone who comes is on the app, and an In-Charge cannot name a
/// stranger. So attendance is marked in two passes: tick the people you know,
/// then add however many others came. `attendance` is the sum, maintained by
/// the database (99v §2) — nothing here writes it, and the total on screen is
/// arithmetic the reader can check rather than a figure to be trusted.
///
/// ── WHY THE RSVPs ARE PRE-TICKED ──────────────────────────────────────────
/// Ten people answering "I'll be there" is a prediction, not attendance. Their
/// names arrive already ticked so the In-Charge's job is UNticking the ones who
/// did not show — the short list — rather than remembering who had promised.
/// Only on a roster that has never been marked: once real marks exist they are
/// the record, and a promise must never overwrite one.
///
/// Local state, saved on the button — not per-checkbox writes. Marking twenty
/// people would otherwise be twenty round trips, twenty trigger runs, and a
/// half-marked roster whenever the signal drops.
class AttendanceScreen extends ConsumerStatefulWidget {
  final String programId;

  const AttendanceScreen({required this.programId, super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  String _query = '';
  /// Null until the stored roster loads. Distinguishes "not loaded yet" from
  /// "loaded, nobody marked" — without it the first build would look like an
  /// empty roster and saving would wipe the real one.
  Set<String>? _present;

  /// Null until the programme loads, for the same reason.
  int? _guests;

  bool _busy = false;
  bool _showSuccess = false;

  /// BUILD_18 item 37 — the owner's question: what happens when attendance is
  /// saved and the programme is over?
  ///
  /// It stayed fully editable, with a live Save button, forever. A finished
  /// programme's roster IS the record — it feeds the Rudad, the streaks and
  /// the leaderboard — and a screen that invites a stray tap on a checkbox is
  /// a screen that silently rewrites history.
  ///
  /// So: locked on arrival when the programme has been held AND somebody has
  /// already marked it, and unlocked by a deliberate act. Never locked on a
  /// programme nobody has marked — that is not a record yet, it is work
  /// outstanding, and locking it would be locking the In-Charge out of the
  /// only thing this screen is for.
  ///
  /// Null until the programme and its marks load, so the first build cannot
  /// decide the wrong way round.
  bool? _locked;

  /// Whether this roster is a RECORD rather than work outstanding: the
  /// programme has been held and somebody has marked it.
  ///
  /// Shared by the initial lock decision and by whether the lock button is
  /// offered at all — two answers to one question would drift, and the drift
  /// would show up as an unlock button that locks nothing.
  static bool _isRecord(Program? program, Set<String>? marks) {
    if (program == null || marks == null || marks.isEmpty) return false;
    final held = DateTime(
        program.heldOn.year, program.heldOn.month, program.heldOn.day);
    final today = DateTime.now();
    return held.isBefore(DateTime(today.year, today.month, today.day));
  }

  @override
  Widget build(BuildContext context) {
    final programAsync = ref.watch(programByIdProvider(widget.programId));
    final rosterAsync = ref.watch(programRosterProvider(widget.programId));
    final marks = ref.watch(programMarksProvider(widget.programId)).valueOrNull;
    final rsvps =
        ref.watch(programRsvpsProvider(widget.programId)).valueOrNull;

    final program = programAsync.valueOrNull;
    if (program != null && _guests == null) _guests = program.guestCount;

    // Seed once, then leave alone — re-seeding on every rebuild would undo the
    // taps in progress.
    if (marks != null && _present == null) {
      _present = marks.isNotEmpty
          ? {...marks}
          // Never marked: start from who said they were coming. On a roster
          // that HAS been marked this branch is skipped, so a promise can
          // never overwrite a record.
          : {
              for (final e in (rsvps ?? const <String, String>{}).entries)
                // Someone arriving late is still someone arriving, so both
                // answers pre-tick. Taking only "yes" would leave the In-Charge
                // hand-ticking the very people who told them they were coming.
                if (e.value == 'yes' || e.value == 'late') e.key,
            };
    }

    // Decided once, alongside the roster seed above and for the same reason:
    // re-deciding on every rebuild would slam the lock shut under the thumb of
    // somebody who had just opened it.
    if (program != null && marks != null && _locked == null) {
      _locked = _isRecord(program, marks);
    }

    final present = _present;
    final locked = _locked ?? false;

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'Attendance',
            subtitle: program == null
                ? null
                : '${program.name}  ·  ${program.heldOn.day}/'
                    '${program.heldOn.month}/${program.heldOn.year}',
            actions: [
              // Only on a locked-eligible screen: an unlock button on a
              // programme that was never locked is a control with nothing to
              // do, and the app's rule is that an action which cannot act is
              // not shown.
              if (_locked != null && _isRecord(program, marks))
                IconButton(
                  icon: Icon(locked
                      ? Icons.lock_outline_rounded
                      : Icons.lock_open_rounded),
                  tooltip: locked ? 'Edit this record' : 'Finish editing',
                  onPressed: () => setState(() => _locked = !locked),
                ),
            ],
          ),
          body: rosterAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(e,
                () => ref.invalidate(programRosterProvider(widget.programId))),
            data: (roster) {
              if (present == null || _guests == null) {
                return const ShimmerList();
              }
              if (roster.isEmpty) {
                return const EmptyState(
                  illustration: EmptyStateArt.members,
                  title: 'Nobody to mark',
                  subtitle: 'Add people to this scope first, then come back.',
                );
              }

              final expected = (rsvps ?? const <String, String>{})
                  .values
                  .where((r) => r == 'yes' || r == 'late')
                  .length;

              final filteredRoster = _query.isEmpty
                  ? roster
                  : roster
                      .where((m) =>
                          m.name.toLowerCase().contains(_query.toLowerCase()) ||
                          m.subtitle
                              .toLowerCase()
                              .contains(_query.toLowerCase()))
                      .toList();

              return Column(
                children: [
                  _Total(
                    marked: present.length,
                    guests: _guests!,
                    roster: roster.length,
                    expected: expected,
                    onAll: locked
                        ? null
                        : () => setState(
                            () => _present = roster.map((m) => m.id).toSet()),
                    onNone:
                        locked ? null : () => setState(() => _present = <String>{}),
                  ),
                  if (roster.length > 5)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          spaceScreen, spaceSmall, spaceScreen, spaceSmall),
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'Search roster (${roster.length} members)...',
                          prefixIcon:
                              const Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                          filled: true,
                          fillColor: context.cardSurface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: context.hairline),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: context.hairline),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: context.accent),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: filteredRoster.length + 1,
                      itemBuilder: (_, i) {
                        if (i == filteredRoster.length) {
                          return _GuestRow(
                            count: _guests!,
                            onChanged: locked
                                ? null
                                : (v) => setState(() => _guests = v),
                          );
                        }
                        final m = filteredRoster[i];
                        final said = rsvps?[m.id];
                        return CheckboxListTile(
                          value: present.contains(m.id),
                          title: Text(m.name),
                          subtitle: Text(
                            said == null
                                ? m.subtitle
                                : '${_answer(said)}  ·  ${m.subtitle}',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: context.textSecondary),
                          ),
                          onChanged: locked
                              ? null
                              : (on) => setState(() {
                                    (on ?? false)
                                        ? _present!.add(m.id)
                                        : _present!.remove(m.id);
                                  }),
                        );
                      },
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(spaceScreen),
                      child: locked
                          ? Row(
                              children: [
                                Icon(Icons.lock_outline_rounded,
                                    size: 18, color: context.textSecondary),
                                const SizedBox(width: spaceSmall),
                                Expanded(
                                  child: Text(
                                    'This programme is over and its attendance '
                                    'is recorded. Unlock it above to change '
                                    'anything.',
                                    style: AppTextStyles.labelSmall.copyWith(
                                        color: context.textSecondary),
                                  ),
                                ),
                              ],
                            )
                          : PrimaryButton(
                              label: 'Save attendance',
                              isLoading: _busy,
                              onPressed: () => _save(roster, present),
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Attendance saved',
              onComplete: () {
                if (mounted) Navigator.of(context).pop();
              },
            ),
          ),
      ],
    );
  }

  static String _answer(String r) => switch (r) {
        'yes' => 'Said they would come',
        'late' => 'Said they would be late',
        'call_me' => 'Asked you to call',
        'no' => 'Said they could not',
        _ => 'Said maybe',
      };

  Future<void> _save(List<MarkTarget> roster, Set<String> present) async {
    setState(() => _busy = true);
    try {
      final notifier = ref.read(programsNotifierProvider.notifier);
      await notifier.saveProgramAttendance(
        programId: widget.programId,
        // One programme has one kind of roster — a pocket's people are all
        // org_members, a circle's are all profiles — so the first row's type
        // is the programme's type.
        entityType: roster.first.entityType,
        presentIds: present,
      );
      await notifier.setGuestCount(widget.programId, _guests ?? 0);
      if (mounted) setState(() => _showSuccess = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final denied = e.toString().contains('row-level security');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(denied
            ? 'You can only mark attendance for your own scope.'
            : 'Could not save attendance. Nothing was changed.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

/// The running total, stated as the sum it is.
///
/// Shown as arithmetic rather than one figure because the whole failure this
/// replaces was a number nobody could check: `attendance` used to be typed,
/// and on a circle it owed nothing at all to the names underneath it.
class _Total extends StatelessWidget {
  final int marked;
  final int guests;
  final int roster;
  final int expected;
  /// Null while the record is locked (item 37) — the buttons disable rather
  /// than disappear, so the row does not reflow when it is unlocked again.
  final VoidCallback? onAll;
  final VoidCallback? onNone;

  const _Total({
    required this.marked,
    required this.guests,
    required this.roster,
    required this.expected,
    required this.onAll,
    required this.onNone,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceStandard, spaceScreen, spaceSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  guests == 0
                      ? '$marked of $roster present'
                      : '$marked marked  +  $guests others  =  '
                          '${marked + guests}',
                  style: AppTextStyles.headlineMedium
                      .copyWith(color: context.textPrimary),
                ),
              ),
              // A scope where nearly everyone shows up is the common case, so
              // "All" then untick a few is far fewer taps than ticking twenty.
              TextButton(onPressed: onAll, child: const Text('All')),
              TextButton(onPressed: onNone, child: const Text('None')),
            ],
          ),
          if (expected > 0)
            Text(
              '$expected said they would come',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
        ],
      ),
    );
  }
}

/// The people who came but are not on the app.
///
/// A stepper rather than a text field: this is a small number counted from
/// memory at the end of a gathering, and a keyboard over the roster to type
/// "4" is the kind of friction that gets the whole step skipped.
class _GuestRow extends StatelessWidget {
  final int count;
  /// Null while the record is locked (item 37).
  final ValueChanged<int>? onChanged;

  const _GuestRow({required this.count, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          spaceScreen, spaceLarge, spaceScreen, spaceSmall),
      child: Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusCard),
          border: Border.all(color: context.hairline),
        ),
        child: Row(
          children: [
            const IconMedallion(
              icon: Icons.group_add_rounded,
              tone: MedallionTone.wash,
            ),
            const SizedBox(width: spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Others who came',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: context.textPrimary)),
                  Text(
                    'People not on the app — you do not need their names.',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: context.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              tooltip: 'One fewer',
              onPressed: count == 0 || onChanged == null
                  ? null
                  : () => onChanged!(count - 1),
            ),
            SizedBox(
              width: 28,
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: AppTextStyles.numberMedium
                    .copyWith(color: context.textPrimary),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'One more',
              onPressed:
                  onChanged == null ? null : () => onChanged!(count + 1),
            ),
          ],
        ),
      ),
    );
  }
}
