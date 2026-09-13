import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'geometric_pattern_overlay.dart';

/// The app bar every screen below a dashboard wears.
///
/// ── The problem it solves ─────────────────────────────────────────────────
///
/// The dashboards open with [DashboardHeader]: a full-bleed navy→ocean
/// gradient carrying the Bismillah, the Hijri date and the prayer strip. It is
/// the app's signature and it is why the dashboards look expensive.
///
/// Every other screen opened with a bare transparent `AppBar` and a word. Same
/// app, same palette, but nothing carried over — so the moment you tapped into
/// Books or Rufqa or Expenses, the design stopped. That is the "shoved
/// together" feeling: not that the secondary screens were ugly, but that they
/// were unrelated to the screen you arrived from.
///
/// This is the hero's quiet relative. Same gradient, same khatam pattern, same
/// corner treatment — at a fraction of the height, because a list screen
/// cannot afford to spend 280pt on a greeting. It says "same app" in the
/// periphery and then gets out of the way, which is what a working screen
/// needs and what a hero would not give it.
///
/// ── Why the pattern sits at 6% and not 8% ─────────────────────────────────
///
/// Rule 7 puts the khatam at 8% on hero surfaces. This band is a third of the
/// height, so the same 8% reads noticeably busier per square inch — the motif
/// repeats more times in less space. 6% lands it at the same *apparent*
/// texture as the hero it is echoing.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  /// One line under the title — the scope, the count, the period. The thing
  /// that tells someone which circle's members these are.
  final String? subtitle;

  final List<Widget>? actions;

  /// Pinned under the title inside the gradient — a search field, a filter
  /// row, a period selector.
  ///
  /// Putting it INSIDE the band rather than above the list is most of the
  /// point: a search box floating on the page between a flat app bar and the
  /// first row belongs to neither, and that orphaned strip was on most of the
  /// list screens in this app.
  final Widget? bottom;

  /// Height of [bottom]. Defaults to [tabBarHeight] when [bottom] is a
  /// [TabBar], because that is the overwhelmingly common case and forgetting
  /// it collapses the tabs to nothing.
  final double? bottomHeight;

  /// The height a [TabBar] wants in this slot.
  static const double tabBarHeight = 46;

  /// A search field's height in this slot. See [HeaderSearchField].
  static const double searchHeight = HeaderSearchField.height;

  bool get _isTabBar => bottom is TabBar || bottom is PreferredSizeWidget;

  double get _bottomHeight => bottomHeight ?? (_isTabBar ? tabBarHeight : 0);

  /// Overrides the automatic back button.
  final Widget? leading;

  const AppHeader({
    required this.title,
    this.subtitle,
    this.actions,
    this.bottom,
    this.bottomHeight,
    this.leading,
    super.key,
  });

  /// Title row + optional subtitle line + optional bottom slot.
  ///
  /// Excludes the status bar, which [AppBar] adds for us — this is the
  /// contract `PreferredSizeWidget` asks for.
  static const double _barHeight = 60;
  static const double _subtitleHeight = 20;

  /// ⚠️ `preferredSize` cannot see a BuildContext, so it cannot read the text
  /// scaler — which is why this bar overflowed by 6px at 1.6× text. A
  /// `PreferredSizeWidget` must report ONE height, and the content inside it
  /// grows with the reader's font size whether the number knows it or not.
  ///
  /// The fix is to reserve the space the largest sensible text needs, and let
  /// the title row size itself within that. The bar is a few pixels taller at
  /// default text than it strictly has to be; that is the price of a contract
  /// that cannot be handed the information it needs.
  ///
  /// The title row itself is a ConstrainedBox with this as its MINIMUM, so it
  /// grows into the reserved space rather than being pinned to a fixed height.
  /// The title block is a FIXED height, exactly as Material's own AppBar is.
  /// Text inside it ellipsises, and the subtitle is dropped entirely once the
  /// reader's text scale passes 1.3 — the same graceful degradation the nav
  /// label uses. Growing the bar with the font instead was tried and it cannot
  /// work: preferredSize has no BuildContext, so it cannot know the scale, and
  /// reserving the 1.6x ceiling made the bar 50%% too tall for everybody else.
  double get _titleBlockHeight =>
      _barHeight + (subtitle != null ? _subtitleHeight : 0);

  @override
  Size get preferredSize => Size.fromHeight(
        _titleBlockHeight + _bottomHeight + (bottom != null ? spaceMedium : 0),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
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
            // ⚠️ This is NOT an `AppBar`, so nothing here inherits
            // `appBarTheme.actionsIconTheme`. Left alone, every action icon
            // and the back chevron would take `iconButtonTheme`'s slate-grey
            // foreground and disappear against the navy. Both themes are
            // overridden — `IconButtonTheme` wins over ambient `IconTheme` for
            // an `IconButton`, and the plain `IconTheme` catches bare `Icon`s
            // a caller passes as an action.
            IconTheme(
              data: IconThemeData(color: context.onHeader, size: 22),
              child: IconButtonTheme(
                data: IconButtonThemeData(
                  style: ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(context.onHeader),
                    overlayColor: WidgetStatePropertyAll(
                        context.onHeader.withValues(alpha: 0.14)),
                    minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
                    shape: const WidgetStatePropertyAll(CircleBorder()),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: _titleBlockHeight,
                        child: NavigationToolbar(
                          // Left-aligned, like the greeting on every dashboard.
                          // NavigationToolbar centres its middle by default,
                          // which put the title on the app's axis of symmetry
                          // while the hero it is echoing starts hard left —
                          // two different alignments one tap apart.
                          centerMiddle: false,
                          leading: leading ?? const _BackButton(),
                          middle: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: AppTextStyles.headlineLarge.copyWith(
                                  color: context.onHeader,
                                  fontSize: 19,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (subtitle != null &&
                                  MediaQuery.textScalerOf(context).scale(11) <=
                                      11 * 1.3)
                                Text(
                                  subtitle!,
                                  // colorSkyLight on the gradient, not white at
                                  // low opacity: a translucent white over a
                                  // gradient shifts hue across the band, and the
                                  // subtitle would read cooler on one side than
                                  // the other.
                                  style: AppTextStyles.labelSmall
                                      .copyWith(color: context.onHeaderSoft),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                          trailing: actions == null || actions!.isEmpty
                              ? null
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: actions!,
                                ),
                          middleSpacing: spaceMedium,
                        ),
                      ),
                      if (bottom != null) ...[
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                              // A TabBar manages its own horizontal insets and
                              // is meant to run edge to edge; anything else in
                              // this slot honours the 20px screen margin.
                              _isTabBar ? 0 : spaceScreen,
                              0,
                              _isTabBar ? 0 : spaceScreen,
                              spaceMedium),
                          child: SizedBox(
                            height: _bottomHeight,
                            // The theme's TabBar renders its labels in ocean
                            // blue on an indicator of the same colour — right
                            // on a page, invisible on this gradient. Any tab
                            // bar dropped into this slot is re-themed for the
                            // navy behind it rather than each caller
                            // remembering to.
                            child: TabBarTheme(
                              data: TabBarThemeData(
                                labelColor: context.onHeader,
                                unselectedLabelColor: context.onHeaderSoft,
                                labelStyle: AppTextStyles.labelLarge
                                    .copyWith(color: context.onHeader),
                                unselectedLabelStyle: AppTextStyles.labelLarge
                                    .copyWith(
                                        color: context.onHeaderSoft,
                                        fontWeight: FontWeight.w500),
                                indicator: UnderlineTabIndicator(
                                  borderRadius:
                                      BorderRadius.circular(radiusPill),
                                  borderSide: BorderSide(
                                      color: context.highlight, width: 3),
                                  insets: const EdgeInsets.symmetric(
                                      horizontal: spaceMedium),
                                ),
                                indicatorSize: TabBarIndicatorSize.tab,
                                dividerColor: Colors.transparent,
                                overlayColor: WidgetStatePropertyAll(
                                    context.onHeader.withValues(alpha: 0.08)),
                                splashFactory: NoSplash.splashFactory,
                              ),
                              child: bottom!,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The back chevron, in the header's own idiom.
///
/// `AppBar` would supply one automatically, but this is not an `AppBar` — and
/// hand-rolling it means the icon is white on the gradient rather than the
/// theme's dark-on-page colour, which is what it would otherwise inherit.
class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    if (!Navigator.of(context).canPop()) {
      return const SizedBox(width: spaceScreen);
    }
    return IconButton(
      onPressed: () => Navigator.of(context).maybePop(),
      icon: Icon(Icons.arrow_back_rounded, color: context.onHeader),
      // The default tooltip is "Back" from Material's own localisations, which
      // is right — naming it here only to keep the screen-reader label stable
      // if the app ever ships a second locale.
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    );
  }
}

/// A search field styled for sitting inside [AppHeader.bottom].
///
/// The theme's `inputDecorationTheme` fills a field with the page's inset
/// colour, which is correct on a page and invisible on the gradient. This is
/// the same field wearing frosted white instead — one widget so the ~12 list
/// screens with a search box do not each hand-roll the override.
class HeaderSearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  /// Focuses the field as the screen opens. For a screen whose whole purpose
  /// is the search — not for a list screen, where stealing focus pops the
  /// keyboard over the content the reader came to look at.
  final bool autofocus;

  /// Shows a clear button. Pass null to hide it.
  final VoidCallback? onClear;

  const HeaderSearchField({
    required this.hint,
    required this.onChanged,
    this.controller,
    this.autofocus = false,
    this.onClear,
    super.key,
  });

  /// Pass to [AppHeader.bottomHeight].
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      style: AppTextStyles.bodyLarge.copyWith(color: context.onHeader),
      cursorColor: context.onHeader,
      decoration: InputDecoration(
        hintText: hint,
        suffixIcon: onClear == null
            ? null
            : IconButton(
                icon: Icon(Icons.close_rounded,
                    color: context.onHeaderSoft, size: 18),
                onPressed: onClear,
                tooltip: 'Clear',
              ),
        suffixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 40),
        // Sky, not white-at-40%: keeps the placeholder above 4.5:1 on every
        // part of the gradient, which a translucent white does not.
        hintStyle: AppTextStyles.bodyMedium.copyWith(color: context.onHeaderSoft),
        prefixIcon:
            Icon(Icons.search_rounded, color: context.onHeaderSoft, size: 20),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 40),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        filled: true,
        fillColor: context.onHeader.withValues(alpha: 0.14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall + 4),
          borderSide: BorderSide(color: context.onHeader.withValues(alpha: 0.18)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall + 4),
          borderSide: BorderSide(color: context.highlight, width: 1.8),
        ),
      ),
    );
  }
}
