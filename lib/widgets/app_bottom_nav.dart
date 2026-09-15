import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';
import '../models/profile.dart';

/// Navigation tab configuration data.
class TabConfig {
  final IconData icon;
  final String label;

  /// Draw a thin circle around the icon.
  ///
  /// ⚠️ ONE TAB USES THIS, AND IT IS THE OWNER'S CALL. "More" is three loose
  /// dots, which on its own reads as an unfinished glyph beside five drawn
  /// icons — his words were that it looked shitty rather than bespoke. A ring
  /// turns the dots into a mark: it gives them an edge to sit inside, so they
  /// scan as one deliberate symbol rather than as punctuation.
  ///
  /// ⚠️ A FLAG, NOT A CHECK ON THE ICON CONSTANT. Keying this off
  /// `icon == Icons.more_horiz_rounded` would silently ring anything that ever
  /// reused that glyph, and silently stop the day the glyph changed.
  final bool ringed;

  const TabConfig({
    required this.icon,
    required this.label,
    this.ringed = false,
  });
}

/// Modern floating capsule bottom navigation bar.
///
/// Elevated, frosted surface with active cyan highlight glow, clean icons,
/// and role-aware tab configurations.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Profile profile;

  /// Tab index → unread count. Only non-zero entries draw a badge.
  final Map<int, int> badges;

  const AppBottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.profile,
    this.badges = const {},
    super.key,
  });

  static List<TabConfig> itemsFor(Profile profile) {
    // ⚠️ BEFORE THE ILAQA CHECK, AND THE ORDER IS THE POINT. A region head
    // standing in a vacant seat IS that halqa's Nazim — `isNazim` is true for
    // him — and he should get the Nazim's nav, because that is the application
    // he is using while he holds the seat. Reversed, he would be given the
    // region's tabs over a halqa he is supposed to be running.
    if (profile.isNazim) return _nazimTabs;
    if (profile.isIlaqaHead) return _ilaqaTabs;
    if (profile.isCircleIncharge) return _circleIcTabs;
    if (profile.isBazmIncharge) return _bazmIcTabs;
    if (profile.isPocketIncharge) return _pocketIcTabs;
    if (profile.isFinanceRoofka) return _financeTabs;
    if (profile.isLibraryRoofka) return _libraryTabs;
    return _memberTabs;
  }

  static const _nazimTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    TabConfig(icon: Icons.groups_rounded, label: 'Circles'),
    // Was Bazm (location_city_rounded), the org-wide list of pockets. Owner
    // instruction: Circle is the only org-structure tab now — pockets are one
    // drill-down inside a circle (see CircleDetailScreen's pocket cards), and
    // this slot carries the shared leaderboard instead. The pocket list and
    // its "Add Pocket" action did not disappear — see NazimMoreScreen's
    // "Pockets" tile, which now owns that route.
    TabConfig(icon: Icons.leaderboard_rounded, label: 'Leaderboard'),
    TabConfig(icon: Icons.people_alt_rounded, label: 'Members'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  /// The region, one rung above the Nazim and the same shape.
  ///
  /// Halqas where he has Circles, Nazims where he has Members — the tier
  /// changes, the frame does not. Programmes and finance are absent because
  /// the ilaqa tier has no server for them yet; see [IlaqaDashboard].
  static const _ilaqaTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    TabConfig(icon: Icons.account_tree_rounded, label: 'Halqas'),
    TabConfig(icon: Icons.leaderboard_rounded, label: 'Leaderboard'),
    TabConfig(icon: Icons.people_alt_rounded, label: 'Nazims'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  static const _circleIcTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    TabConfig(icon: Icons.people_alt_rounded, label: 'Members'),
    TabConfig(icon: Icons.event_note_rounded, label: 'Programs'),
    TabConfig(icon: Icons.description_rounded, label: 'Rudad'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  static const _bazmIcTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    TabConfig(icon: Icons.account_tree_rounded, label: 'Pockets'),
    TabConfig(icon: Icons.receipt_long_rounded, label: 'Expenses'),
    TabConfig(icon: Icons.description_rounded, label: 'Rudad'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  static const _pocketIcTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    TabConfig(icon: Icons.people_alt_rounded, label: 'Members'),
    TabConfig(icon: Icons.event_note_rounded, label: 'Programs'),
    TabConfig(icon: Icons.description_rounded, label: 'Rudad'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  static const _financeTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    TabConfig(icon: Icons.volunteer_activism_rounded, label: 'Collection'),
    TabConfig(icon: Icons.receipt_rounded, label: 'Expenses'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  static const _libraryTabs = [
    TabConfig(icon: Icons.dashboard_rounded, label: 'Home'),
    TabConfig(icon: Icons.menu_book_rounded, label: 'Books'),
    TabConfig(icon: Icons.swap_horiz_rounded, label: 'Loans'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  static const _memberTabs = [
    TabConfig(icon: Icons.home_rounded, label: 'Home'),
    // Was Honours (workspace_premium_rounded) pointed at `/honours`. The
    // ladder screen is what this tab is for now — Honours still exists at
    // its own route and is one tap away from the leaderboard's app bar, plus
    // `SharedMoreTiles`, so nothing that worked before became unreachable.
    TabConfig(icon: Icons.leaderboard_rounded, label: 'Leaderboard'),
    TabConfig(icon: Icons.forum_rounded, label: 'Wall'),
    TabConfig(icon: Icons.more_horiz_rounded, label: 'More', ringed: true),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = itemsFor(profile);
    final selectedIdx = currentIndex.clamp(0, tabs.length - 1);

    // A floating capsule, not a docked bar. The page scrolls UNDER it, which is
    // what keeps the gradient header and the content feeling continuous — a
    // docked bar cuts the screen in two and costs 80pt of a phone forever.
    // Scroll views pad past it with `navCapsuleHeight`.
    return SafeArea(
      top: false,
      child: Container(
        height: navCapsuleHeight,
        // Tighter than it was. On a 320dp phone every pixel the capsule spends
        // on its own margins comes out of the selected tab's label, and that
        // label was overflowing by up to 117px. See _NavItem.
        margin:
            const EdgeInsets.fromLTRB(spaceMedium, 0, spaceMedium, spaceMedium),
        padding: const EdgeInsets.symmetric(horizontal: spaceSmall - 2),
        decoration: BoxDecoration(
          color: context.cardSurface,
          borderRadius: BorderRadius.circular(radiusPill),
          boxShadow: context.shadowFloat,
          border: Border.all(
            color: context.hairline,
          ),
        ),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              _NavItem(
                config: tabs[i],
                isSelected: i == selectedIdx,
                badgeCount: badges[i] ?? 0,
                onTap: () {
                  AppFeedback.tap();
                  onTap(i);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final TabConfig config;
  final bool isSelected;
  final int badgeCount;
  final VoidCallback onTap;

  const _NavItem({
    required this.config,
    required this.isSelected,
    required this.badgeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final active = context.accent;
    final inactive = context.textMuted;

    // ⚠️ THIS IS WHERE THE NAV USED TO OVERFLOW — by 52 to 117 pixels, on
    // every tab, at every phone width, always. `test/widgets/bottom_nav_test`
    // reproduces it.
    //
    // Every item was `Expanded`, so all five got an equal fifth of the capsule
    // — about 65pt. The selected one then tried to lay out an icon (22) plus a
    // gap (8) plus a label ("Dashboard" ≈ 68) plus 24 of padding inside it.
    // Nothing clipped it, so it painted straight over its neighbour and Flutter
    // drew the yellow-and-black stripes.
    //
    // Two changes fix it, and the second is the one that makes it *stay* fixed:
    //
    // 1. Unselected tabs are now a FIXED 44pt — the accessible minimum touch
    //    target and nothing more, since they show only an icon. The selected
    //    tab takes every remaining pixel via `Expanded`, so the label gets the
    //    whole rest of the bar instead of one fifth of it.
    // 2. The label is `Flexible` with `TextOverflow.ellipsis`. Even if a future
    //    tab is called something long, or the capsule is squeezed, the text
    //    truncates instead of overflowing. Layout that cannot overflow beats
    //    layout that happens to fit.
    if (!isSelected) {
      return SizedBox(
        width: 44,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radiusPill),
          child: Center(child: _icon(context, active, inactive, isDark)),
        ),
      );
    }

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusPill),
        child: AnimatedContainer(
          duration: motionBase,
          curve: curveEmphasized,
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: active.withValues(alpha: isDark ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(radiusPill),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _icon(context, active, inactive, isDark),
              // Flexible + ellipsis is the guarantee: this text can never push
              // the row wider than the space it was given, whatever the label
              // says or how narrow the phone is.
              if (_showLabel(context))
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: spaceSmall - 2),
                    child: Text(
                      config.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: active,
                        // w600, not w700: no Inter-Bold ships with this app, so
                        // w700 silently resolved to SemiBold anyway. Asking for
                        // a weight that does not exist just hides the intent.
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The label is dropped entirely at large text sizes.
  ///
  /// Someone running the OS at 1.5× text has told us they need bigger type, and
  /// the honest response in a fixed-height capsule is to show fewer things at
  /// the size they asked for — not to shrink the label back down, and not to
  /// ellipsise it into `Dashb…`, which communicates nothing. The icon and the
  /// selected pill still say which tab is active.
  bool _showLabel(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(13) <= 13 * 1.35;

  /// The icon, with its unread badge.
  Widget _icon(BuildContext context, Color active, Color inactive, bool isDark) =>
      Stack(
        clipBehavior: Clip.none,
        children: [
          // ⚠️ THE RING TAKES THE ICON'S OWN COLOUR, at a fraction of it. A
          // fixed grey would go muddy on the selected tab's tinted pill and
          // near-invisible on the dark ground; derived from the colour already
          // chosen above, it follows both for free.
          if (config.ringed)
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: (isSelected ? active : inactive)
                      .withValues(alpha: isSelected ? 0.55 : 0.40),
                  width: 1.2,
                ),
              ),
              // Smaller inside the ring than the bare icons are, so the RING
              // is what matches their 22pt weight rather than the ring plus
              // dots coming out bigger than every tab beside it.
              child: Icon(
                config.icon,
                color: isSelected ? active : inactive,
                size: 15,
              ),
            )
          else
            Icon(
              config.icon,
              color: isSelected ? active : inactive,
              size: 22,
            ),
          if (badgeCount > 0)
            Positioned(
              top: -4,
              right: -6,
              child: Container(
                padding: const EdgeInsets.all(3.5),
                decoration: BoxDecoration(
                  color: colorRed,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.cardSurface,
                    width: 1.5,
                  ),
                ),
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                child: Center(
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    style: AppTextStyles.labelSmall.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: context.onHeader,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}
