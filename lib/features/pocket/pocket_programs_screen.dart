import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../models/program.dart';
import '../../providers/auth_provider.dart';
import '../../providers/pocket_ic_provider.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import '../shared/program_actions.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';

/// Programs this pocket has held, and the form to log one.
///
/// Logging leads straight into attendance: BUILD_09 asks for the prompt, and it
/// matters because `attendance_records` is what streaks are computed from — a
/// program logged and never marked leaves every streak in the pocket frozen.
class PocketProgramsScreen extends ConsumerStatefulWidget {
  const PocketProgramsScreen({super.key});

  @override
  ConsumerState<PocketProgramsScreen> createState() =>
      _PocketProgramsScreenState();
}

class _PocketProgramsScreenState extends ConsumerState<PocketProgramsScreen> {
  bool _showSuccess = false;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final programsAsync = ref.watch(myPocketProgramsProvider);
    final programs = programsAsync.valueOrNull ?? const <Program>[];
    final memberCount =
        ref.watch(pocketSummaryProvider).valueOrNull?.memberCount ?? 0;

    return Stack(
      children: [
        Scaffold(
          appBar: AppHeader(
            title: 'Programs',
            actions: [
              CsvExportButton(
                hasData: programs.isNotEmpty,
                isLoading: _exporting,
                onExport: () => _export(programs),
              ),
            ],
          ),
          floatingActionButtonLocation: aboveNavCapsule,
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: _openForm,
            icon: const Icon(Icons.add),
            label: const Text('Log Program'),
          ),
          body: programsAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e, () => ref.invalidate(myPocketProgramsProvider)),
            data: (programs) {
              if (programs.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.programs,
                  title: 'No programs logged',
                  subtitle:
                      'Log each program after it happens, then mark who came. '
                      'Streaks are built from attendance.',
                  action: SizedBox(
                    width: 220,
                    child: PrimaryButton(
                      label: 'Log Program',
                      icon: Icons.add,
                      onPressed: _openForm,
                    ),
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(top: spaceSmall, bottom: 96),
                itemCount: programs.length,
                itemBuilder: (_, i) {
                  final p = programs[i];
                  final unmarked = p.attendance == 0;
                  return Column(
                    children: [
                      AppCard(
                        title: p.name,
                        subtitle: [
                          '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}',
                          if (unmarked) 'Attendance not marked',
                          if (p.notes?.isNotEmpty == true) p.notes!,
                        ].join('  ·  '),
                        // Nobody at all is possible but unusual — flagging it
                        // beats a silent zero that nobody goes back to fix.
                        isAlert: unmarked,
                        trailingText: '${p.attendance}/$memberCount',
                        onTap: () =>
                            context.push('${Routes.pocket}/attendance/${p.id}'),
                      ),
                      ProgramActions(
                        onEdit: () => _editProgram(p),
                        onDelete: () => _deleteProgram(p),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Program logged',
              onComplete: () {
                if (mounted) setState(() => _showSuccess = false);
              },
            ),
          ),
      ],
    );
  }

  Future<void> _openForm() async {
    final draft = await showModalBottomSheet<_ProgramDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _ProgramForm(),
    );
    if (draft == null) return;

    String? programId;
    try {
      programId = await ref.read(pocketIcActionsProvider.notifier).logProgram(
            name: draft.name,
            heldOn: draft.date,
            notes: draft.notes,
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not log the program.'),
        backgroundColor: colorRed,
      ));
      return;
    }

    if (!mounted || programId == null) return;

    if (draft.announce) {
      final pocketId = ref.read(currentProfileProvider).valueOrNull?.pocketId;
      if (pocketId != null) {
        await announceProgram(
          ref: ref,
          wallType: 'pocket',
          scopeId: pocketId,
          programId: programId,
          name: draft.name,
          heldOn: draft.date,
        );
      }
    }

    if (!mounted) return;
    setState(() => _showSuccess = true);

    // Attendance is the point of logging the program, so offer it immediately
    // rather than hoping the In-Charge comes back for it.
    final markNow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark attendance now?'),
        content: const Text(
          'Streaks only move when attendance is marked. It takes a moment and '
          'you can change it later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Mark now'),
          ),
        ],
      ),
    );

    if (markNow == true && mounted) {
      context.push('${Routes.pocket}/attendance/$programId');
    }
  }

  Future<void> _export(List<Program> programs) async {
    setState(() => _exporting = true);
    try {
      final pocket = ref.read(myPocketProvider).valueOrNull;
      await exportCsv(
        fileName: csvFileName('pocket-programs'),
        shareText: pocket == null ? null : '${pocket.name} — programs',
        rows: [
          const ['Program', 'Date held', 'Attendance', 'Logged by', 'Notes'],
          for (final p in programs)
            [
              p.name,
              p.heldOn.toIso8601String().split('T').first,
              p.attendance,
              p.loggedByName,
              p.notes ?? '',
            ],
        ],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not build the export.'),
        backgroundColor: colorRed,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Correct a programme that was logged wrongly.
  ///
  /// ⚠️ THE SAME FORM AS LOGGING, SEEDED. `_ProgramForm` takes an `initial`
  /// draft; a second sheet with the same fields would drift from this one the
  /// first time either gained a field. The announce switch is hidden while
  /// editing — a correction is not news, and re-announcing on every edit is
  /// how a wall becomes something people stop reading.
  Future<void> _editProgram(Program p) async {
    final draft = await showModalBottomSheet<_ProgramDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _ProgramForm(
        initial: _ProgramDraft(name: p.name, date: p.heldOn, notes: p.notes),
      ),
    );
    if (draft == null || !mounted) return;

    try {
      // ⚠️ A PATCH, NOT A ROW. Sending only what the form owns leaves
      // `guest_count` and `logged_by` alone — and `attendance` is
      // trigger-derived, so writing it here would be the one thing CLAUDE.md
      // forbids outright.
      await ref.read(programsNotifierProvider.notifier).updateProgram(p.id, {
        'name': draft.name,
        'held_on': draft.date.toIso8601String().split('T').first,
        'notes': draft.notes,
      });
      ref.invalidate(myPocketProgramsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Programme updated.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(programError(e, 'Could not update the programme.')),
        backgroundColor: colorRed,
      ));
    }
  }

  /// Remove a programme, and say what goes with it.
  ///
  /// ⚠️ IT NAMES THE ATTENDANCE COUNT — the owner's instruction, and the right
  /// one. Deleting a programme deletes its attendance records, and in a pocket
  /// those are the whole of what streaks are built from. "This cannot be
  /// undone" is true and tells nobody what they are actually undoing.
  Future<void> _deleteProgram(Program p) async {
    final marked = p.attendance;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: Text(
          marked == 0
              ? 'Nobody was marked at this programme, so nothing else goes '
                  'with it. This cannot be undone.'
              : '$marked attendance mark${marked == 1 ? '' : 's'} will be '
                  'deleted with it, and the streaks built on '
                  '${marked == 1 ? 'it' : 'them'} will change. This cannot be '
                  'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await ref.read(programsNotifierProvider.notifier).deleteProgram(p.id);
      ref.invalidate(myPocketProgramsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${p.name} deleted.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(programError(e, 'Could not delete the programme.')),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _ProgramDraft {
  final String name;
  final DateTime date;
  final String? notes;

  /// Post it to the pocket wall with the attend buttons.
  final bool announce;

  const _ProgramDraft({
    required this.name,
    required this.date,
    this.notes,
    this.announce = false,
  });
}

/// No attendance field, unlike the circle's version of this form.
///
/// A pocket marks attendance per person, so the count is derived from
/// `attendance_records` rather than typed. Offering a free-text number here
/// would let it disagree with the roster the very next screen writes.
/// Test seam — the form on its own, so a test can mount it without standing up
/// the whole screen and its providers. See
/// test/widgets/program_form_reachable_test.dart, which asks whether Save is
/// reachable with the keyboard up.
@visibleForTesting
const Widget debugProgramForm = _ProgramForm();

/// The same form in its EDIT job, seeded — see
/// test/widgets/program_edit_form_test.dart, which asks whether the announce
/// switch is absent and whether the programme's own values arrived.
@visibleForTesting
final Widget debugProgramEditForm = _ProgramForm(
  initial: _ProgramDraft(
    name: 'Dars-e-Quran',
    date: DateTime(2026, 9, 3),
    notes: 'Held in the upper hall',
  ),
);

class _ProgramForm extends StatefulWidget {
  /// Seeds the fields when a programme is being EDITED rather than logged.
  ///
  /// ⚠️ ONE FORM, TWO JOBS, AND THAT IS DELIBERATE. A separate edit sheet would
  /// be the same fields with the same validation, and the two would drift the
  /// first time a field was added to one of them. Null means logging.
  final _ProgramDraft? initial;

  const _ProgramForm({this.initial});

  @override
  State<_ProgramForm> createState() => _ProgramFormState();
}

class _ProgramFormState extends State<_ProgramForm> {
  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i == null) return;
    _name.text = i.name;
    _notes.text = i.notes ?? '';
    _date = i.date;
  }

  final _formKey = GlobalKey<FormState>();
  bool _announce = false;
  final _name = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ⚠️ IT SCROLLS, AND THE SAVE BUTTON IS WHY.
    //
    // The name field autofocuses, so the keyboard is up from the moment this
    // sheet opens. Laid out as a plain Column the content overflowed by 40px
    // on a stock 390x844 phone and Save was the part below the fold — with
    // nothing to scroll, it could not be reached at all. Reported from
    // production as "Log program mein save ka option nhi arha": the save
    // option is not appearing. It was always built; it was never reachable.
    //
    // ⚠️ THE KEYBOARD INSET SITS OUTSIDE THE SCROLL VIEW, NOT INSIDE IT.
    // Padding within the scrollable just scrolls away with the content. Only
    // padding around it actually shortens the viewport, which is what lets the
    // last field clear the keyboard instead of hiding behind it.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              spaceScreen, spaceLarge, spaceScreen, spaceLarge),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_editing ? 'Edit program' : 'Log a program',
                    style: AppTextStyles.headlineLarge),
                const SizedBox(height: spaceLarge),
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Program name'),
                  validator: (v) =>
                      (v?.trim().isEmpty ?? true) ? 'Give it a name' : null,
                ),
                const SizedBox(height: spaceStandard),
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Date held',
                      prefixIcon: Icon(Icons.calendar_today, size: 18),
                    ),
                    child: Text('${_date.day}/${_date.month}/${_date.year}'),
                  ),
                ),
                const SizedBox(height: spaceStandard),
                TextFormField(
                  controller: _notes,
                  maxLines: 2,
                  // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
                  maxLength: 500,
                  decoration:
                      const InputDecoration(labelText: 'Notes (optional)'),
                ),
                // ⚠️ NOT OFFERED WHEN EDITING. Announcing posts to the wall and notifies

                // everyone; a correction to a spelling is not news, and re-announcing on

                // every edit is how a wall becomes something people stop reading.

                if (!_editing)
                  SwitchListTile.adaptive(
                    value: _announce,
                    onChanged: (v) => setState(() => _announce = v),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Announce it on the wall'),
                    subtitle: Text(
                      'Everyone is notified and can answer "I\'ll be there". Their '
                      'answers arrive pre-ticked when you mark attendance.',
                      style: AppTextStyles.labelSmall
                          .copyWith(color: context.textSecondary),
                    ),
                  ),
                const SizedBox(height: spaceLarge),
                PrimaryButton(label: 'Save', onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(DateTime.now().year - 1),
      // A program cannot have happened tomorrow.
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_ProgramDraft(
      name: _name.text.trim(),
      date: _date,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      announce: _announce,
    ));
  }
}
