import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../widgets/primary_button.dart';
import 'onboarding_state.dart';

/// Step 2 — the member's name, held in the draft until signup on step 4.
class RegisterNameScreen extends ConsumerStatefulWidget {
  const RegisterNameScreen({super.key});

  @override
  ConsumerState<RegisterNameScreen> createState() => _RegisterNameScreenState();
}

class _RegisterNameScreenState extends ConsumerState<RegisterNameScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    // Repopulate when arriving back from step 3, so going back does not erase it.
    _name = TextEditingController(
      text: ref.read(onboardingNotifierProvider).fullName,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _continue() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ref.read(onboardingNotifierProvider.notifier).setName(_name.text);
    context.go('/onboarding/hadith');
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return OnboardingScaffold(
      step: 2,
      bottom: PrimaryButton(label: 'Continue', onPressed: _continue),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: spaceXL),
            Text(
              "What's your name?",
              style: AppTextStyles.displayMedium.copyWith(color: onSurface),
            ),
            const SizedBox(height: spaceSmall),
            Text(
              'This is how you will appear to your circle.',
              style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
            ),
            const SizedBox(height: spaceXL),
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _continue(),
              // Matches the 120-char cap handle_new_user() applies server-side.
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Enter your name';
                if (t.length < 2) return 'That name looks too short';
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
