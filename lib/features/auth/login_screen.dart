import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/supabase_service.dart';
import '../../widgets/geometric_pattern_overlay.dart';
import '../../widgets/primary_button.dart';

/// Sign In screen.
///
/// The first thing anyone ever sees, and — until this rewrite — the only screen
/// in the app with no gradient on it anywhere. It was a flat page: the khatam
/// at 12% over the page surface, a logo, a white card. Nothing wrong with it,
/// and nothing about it said Muqaddim.
///
/// It now opens the way every dashboard opens: the navy → ocean band with the
/// khatam at 8%, and the form card lifted over the seam where that band ends.
/// The overlap is the point — a card straddling the boundary belongs to neither
/// surface, so the eye reads depth rather than two stacked rectangles. It is
/// the same composition as design_ref_11's progress card sitting under its
/// header, which is the structure the whole app is built on.
class LoginScreen extends ConsumerStatefulWidget {
  /// Set when the user has just registered and Supabase returned no session,
  /// because "Confirm email" is enabled on the project.
  ///
  /// Their account DOES exist. Without this they landed here with a sign-in
  /// form and no explanation, which reads as "registration failed" — the one
  /// thing that did not happen.
  final String? justRegistered;

  const LoginScreen({this.justRegistered, super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Email a reset link. BUILD_18 item 35.
  ///
  /// ⚠️ THE SAME MESSAGE WHETHER OR NOT THE ACCOUNT EXISTS. Supabase answers
  /// identically by design, and this matches it: "no account with that address"
  /// would turn a public login form into a way to enumerate every member of the
  /// organisation.
  ///
  /// Only the email is validated — the password field is left alone, because
  /// somebody who has forgotten their password cannot fill it in and being
  /// asked to is exactly the wall they are already stuck behind.
  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      AppFeedback.showError(context,
          message: 'Enter your email address first, then tap this again.');
      return;
    }

    AppFeedback.tap();
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) {
        AppFeedback.showSuccess(
          context,
          message: 'If an account uses $email, a reset link is on its way. '
              'Check your inbox and your spam folder.',
        );
      }
    } catch (_) {
      if (mounted) {
        AppFeedback.showError(
          context,
          message: 'Could not send the reset link. Check your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    AppFeedback.tap();
    setState(() => _busy = true);
    try {
      await supabase.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      AppFeedback.successHaptic();
      // No manual navigation — router redirect automatically routes by role.
    } on AuthException catch (e) {
      final msg = switch (e.statusCode) {
        '400' => 'Email or password is incorrect.',
        '422' => 'That email address is not valid.',
        _ => e.message,
      };
      if (mounted) AppFeedback.showError(context, message: msg);
    } catch (_) {
      if (mounted) {
        AppFeedback.showError(
          context,
          message: 'Could not sign in. Please check your internet connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The band must end BEHIND the card, never level with its edge. Tied to
    // screen height rather than a fixed number so a short phone does not end up
    // with the seam cutting across the email field.
    final bandHeight =
        (MediaQuery.sizeOf(context).height * 0.42).clamp(240.0, 380.0);

    return Scaffold(
      backgroundColor: context.pageSurface,
      body: Stack(
        children: [
          // ── The band ──────────────────────────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bandHeight,
            child: Container(
              decoration: BoxDecoration(
                gradient: context.headerGradient,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(spaceXL),
                ),
                boxShadow: context.shadowFloat,
              ),
              child: const ClipRRect(
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(spaceXL),
                ),
                // Rule 7: 8% on a hero surface, same as DashboardHeader.
                child: GeometricPatternOverlay(
                  opacity: 0.08,
                  variant: PatternVariant.hero,
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              // Always scrollable so the register link stays reachable on a
              // short phone with the keyboard open.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: spaceXL),
              child: Column(
                children: [
                  const SizedBox(height: spaceXL),

                  // The logo in a frosted disc. The asset is a colour mark and
                  // would sink into the navy on its own; the disc gives it a
                  // surface to sit on, and matches the Hijri pill's treatment
                  // on the dashboard header.
                  // The frosted disc is gone — see the note on the splash
                  // screen's `_Logo`, which carried the same construction and
                  // the same reason for it. The shield does not sink into navy
                  // the way the old mark did, and a circle behind a shield is
                  // two silhouettes arguing.
                  SizedBox(
                    width: 112,
                    height: 112,
                    child: Image.asset(
                      'assets/images/logov3.png',
                      cacheWidth: 336,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.account_balance_rounded,
                        size: 44,
                        color: context.onHeader,
                      ),
                    ),
                  ),

                  const SizedBox(height: spaceStandard),
                  Text(
                    'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                    style: TextStyle(
                      fontFamily: 'NotoNaskhArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: context.onHeaderSoft,
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: spaceSmall),
                  Text(
                    'Muqaddim',
                    style: AppTextStyles.heroName.copyWith(fontSize: 30),
                  ),
                  Text(
                    'Islami Jamiat Talaba Pakistan',
                    style:
                        AppTextStyles.labelSmall.copyWith(color: context.onHeaderSoft),
                  ),

                  const SizedBox(height: spaceXL),

                  // ── The card, straddling the seam ───────────────────────
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: Container(
                      padding: const EdgeInsets.all(spaceLarge),
                      decoration: BoxDecoration(
                        color: context.cardSurface,
                        borderRadius: BorderRadius.circular(radiusSheet - 4),
                        border: Border.all(color: context.hairline),
                        boxShadow: context.shadowFloat,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              widget.justRegistered != null
                                  ? 'Almost there'
                                  : 'Sign in',
                              style: AppTextStyles.displayMedium
                                  .copyWith(color: context.textPrimary),
                            ),
                            const SizedBox(height: spaceMicro),
                            Text(
                              widget.justRegistered != null
                                  ? 'Your account is created. Open the '
                                      'confirmation link we sent to '
                                      '${widget.justRegistered}, then sign in '
                                      'here and pick your circle.'
                                  : 'With the email your circle registered.',
                              style: AppTextStyles.bodyMedium
                                  .copyWith(color: context.textSecondary),
                            ),
                            const SizedBox(height: spaceLarge),

                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Email address',
                                hintText: 'member@example.com',
                                prefixIcon:
                                    Icon(Icons.mail_outline_rounded, size: 20),
                              ),
                              validator: (v) {
                                final t = v?.trim() ?? '';
                                if (t.isEmpty) return 'Enter your email address';
                                if (!t.contains('@') || !t.contains('.')) {
                                  return 'Enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: spaceStandard),

                            TextFormField(
                              controller: _password,
                              obscureText: _obscure,
                              autofillHints: const [AutofillHints.password],
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _signIn(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 20),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 20,
                                  ),
                                  tooltip: _obscure
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                ),
                              ),
                              validator: (v) => (v == null || v.isEmpty)
                                  ? 'Enter your password'
                                  : null,
                            ),

                            // BUILD_18 item 35. Before this there was no way
                            // back into a locked account at all — a forgotten
                            // password meant asking a developer.
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _busy ? null : _resetPassword,
                                child: const Text('Forgot password?'),
                              ),
                            ),

                            const SizedBox(height: spaceSmall),
                            PrimaryButton(
                              label: 'Sign in',
                              isLoading: _busy,
                              onPressed: _signIn,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: spaceStandard),
                  // Styled by textButtonTheme now, not a hand-rolled TextStyle
                  // that had to re-derive its own dark-mode colour.
                  TextButton(
                    onPressed:
                        _busy ? null : () => context.go(Routes.onboarding),
                    child: const Text('New member? Register with your circle'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
