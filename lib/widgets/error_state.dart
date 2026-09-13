import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../app/theme.dart';

/// Shown when a request fails.
///
/// The message must say what went wrong and what to do — never a raw exception.
/// [fromError] maps the failures this app actually produces into wording a
/// member can act on; a PostgrestException about RLS is meaningless to them and
/// alarming to read.
///
/// ── Why it looks the way it does ──────────────────────────────────────────
///
/// An error screen is where an app most often stops looking designed: a small
/// grey glyph, a sentence, a button, all floating with equal weight in the
/// middle of a blank page. Three things fix that here.
///
/// **The icon has a home.** It sits in a tinted medallion with a soft ring, so
/// it reads as a deliberate object at the top of a composition rather than a
/// glyph someone dropped in. The tint carries the *kind* of failure — red for a
/// real fault, ocean blue for a locked door or a lost connection, neither of
/// which is the user's mistake and neither of which should be shouted at them
/// in red.
///
/// **The recovery is the only button.** Where retrying cannot help — a
/// permissions refusal — there is no button at all, because inviting someone to
/// tap Try again forever is worse than admitting the wall is real.
///
/// **It arrives.** A failed load is abrupt by nature; a short fade-and-rise
/// gives it the same entrance the content would have had, so the screen changes
/// state rather than snapping to a different one.
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  /// Overrides the default icon — offline uses a different one from denied.
  final IconData icon;

  /// The headline. Defaults to the generic one; [fromError] sets a specific
  /// heading per cause, because "Something went wrong" above a message that
  /// says exactly what went wrong is a wasted line.
  final String? title;

  /// The medallion tint. Red for faults, the theme's own accent otherwise.
  ///
  /// ⚠️ NULL MEANS "THE SEASON'S ACCENT", AND IT HAS TO BE NULLABLE FOR THAT.
  /// The default was `colorPrimary` written into a const constructor, which is
  /// a compile-time value and so can never be Ramadan's. A default that cannot
  /// move is a default that pins the widget to one season.
  final Color? tone;

  /// False where retrying genuinely cannot help.
  final bool canRetry;

  /// The underlying failure, for the cases nobody worded on purpose.
  ///
  /// Null on the conditions we recognise — a member who is offline does not
  /// need a stack trace, and offering one would make a normal state look like
  /// a crash. Set only by [fromError]'s fallback branch.
  final String? detail;

  const ErrorState({
    required this.message,
    required this.onRetry,
    this.icon = Icons.cloud_off_rounded,
    this.title,
    this.tone,
    this.canRetry = true,
    this.detail,
    super.key,
  });

  /// Build from a caught error, with wording chosen for the cause.
  factory ErrorState.fromError(Object error, VoidCallback onRetry) {
    final text = error.toString().toLowerCase();

    // Permission denied is not a fault the user can retry away — say so
    // plainly rather than inviting them to tap Try again forever.
    if (text.contains('permission denied') ||
        text.contains('row-level security') ||
        text.contains('42501')) {
      return ErrorState(
        title: 'You do not have access',
        message: 'This is not part of your role. If that seems wrong, ask your '
            'in-charge to check it.',
        onRetry: onRetry,
        icon: Icons.lock_outline_rounded,
        canRetry: false,
      );
    }

    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('failed host lookup') ||
        text.contains('timeout')) {
      return ErrorState(
        title: 'No connection',
        message: 'Your work is saved and will sync as soon as you are back '
            'online.',
        onRetry: onRetry,
        icon: Icons.cloud_off_rounded,
      );
    }

    // ⚠️ THE UNRECOGNISED CASE CARRIES ITS OWN CAUSE.
    //
    // The two branches above are conditions we understand and can word kindly.
    // Everything reaching here is a genuine fault — a missing column, a stale
    // PostgREST schema cache, a constraint — and the wording alone is useless
    // to whoever has to fix it. "It said something went wrong" cost a whole
    // round trip of guessing at a broken wall.
    //
    // So the raw text ships too, behind a disclosure. Collapsed, it costs a
    // member nothing; expanded, it is the difference between a bug report and
    // a shrug.
    return ErrorState(
      title: 'That did not load',
      message: 'Something went wrong on the way. Try again in a moment.',
      onRetry: onRetry,
      icon: Icons.error_outline_rounded,
      tone: colorRed,
      detail: error.toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Medallion(icon: icon, tone: tone ?? context.accent),
        const SizedBox(height: spaceLarge),
        Text(
          title ?? 'Something went wrong',
          style: AppTextStyles.headlineLarge.copyWith(color: context.textPrimary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: spaceSmall),
        // Capped measure. A message running the full width of a tablet is one
        // long line the eye loses its place in; ~34em is the readable band for
        // a centred paragraph this short.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            message,
            style: AppTextStyles.bodyMedium.copyWith(color: context.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
        if (canRetry) ...[
          const SizedBox(height: spaceLarge),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
          ),
        ],
        if (detail != null) ...[
          const SizedBox(height: spaceLarge),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: _Detail(text: detail!),
          ),
        ],
      ],
    );

    final animated = context.reducedMotion
        ? content
        : content
            .animate()
            .fadeIn(duration: motionSlow, curve: curveEmphasized)
            .slideY(begin: 0.05, end: 0, curve: curveEmphasized);

    // ⚠️ THIS WIDGET IS USED BOTH WAYS, AND ONLY ONE OF THEM WAS SAFE.
    //
    // Most screens hand it straight to `Scaffold.body`, where centring it in
    // the viewport and letting it scroll on a short phone is exactly right.
    // But several put it INSIDE a ListView — `finance_statement_screen` does,
    // because only part of that page fails — and a vertical
    // `SingleChildScrollView` inside a vertical scroll view is given infinite
    // height. Flutter asserts on it (`box.dart:2251`), repeatedly, and the
    // console fills with the same failure while the screen still half-draws.
    //
    // So it adapts instead: scroll and centre where there is a viewport to
    // centre in, lay out plainly where the caller is already the scroller.
    // Doing this here rather than at each call site means the next screen to
    // use it cannot get it wrong.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return Padding(
            padding: const EdgeInsets.all(spaceXL),
            child: animated,
          );
        }
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(spaceXL),
            child: animated,
          ),
        );
      },
    );
  }
}

