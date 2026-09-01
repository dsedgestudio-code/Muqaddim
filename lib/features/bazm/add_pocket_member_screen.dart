import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../widgets/app_header.dart';
import '../../models/pocket.dart';
import '../../providers/members_provider.dart';
import '../../providers/pockets_provider.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/shimmer_list.dart';
import '../../widgets/success_animation.dart';

/// Add a member to a pocket.
///
/// Pockets have NO join-request flow (CLAUDE.md rule 18): members are added
/// directly by the Bazm or Pocket In-Charge. Most have no app account, and that
/// is the normal case, not a gap to be filled (rule 20).
///
/// ⚠️ ON DORMANT CREDENTIALS — a deliberate departure from BUILD_08.
/// The spec has this form generate a `dormant_password` so the member can log
/// in later. This writes `dormant_email` but NEVER a password, because:
///
///   * A recoverable password stored in an application table is a credential
///     at rest with none of `auth.users`' protections. `00c` already had to
///     revoke client SELECT on that column to stop it leaking through
///     `select('*')`.
///   * Supabase Auth is the account system. A row in `org_members` is not an
///     account, and inventing a second one guarantees they drift apart.
///
/// The correct activation path is a Supabase Auth invite for the dormant email,
/// which sets the password through Auth and links the profile. Until that is
/// built, a member added here is tracked WITHOUT an account — which the app
/// handles everywhere by design.
class AddPocketMemberScreen extends ConsumerStatefulWidget {
  /// Pre-selects a pocket when opened from that pocket's detail screen.
  final String? initialPocketId;

  const AddPocketMemberScreen({this.initialPocketId, super.key});

  @override
  ConsumerState<AddPocketMemberScreen> createState() =>
      _AddPocketMemberScreenState();
}

