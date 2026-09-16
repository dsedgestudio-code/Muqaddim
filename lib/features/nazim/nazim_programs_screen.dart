import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/programs_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/icon_medallion.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';
import '../shared/role_shell.dart';
import '../shared/wall_actions.dart';
import '../../core/plural.dart';

/// Gatherings the Nazim holds for the whole Jamiat.
///
/// ── WHY THIS DID NOT EXIST ────────────────────────────────────────────────
/// `programs_one_source` required a programme to belong to a circle XOR a
/// pocket, so an organisation-wide ijtema satisfied neither and the CHECK
/// refused it. `prog_insert` had allowed the Nazim anything all along — the
/// constraint was the whole blocker, and `99v` §1 opens the third case.
///
/// Everything downstream was already built for it. `programRosterProvider`
/// hands back every active profile for a scopeless programme, the attendance
/// screen marks them, and the org wall announces them. This screen is the way
/// in that was missing.
class NazimProgramsScreen extends ConsumerStatefulWidget {
  const NazimProgramsScreen({super.key});

  @override
  ConsumerState<NazimProgramsScreen> createState() =>
      _NazimProgramsScreenState();
}

class _NazimProgramsScreenState extends ConsumerState<NazimProgramsScreen> {
  bool _showSuccess = false;

  @override
  Widget build(BuildContext context) {
    final profile = watchProfile(ref);
    if (profile == null) return const Scaffold(body: ShimmerList());

    final programsAsync = ref.watch(orgProgramsProvider);

    return Stack(
      children: [
        Scaffold(
          appBar: const AppHeader(
            title: 'Halqa Programmes',
            subtitle: 'Held for the whole organisation',
          ),
          floatingActionButtonLocation: aboveNavCapsule,
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: _openForm,
            icon: const Icon(Icons.add),
            label: const Text('Log programme'),
          ),
          body: programsAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) =>
                ErrorState.fromError(e, () => ref.invalidate(orgProgramsProvider)),
            data: (programs) {
              if (programs.isEmpty) {
                return EmptyState(
                  illustration: EmptyStateArt.programs,
                  title: 'No halqa programmes yet',
                  subtitle: 'A gathering logged here belongs to the whole '
                      'organisation rather than to one circle — an ijtema, a '
                      'training, an annual event.',
                  action: SizedBox(
                    width: 240,
                    child: PrimaryButton(
                      label: 'Log programme',
                      icon: Icons.add,
                      onPressed: _openForm,
                    ),
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(
                    top: spaceSmall, bottom: navCapsuleHeight + spaceXL),
                itemCount: programs.length,
                itemBuilder: (_, i) {
                  final p = programs[i];
                  return AppCard(
                    title: p.name,
                    subtitle: [
                      '${p.heldOn.day}/${p.heldOn.month}/${p.heldOn.year}',
                      // The total is arithmetic now, so it can show its parts.
                      // Nobody marked reads as unfinished work rather than as
                      // an empty gathering.
                      if (p.attendance == 0)
                        'Nobody marked yet'
                      else if (p.guestCount > 0)
                        '${p.markedCount} marked  ·  '
                            '${plural(p.guestCount, 'other')}'
                      else
                        '${p.attendance} present',
                    ].join('  ·  '),
                    leading: IconMedallion(
                      icon: Icons.groups_2_rounded,
                      tone: p.attendance == 0
                          ? MedallionTone.ghost
                          : MedallionTone.wash,
                    ),
                    trailingText: '${p.attendance}',
                    onTap: () =>
                        context.push('${Routes.nazim}/attendance/${p.id}'),
                  );
                },
              );
            },
          ),
        ),
        if (_showSuccess)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Programme logged',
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
    if (profile == null) return;

    final draft = await showModalBottomSheet<_OrgProgramDraft>(
      context: context,
      // Above the floating nav capsule — see rootnav note in CHANGELOG.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _OrgProgramForm(),
    );
    if (draft == null) return;

    try {
      final programId =
          await ref.read(programsNotifierProvider.notifier).logProgram(
                name: draft.name,
                heldOn: draft.date,
                loggedBy: profile.id,
                // Both null — that IS the organisation scope.
                notes: draft.notes,
              );
      ref.invalidate(orgProgramsProvider);

      // Null id means it was queued offline, so there is nothing to attach an
      // announcement to yet. Losing the announcement is the right failure; the
      // programme itself is safe either way.
      if (draft.announce && programId != null) {
        await announceProgram(
          ref: ref,
          wallType: 'halqa',
          programId: programId,
          name: draft.name,
          heldOn: draft.date,
        );
      }
      if (mounted) setState(() => _showSuccess = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not log the programme. It will retry when online.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

class _OrgProgramDraft {
  final String name;
  final DateTime date;
  final String? notes;
  final bool announce;

  const _OrgProgramDraft({
    required this.name,
    required this.date,
    this.notes,
    this.announce = false,
  });
}

class _OrgProgramForm extends StatefulWidget {
  const _OrgProgramForm();

  @override
  State<_OrgProgramForm> createState() => _OrgProgramFormState();
}

class _OrgProgramFormState extends State<_OrgProgramForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  bool _announce = false;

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
            Text('Log a halqa programme',
                style: AppTextStyles.headlineLarge
                    .copyWith(color: context.textPrimary)),
            const SizedBox(height: spaceSmall),
            Text(
              'This belongs to the whole organisation, not to one circle. '
              'Attendance is marked from every active member.',
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceLarge),

            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Programme name'),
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
                child: Text('${_date.day}/${_date.month}/${_date.year}',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: context.textPrimary)),
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _notes,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),

            // ⚠️ THE ORG WALL IS RUFQA AND IN-CHARGES ONLY (`wall_select_org`),
            // so this reaches them and not every member. Said plainly, because
            // "announce it" otherwise reads as "tell everybody".
            SwitchListTile.adaptive(
              value: _announce,
              onChanged: (v) => setState(() => _announce = v),
              contentPadding: EdgeInsets.zero,
              title: const Text('Announce on the halqa wall'),
              subtitle: Text(
                'Every Rufqa and In-Charge is notified and can answer '
                '"I\'ll be there". Their answers arrive pre-ticked when you '
                'mark attendance.',
                style: AppTextStyles.labelSmall
                    .copyWith(color: context.textSecondary),
              ),
            ),
            const SizedBox(height: spaceStandard),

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
      // A programme cannot have happened tomorrow.
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_OrgProgramDraft(
      name: _name.text.trim(),
      date: _date,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      announce: _announce,
    ));
  }
}