/// The tinted disc the icon sits in, with a soft ring around it.
///
/// Two concentric washes rather than one flat circle: the outer ring at a third
/// of the inner alpha makes the medallion sit *in* the page instead of on it,
/// the same way the two-layer card shadow does.
class _Medallion extends StatelessWidget {
  final IconData icon;
  final Color tone;

  const _Medallion({required this.icon, required this.tone});

  @override
  Widget build(BuildContext context) {
    final strong = context.isDark ? 0.22 : 0.12;

    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tone.withValues(alpha: strong * 0.35),
      ),
      child: Center(
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tone.withValues(alpha: strong),
          ),
          child: Icon(icon, size: 30, color: tone),
        ),
      ),
    );
  }
}

/// The raw failure, collapsed.
///
/// A member never opens this and loses nothing by its being there. Whoever is
/// debugging opens it once and gets the actual Postgres message instead of a
/// paraphrase — which is the whole point, because the paraphrase is what made
/// a broken wall take a round trip of guessing to diagnose.
///
/// Selectable, so the text can be copied out of a screenshot-free report.
class _Detail extends StatelessWidget {
  final String text;

  const _Detail({required this.text});

  @override
  Widget build(BuildContext context) {
    return Theme(
      // The default divider on an ExpansionTile draws a line above and below
      // it, which reads as a section break in the middle of a centred column.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: spaceMedium),
        dense: true,
        title: Text(
          'Technical details',
          style: AppTextStyles.labelSmall.copyWith(color: context.textMuted),
          textAlign: TextAlign.center,
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(spaceMedium),
            decoration: BoxDecoration(
              color: context.insetSurface,
              borderRadius: BorderRadius.circular(radiusSmall),
            ),
            child: SelectableText(
              text,
              style: AppTextStyles.labelSmall
                  .copyWith(color: context.textSecondary, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