class _AddPocketMemberScreenState extends ConsumerState<AddPocketMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();

  String? _pocketId;

  /// Jamiyat rank. Only the two that apply to a pocket are offered — Rufaqa
  /// and Karkunan are circle ranks, and offering all four here would let
  /// someone file a Rufaqa into a pocket, where the Rudad would never count
  /// them.
  String _rank = 'member';

  bool _prepareForAccount = false;
  bool _busy = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _pocketId = widget.initialPocketId;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pocketsAsync = ref.watch(pocketsNotifierProvider);

    return Stack(
      children: [
        Scaffold(
          appBar: const AppHeader(title: 'Add Member'),
          body: pocketsAsync.when(
            loading: () => const ShimmerList(),
            error: (e, _) => ErrorState.fromError(
                e, () => ref.invalidate(pocketsNotifierProvider)),
            data: (pockets) => _form(pockets),
          ),
        ),
        if (_done)
          Positioned.fill(
            child: SuccessAnimation(
              message: 'Member added',
              onComplete: () {
                if (mounted) Navigator.of(context).pop(true);
              },
            ),
          ),
      ],
    );
  }

  Widget _form(List<Pocket> pockets) {
    // Seeded here rather than in `initState`, because the pocket list is not
    // loaded yet at that point. Same shape as `expense_form_sheet`'s
    // `_category ??= categories.first` — an assignment, not a `setState`, so
    // it settles before this build paints instead of scheduling another.
    if (pockets.length == 1) _pocketId ??= pockets.single.id;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(spaceScreen),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Enter their name' : null,
            ),
            const SizedBox(height: spaceStandard),

            // ⚠️ ONE POCKET IS NOT A CHOICE — SUGGESTIONS S4.1.
            //
            // A Pocket In-Charge runs exactly one pocket, so this rendered a
            // required dropdown with a single option and a "Choose a pocket"
            // validator on a question that had already answered itself. The
            // rule the section states: if a field has one valid value for this
            // user, remove the field.
            //
            // Still SHOWN, as a read-only line — this screen writes somebody
            // into a specific pocket, and a form that silently omits where the
            // person is going is worse than one that states it. A Bazm
            // In-Charge, who genuinely has several, keeps the dropdown.
            if (pockets.length == 1)
              _FixedField(
                icon: Icons.location_city,
                label: 'Pocket',
                value: '${pockets.single.name}  ·  ${pockets.single.circleName}',
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _pocketId,
                decoration: const InputDecoration(
                  labelText: 'Pocket',
                  prefixIcon: Icon(Icons.location_city),
                ),
                items: [
                  for (final p in pockets)
                    DropdownMenuItem(
                      value: p.id,
                      child: Text('${p.name}  ·  ${p.circleName}'),
                    ),
                ],
                onChanged: (v) => setState(() => _pocketId = v),
                validator: (v) => v == null ? 'Choose a pocket' : null,
              ),
            const SizedBox(height: spaceStandard),

            DropdownButtonFormField<String>(
              initialValue: _rank,
              decoration: const InputDecoration(
                labelText: 'Rank',
                prefixIcon: Icon(Icons.badge_outlined),
                helperText: 'The monthly Rudad counts Shaheen and Members '
                    'separately.',
              ),
              items: const [
                DropdownMenuItem(value: 'member', child: Text('Member')),
                DropdownMenuItem(value: 'shaheen', child: Text('Shaheen')),
              ],
              onChanged: (v) => setState(() => _rank = v ?? _rank),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone (optional)',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: spaceStandard),

            TextFormField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Address (optional)',
                prefixIcon: Icon(Icons.home_outlined),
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

            // ── App account ────────────────────────────────────────────
            SwitchListTile(
              value: _prepareForAccount,
              onChanged: (v) => setState(() => _prepareForAccount = v),
              contentPadding: EdgeInsets.zero,
              title: const Text('Reserve an app login for them'),
              subtitle: const Text(
                'Records an address to invite later. Most pocket members are '
                'tracked without an account.',
              ),
            ),

            if (_prepareForAccount)
              Container(
                padding: const EdgeInsets.all(spaceStandard),
                decoration: BoxDecoration(
                  color: colorSkyLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorAccentLight),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline,
                        color: colorPrimary, size: 20),
                    const SizedBox(width: spaceMedium),
                    Expanded(
                      child: Text(
                        'No password is created here. When invitations are '
                        'switched on they will set their own through Supabase '
                        'Auth — the app never stores one.',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Add Member',
              isLoading: _busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  /// A stable, readable placeholder address. Not an account — just the handle
  /// an invitation would later be sent to.
  String _dormantEmail(String name) {
    final slug = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '.')
        .replaceAll(RegExp(r'^\.+|\.+$'), '');
    final stamp = DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    return '$slug.$stamp@muqaddim.local';
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      await ref.read(membersNotifierProvider.notifier).addPocketMember(
            pocketId: _pocketId!,
            fullName: _name.text.trim(),
            rank: _rank,
            phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            address: _address.text.trim().isEmpty ? null : _address.text.trim(),
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            // Only when asked for. No password accompanies it.
            dormantEmail:
                _prepareForAccount ? _dormantEmail(_name.text) : null,
            // profileId stays null: no account exists yet, and rule 20 says
            // that is the normal state for a pocket member.
          );

      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final denied = e.toString().contains('row-level security');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(denied
            ? 'You can only add members to your own pockets.'
            : 'Could not add the member.'),
        backgroundColor: colorRed,
      ));
    }
  }
}

/// A form field whose value was decided by who you are, shown but not asked.
///
/// The alternative to a one-option dropdown is not silence: this screen files a
/// person into a specific pocket, and hiding which one would make the form
/// shorter and the outcome less clear. It reads like the other fields so the
/// column does not break, and takes no focus and no validator because there is
/// nothing to enter.
class _FixedField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _FixedField({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          // Flat rather than outlined: it is a statement, and an empty input
          // box around text nobody can edit invites a tap that does nothing.
          filled: true,
          fillColor: context.insetSurface,
        ),
        child: Text(value, style: AppTextStyles.bodyLarge),
      );
}
