import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/router.dart';
import '../../../app/theme.dart';
import '../../../core/supabase_service.dart';
import '../../../widgets/primary_button.dart';
import 'onboarding_state.dart';

/// Step 4 — create the account.
///
/// `full_name` is sent as signup metadata, which `handle_new_user()` reads,
/// trims and caps at 120 characters. Nothing else in that metadata carries
/// weight: role and department are hardcoded to roofka/general server-side, so
/// a tampered client cannot register itself as Nazim.
class RegisterAccountScreen extends ConsumerStatefulWidget {
  const RegisterAccountScreen({super.key});

  @override
  ConsumerState<RegisterAccountScreen> createState() =>
      _RegisterAccountScreenState();
}

class _RegisterAccountScreenState extends ConsumerState<RegisterAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      final res = await supabase.auth.signUp(
        email: _email.text.trim(),
        password: _password.text,
        data: {'full_name': ref.read(onboardingNotifierProvider).fullName},
      );

      if (!mounted) return;

      // ⚠️ THE RESULT IS LOAD-BEARING. It used to be discarded, and that one
      // omission produced BOTH of the register flow's symptoms.
      //
      // With "Confirm email" enabled in Supabase — the default on a new
      // project — `signUp` creates the user and returns NO SESSION. The
      // account genuinely exists, so nothing here looks like it failed, but
      // `auth.uid()` is then NULL for every request that follows:
      //
      //   * `circles_select_all` is `USING (auth.uid() IS NOT NULL)`, so the
      //     circle picker loaded ZERO rows and read as "no circles exist".
      //   * `circle_join_requests` insert requires `requester_id = auth.uid()`,
      //     so tapping a circle could never work.
      //   * "I'll do this later" goes to /waiting, which is not an auth route,
      //     so the redirect sent them to /login — the account was created and
      //     they were bounced to sign in, with no idea why.
      //
      // Sending them into the circle picker without a session is therefore
      // never right. Say what happened instead.
      if (res.session == null) {
        context.go(Routes.login, extra: _email.text.trim());
        return;
      }

      // Go before the router's redirect can fire: the new session resolves to a
      // profile with no circle, which would otherwise bounce straight to
      // /waiting and skip the circle-picking step entirely.
      context.go('/onboarding/circle');
    } on AuthException catch (e) {
      _showError(switch (e.statusCode) {
        '422' => 'That email is already registered, or the password is too weak.',
        '429' => 'Too many attempts. Wait a moment and try again.',
        _ => e.message,
      });
    } catch (_) {
      _showError('Could not create your account. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: colorRed),
      );
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return OnboardingScaffold(
      step: 4,
      bottom: PrimaryButton(
        label: 'Create Account',
        isLoading: _busy,
        onPressed: _createAccount,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: spaceLarge),
              Text(
                'Create your account',
                style: AppTextStyles.displayMedium.copyWith(color: onSurface),
              ),
              const SizedBox(height: spaceLarge),

              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Enter your email';
                  if (!t.contains('@') || !t.contains('.')) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) {
                  final t = v ?? '';
                  if (t.isEmpty) return 'Choose a password';
                  // Supabase rejects under 6 by default; say so before the
                  // round trip rather than after.
                  if (t.length < 8) return 'Use at least 8 characters';
                  return null;
                },
              ),
              const SizedBox(height: spaceStandard),

              TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _createAccount(),
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match' : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
