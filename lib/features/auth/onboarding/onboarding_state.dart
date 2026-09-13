import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../app/theme.dart';
import '../../../widgets/geometric_pattern_overlay.dart';

part 'onboarding_state.g.dart';

/// Draft carried across the six onboarding screens.
///
/// The name is collected on step 2 but not used until step 4, where it is sent
/// as signup metadata. Holding it here rather than threading it through
/// GoRouter `extra` means a back-navigation or a rebuild does not lose it.
///
/// Nothing here is authority: `full_name` is a display string, and
/// `handle_new_user()` ignores any role or department in the metadata — every
/// new account is created as roofka/general regardless of what the client
/// sends.
class OnboardingDraft {
  final String fullName;

  const OnboardingDraft({this.fullName = ''});

  OnboardingDraft copyWith({String? fullName}) =>
      OnboardingDraft(fullName: fullName ?? this.fullName);
}

/// ⚠️ `keepAlive: true`, AND IT IS THE WHOLE POINT OF THIS CLASS.
///
/// `@riverpod` alone is AUTO-DISPOSE in riverpod_generator, and every use of
/// this draft is a `ref.read` — no widget ever watches it. An auto-dispose
/// provider with no listeners is created for the read and thrown away
/// immediately afterwards, so `setName` wrote into an object that ceased to
/// exist before the next screen asked for it.
///
/// The name was therefore ALWAYS empty by the time `register_account_screen`
/// sent it as signup metadata. `handle_new_user()` does
/// `NULLIF(TRIM(...), '')`, which turns '' into NULL, hits the NOT NULL
/// constraint, and lands in the exception handler that inserts **'New User'**.
///
/// That is why three profiles in the live project are called "New User": every
/// person who typed their name during registration lost it between the screen
/// that asked and the screen that used it.
///
/// The class comment above says the draft is held here so "a back-navigation
/// or a rebuild does not lose it" — the intent was right, the default worked
/// against it. `reset()` on the announcement screen still clears it at the end
/// of the flow, so keeping it alive does not leak one person's name into the
/// next registration.
@Riverpod(keepAlive: true)
class OnboardingNotifier extends _$OnboardingNotifier {
  @override
  OnboardingDraft build() => const OnboardingDraft();

  void setName(String name) => state = state.copyWith(fullName: name.trim());

  void reset() => state = const OnboardingDraft();
}

/// Shared frame for the onboarding flow: the gradient band with a step
/// indicator, and a quiet khatam texture behind the form.
///
/// The pattern no longer sits at rule 7's 25–35% onboarding band. That figure
/// was written when [GeometricPatternOverlay] still wrapped its SVG in an
/// `Opacity` widget; the opacity is folded into the tint now, so the same
/// number reads considerably stronger, and over a form it fought the field
/// borders. ~4.5% effective is the value that survives being looked at.
class OnboardingScaffold extends StatelessWidget {
  /// 1-based step, or null on screens outside the counted flow.
  final int? step;
  static const totalSteps = 6;

  final Widget child;
  final Widget? bottom;
  final bool showBack;

  const OnboardingScaffold({
    required this.child,
    this.step,
    this.bottom,
    this.showBack = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // ── Why the band ──────────────────────────────────────────────────────
    //
    // All six register screens share this scaffold, so it is the one place the
    // whole flow's chrome lives. It used to be a plain Material AppBar with a
    // hairline progress bar over a flat page — which meant registration, the
    // very next thing after sign-in, dropped the gradient the login screen had
    // just established and picked it back up again only at the dashboard.
    //
    // The band is deliberately SHORT. These are forms with keyboards over them;
    // a hero here would push the first field under the keyboard on a small
    // phone. It carries the step counter and the progress, and stops.
    return Scaffold(
      backgroundColor: context.pageSurface,
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + spaceSmall,
              bottom: spaceStandard,
            ),
            decoration: BoxDecoration(
              gradient: context.headerGradient,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(spaceLarge),
              ),
              boxShadow: context.shadowFloat,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(spaceLarge),
              ),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: GeometricPatternOverlay(
                      opacity: 0.06,
                      variant: PatternVariant.hero,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            if (showBack && Navigator.of(context).canPop())
                              IconButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: Icon(Icons.arrow_back_rounded,
                                    color: context.onHeader),
                                tooltip: MaterialLocalizations.of(context)
                                    .backButtonTooltip,
                              )
                            else
                              const SizedBox(width: spaceScreen),
                            if (step != null)
                              Text(
                                'Step $step of $totalSteps',
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: context.onHeaderSoft),
                              ),
                          ],
                        ),
                      ),
                      if (step != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                              spaceScreen, spaceSmall, spaceScreen, 0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(radiusPill),
                            child: LinearProgressIndicator(
                              value: step! / totalSteps,
                              minHeight: 5,
                              // Cyan on a frosted track, not the theme's
                              // ocean-on-inset: both of those vanish on navy.
                              color: context.highlight,
                              backgroundColor:
                                  context.onHeader.withValues(alpha: 0.20),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GeometricPatternOverlay(
                    // 28% was set when this pattern still went through an
                    // Opacity widget. It is folded into the tint now, and at
                    // anything like that strength it competes with the field
                    // borders — a form body wants a texture you notice only
                    // when you look for it. Effective alpha here is
                    // 0.10 x 0.45 = ~4.5%.
                    opacity: 0.10,
                    variant: PatternVariant.geo,
                    color: context.accent.withValues(alpha: 0.45),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: spaceScreen),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    spaceScreen, spaceSmall, spaceScreen, spaceStandard),
                child: bottom,
              ),
            ),
    );
  }
}
