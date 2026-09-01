import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../core/csv_export.dart';
import '../../models/program.dart';
import '../../providers/auth_provider.dart';
import '../../providers/circle_ic_provider.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_export_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import '../shared/role_shell.dart';
import '../shared/program_period_screen.dart';
import '../shared/wall_actions.dart';
import 'circle_dashboard.dart';

/// Programs logged by this circle, and the form to add one.
class CircleProgramsScreen extends ConsumerStatefulWidget {
  const CircleProgramsScreen({super.key});

  @override
  ConsumerState<CircleProgramsScreen> createState() =>
      _CircleProgramsScreenState();
}

class _CircleProgramsScreenState extends ConsumerState<CircleProgramsScreen> {
  bool _showSuccess = false;
  bool _exporting = false;

  Future<void> _export(List<Program> programs) async {
    setState(() => _exporting = true);
    try {
      await exportCsv(
        fileName: csvFileName('circle-programs'),
        shareText: 'Circle programs',
        rows: [
          const ['Program', 'Date held', 'Attendance', 'Logged by', 'Notes'],
          for (final p in programs)
            [
              p.name,
              csvDate(p.heldOn),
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

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final programsAsync = ref.watch(myCircleProgramsProvider);

    return Stack(
      children: [
        RoleShell(
          profile: profile,
          currentIndex: 2,
          onTabSelected: (i) => circleTab(context, i),
          appBar: AppHeader(
            title: 'Programs',
            actions: [
              // ⚠️ THIS IS WHAT MAKES THE TWELVE-MONTH BOUND HONEST.
              //
              // `forCircle` stops at twelve months, because `programs` is a
              // ledger PostgREST truncates in silence. Without a way back to
              // month thirteen that bound is not a bound, it is deletion —
              // the older programmes would simply cease to exist for the
              // person who logged them.
              IconButton(
                icon: const Icon(Icons.calendar_month_outlined),
                tooltip: 'Browse by month',
                onPressed: () {
                  final circleId =
                      ref.read(currentProfileProvider).valueOrNull?.circleId;
                  if (circleId == null) return;
                  ProgramPeriodScreen.open(
                    context,
                    circleId: circleId,
                    scopeName: 'Your circle',
                  );
                },
              ),
              CsvExportButton(
                hasData: (programsAsync.valueOrNull ?? const []).isNotEmpty,
                isLoading: _exporting,
                onExport: () =>
                    _export(programsAsync.valueOrNull ?? const []),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openForm,
            icon: const Icon(Icons.add),
            label: const Text('Log Program'),
          ),
          body: programsAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e, () => ref.invalidate(myCircleProgramsProvider)),
            data: (programs) {
              if (programs.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.programs,
                  title: 'No programs logged',
                  subtitle: 'Log a program after it happens so it counts '
                      'towards this month\'s Rudad.',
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
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: programs.length,
                itemBuilder: (_, i) {
                  final p = programs[i];
                  return AppCard(
                    title: p.name,
                    subtitle: [
                      '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}',
                      // The number is arithmetic now, so it can say where it
                      // came from. A programme with nobody marked reads as
                      // unfinished work rather than as an empty gathering.
                      if (p.attendance == 0)
                        'Nobody marked yet'
                      else if (p.guestCount > 0)
                        '${p.markedCount} marked  ·  ${p.guestCount} others'
                      else
                        '${p.attendance} present',
                      if (p.notes != null && p.notes!.isNotEmpty) p.notes!,
                    ].join('  ·  '),
                    trailingText: '${p.attendance}',
                    // Tapping a programme opens its roster. This is where a
                    // circle's attendance now comes from; before, the row was
                    // inert and the only figure was whatever had been typed
                    // into the form.
                    onTap: () =>
                        context.push('${Routes.circle}/attendance/${p.id}'),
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
    final profile = ref.read(currentProfileProvider).valueOrNull;
    if (profile == null || profile.circleId == null) return;

    final result = await showModalBottomSheet<_ProgramDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ProgramForm(),
    );
    if (result == null) return;

    try {
      final programId =
          await ref.read(programsNotifierProvider.notifier).logProgram(
                name: result.name,
                heldOn: result.date,
                loggedBy: profile.id,
                circleId: profile.circleId,
                notes: result.notes,
              );
      ref.invalidate(myCircleProgramsProvider);
      ref.invalidate(circleSummaryProvider);

      // Null id means the programme was QUEUED offline, so there is nothing to
      // attach an announcement to yet. Losing the announcement is the right
      // failure here — the programme itself is safe either way.
      if (result.announce && programId != null) {
        await announceProgram(
          ref: ref,
          wallType: 'circle',
          scopeId: profile.circleId!,
          programId: programId,
          name: result.name,
          heldOn: result.date,
        );
      }
      if (mounted) setState(() => _showSuccess = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not log the program. It will retry when online.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _ProgramDraft {
  final String name;
  final DateTime date;
  final String? notes;

  /// Post it to the circle wall with the attend buttons, so the In-Charge finds
  /// out who is coming BEFORE the gathering instead of counting heads after it.
  final bool announce;

  const _ProgramDraft({
    required this.name,
    required this.date,
    this.notes,
    this.announce = false,
  });
}

class _ProgramForm extends StatefulWidget {
  const _ProgramForm();

  @override
  State<_ProgramForm> createState() => _ProgramFormState();
}

class _ProgramFormState extends State<_ProgramForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _announce = false;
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
    return Padding(
      padding: EdgeInsets.only(
        left: spaceScreen,
        right: spaceScreen,
        top: spaceLarge,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spaceLarge,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Log a program', style: AppTextStyles.headlineLarge),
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

            // ⚠️ THE TYPED "Attendance" FIELD IS GONE ON PURPOSE. It wrote
            // `programs.attendance` directly, so a circle's headline figure
            // owed nothing to the attendance records underneath it — there
            // were none, because this scope had no marking screen at all. The
            // number is now derived (99v §2) and is set by ticking names on
            // the attendance screen, which every logged programme opens into.
            SwitchListTile.adaptive(
              value: _announce,
              onChanged: (v) => setState(() => _announce = v),
              contentPadding: EdgeInsets.zero,
              title: const Text('Announce it on the wall'),
              subtitle: const Text(
                'Everyone is notified and can answer "I\'ll be there". Their '
                'answers arrive pre-ticked when you mark attendance.',
                style: AppTextStyles.labelSmall,
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _notes,
              maxLines: 2,
              // AUDIT FIX [PASS 7]: unbounded free text into an unbounded TEXT column.
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: spaceLarge),

            PrimaryButton(label: 'Save', onPressed: _submit),
          ],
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
      announce: _announce,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    ));
  }
}
