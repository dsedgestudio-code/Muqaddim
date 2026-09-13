import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/halqa_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/primary_button.dart';

/// Add a Nazim, which founds his halqa.
///
/// ⚠️ TWO IRREVERSIBLE THINGS HAPPEN HERE AND BOTH ARE SAID ON THE SCREEN.
///
/// A login is created for somebody else, and a new halqa comes into existence
/// with him at the head of it. Nothing in stage 2 deletes either: removing a
/// halqa is still open in HALQA.md, and deleting an account needs the admin API
/// and a service_role key, which no phone will ever hold.
///
/// ⚠️ AND THE PASSWORD IS SHOWN ONCE. The owner asked for it to be emailed to
/// him; the app cannot send mail — no provider, no Edge Function — and the two
/// ways to get one were new infrastructure plus an API key, or Supabase's auth
/// mail, which delivers a LINK rather than a password. He chose on-screen only,
/// which means closing this screen without writing it down loses it for good.
/// That sentence is on the screen, not only in this comment.
class AddNazimScreen extends ConsumerStatefulWidget {
  const AddNazimScreen({super.key});

  @override
  ConsumerState<AddNazimScreen> createState() => _AddNazimScreenState();
}

class _AddNazimScreenState extends ConsumerState<AddNazimScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _halqa = TextEditingController();

  bool _busy = false;
  NewAccount? _created;

  /// Set when founding this halqa brought the region into being and nobody
  /// heads it yet. See [_headStep].
  bool _needsHead = false;
  NewAccount? _head;
  final _headName = TextEditingController();
  final _headEmail = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _halqa.dispose();
    _headName.dispose();
    _headEmail.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create this halqa?'),
        content: Text(
          '${_halqa.text.trim()} will exist from now on, with '
          '${_name.text.trim()} running it. It starts empty — no circles, no '
          'pockets, no members and no money.\n\n'
          'Neither the halqa nor the account can be removed from the app.',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      final account = await ref.read(halqaAdminProvider.notifier).addNazim(
            fullName: _name.text,
            email: _email.text,
            halqaName: _halqa.text,
          );
      if (!mounted) return;
      AppFeedback.successHaptic();
      final needsHead = await ref.read(ilaqaNeedsHeadProvider.future);
      if (!mounted) return;
      setState(() {
        _created = account;
        _needsHead = needsHead;
      });
    } on AuthException catch (e) {
      _error(e.statusCode == '422'
          ? 'That email already has an account.'
          : e.message);
    } on PostgrestException catch (e) {
      _error(e.code == '23505'
          ? 'A halqa with that name already exists.'
          : e.message);
    } catch (_) {
      _error('Could not create the halqa. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _error(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text(message), backgroundColor: colorRed));
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: AppHeader(
        title: created == null ? 'Add a Nazim' : 'Write this down',
        subtitle: created == null
            ? 'A new halqa, and the man who runs it.'
            : 'It will not be shown again.',
      ),
      body: created == null ? _form(context) : _credentials(context, created),
    );
  }

  Widget _form(BuildContext context) => Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(spaceScreen),
          children: [
            Text(
              'The app creates the login itself, so he does not register '
              'first. Give him the email and password on the next screen.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: spaceLarge),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'His name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'A name is needed' : null,
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'His email',
                prefixIcon: Icon(Icons.alternate_email),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'An email is needed';
                // Deliberately loose: the server is what actually judges an
                // address, and a strict pattern here only rejects real ones.
                if (!t.contains('@') || !t.contains('.')) {
                  return 'That does not look like an email';
                }
                return null;
              },
            ),
            const SizedBox(height: spaceStandard),
            TextFormField(
              controller: _halqa,
              textCapitalization: TextCapitalization.words,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'His halqa',
                helperText: 'Everyone sees this name when they register.',
                prefixIcon: Icon(Icons.location_city_outlined),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'A halqa needs a name' : null,
            ),
            const SizedBox(height: spaceLarge),
            PrimaryButton(
              label: 'Create the halqa',
              icon: Icons.add_moderator_outlined,
              isLoading: _busy,
              onPressed: _create,
            ),
          ],
        ),
      );

  Widget _credentials(BuildContext context, NewAccount account) {
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(spaceScreen),
      children: [
        Container(
          padding: const EdgeInsets.all(spaceStandard),
          decoration: BoxDecoration(
            color: colorWarning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(spaceMedium),
            border: Border.all(color: colorWarning),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warning_amber_rounded, color: colorWarning),
              const SizedBox(width: spaceMedium),
              Expanded(
                child: Text(
                  'This password is not stored anywhere and cannot be shown '
                  'again. Copy it now and give it to him.',
                  style: text.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: spaceLarge),
        Text('${account.halqaName} now exists.', style: text.titleMedium),
        const SizedBox(height: spaceLarge),
        _field(context, 'Email', account.email),
        const SizedBox(height: spaceMedium),
        _field(context, 'Password', account.password),
        const SizedBox(height: spaceLarge),
        PrimaryButton(
          label: 'Copy both',
          icon: Icons.copy_all_outlined,
          onPressed: () {
            Clipboard.setData(ClipboardData(
                text: '${account.email}\n${account.password}'));
            AppFeedback.successHaptic();
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(content: Text('Copied.')));
          },
        ),
        if (_needsHead) _headStep(context),
      ],
    );
  }

  /// ⚠️ THE SECOND HALQA IS WHAT CREATES THE REGION, and the region needs a
  /// head. This step appears only when it has none — which, after the first
  /// success, is exactly once in the life of the organisation.
  ///
  /// It is offered here rather than made automatically because the account
  /// needs a name and an email nobody but the person doing this knows, and
  /// because its password is shown once and has to be read off a screen
  /// somebody is actually looking at.
  Widget _headStep(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final head = _head;

    if (head != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: spaceXL),
          Text('The region head', style: text.titleMedium),
          const SizedBox(height: spaceMedium),
          _field(context, 'Email', head.email),
          const SizedBox(height: spaceMedium),
          _field(context, 'Password', head.password),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: spaceXL),
        const Divider(),
        const SizedBox(height: spaceStandard),
        Text('There are two halqas now', style: text.titleMedium),
        const SizedBox(height: spaceSmall),
        Text(
          'A region exists above them and needs a head. He sees every '
          'halqa, appoints every Nazim, and from now on adding a Nazim is '
          'his job rather than yours.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: spaceStandard),
        TextField(
          controller: _headName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'His name',
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        const SizedBox(height: spaceStandard),
        TextField(
          controller: _headEmail,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'His email',
            prefixIcon: Icon(Icons.alternate_email),
          ),
        ),
        const SizedBox(height: spaceStandard),
        PrimaryButton(
          label: 'Create the region head',
          icon: Icons.workspace_premium_outlined,
          isLoading: _busy,
          onPressed: _createHead,
        ),
      ],
    );
  }

  Future<void> _createHead() async {
    if (_headName.text.trim().isEmpty || !_headEmail.text.contains('@')) {
      _error('A name and an email are needed.');
      return;
    }
    setState(() => _busy = true);
    try {
      final head = await ref.read(halqaAdminProvider.notifier).createIlaqaHead(
            fullName: _headName.text,
            email: _headEmail.text,
          );
      if (!mounted) return;
      AppFeedback.successHaptic();
      setState(() => _head = head);
    } on AuthException catch (e) {
      _error(e.statusCode == '422'
          ? 'That email already has an account.'
          : e.message);
    } catch (e) {
      _error('Could not create the region head. ');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(BuildContext context, String label, String value) => Container(
        padding: const EdgeInsets.all(spaceStandard),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(spaceMedium),
          border: Border.all(color: context.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: spaceMicro),
            SelectableText(
              value,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 18,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      );
}
