# BUILD_00 — Foundation

Build this first. Everything else depends on it.
Acceptance criteria: `flutter pub get` succeeds, app launches to a blank screen, theme compiles with no errors.

---

## Step 1: pubspec.yaml

```yaml
name: muqaddim
description: Muqaddim — Islami Jamiyat Talaba Organisation App
publish_to: none
version: 1.0.0+1

environment:
  sdk: '>=3.3.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter

  # Backend
  supabase_flutter: ^2.3.0

  # State Management
  flutter_riverpod: ^2.5.1
  riverpod_annotation: ^2.3.5

  # Navigation
  go_router: ^13.2.0

  # Animations
  flutter_animate: ^4.5.0
  lottie: ^3.1.0

  # Charts
  fl_chart: ^0.68.0

  # SVG
  flutter_svg: ^2.0.10

  # Islamic Utilities
  flutter_qiblah: ^2.1.1
  hijri: ^2.0.1
  adhan: ^2.1.1

  # CSV Export
  csv: ^6.0.0
  path_provider: ^2.1.2
  share_plus: ^9.0.0

  # Offline / Local Storage
  hive: ^2.2.3
  hive_flutter: ^1.1.0
  connectivity_plus: ^5.0.0
  shared_preferences: ^2.2.2

  # Push Notifications
  firebase_core: ^2.27.0
  firebase_messaging: ^14.7.19

  # Utilities
  intl: ^0.19.0
  uuid: ^4.3.3
  webview_flutter: ^4.7.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0
  build_runner: ^2.4.9
  riverpod_generator: ^2.4.0
  hive_generator: ^2.0.1

flutter:
  uses-material-design: true
  assets:
    - assets/lottie/
    - assets/images/
    - assets/illustrations/
    - assets/content/
    - assets/rudad/
    - assets/audio/
  fonts:
    - family: Poppins
      fonts:
        - asset: assets/fonts/Poppins-Regular.ttf
        - asset: assets/fonts/Poppins-Medium.ttf
          weight: 500
        - asset: assets/fonts/Poppins-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Poppins-Bold.ttf
          weight: 700
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter-Regular.ttf
        - asset: assets/fonts/Inter-Medium.ttf
          weight: 500
        - asset: assets/fonts/Inter-SemiBold.ttf
          weight: 600
```

---

## Step 2: Folder Structure

Create this exact structure. Create empty placeholder files where noted.

```
lib/
├── main.dart
├── app/
│   ├── app.dart                          # Root widget, MaterialApp.router
│   ├── router.dart                       # GoRouter, role-based guards
│   └── theme.dart                        # Definitive design system
│
├── core/
│   ├── supabase_config.dart              # URL + anon key constants
│   ├── supabase_service.dart             # Supabase client singleton
│   ├── auth_service.dart                 # Login, logout, session
│   ├── csv_export_service.dart           # Generic CSV export + share
│   ├── cache_service.dart                # Hive read/write helpers
│   ├── offline_queue_service.dart        # Pending action queue + sync
│   ├── connectivity_service.dart         # Network status stream
│   └── session_service.dart             # Session check + logout warning
│
├── models/
│   ├── profile.dart
│   ├── org_member.dart                   # Unified member model (pocket + circle)
│   ├── circle.dart
│   ├── pocket.dart
│   ├── program.dart
│   ├── rudad_report.dart                 # Unified report/Rudad model
│   ├── donation.dart
│   ├── donation_type.dart
│   ├── expense.dart
│   ├── book.dart
│   ├── book_loan.dart
│   ├── announcement.dart
│   ├── task.dart
│   ├── achievement.dart
│   ├── member_engagement.dart            # Unified streak/engagement model
│   └── ceremonial_title.dart
│
├── providers/
│   ├── auth_provider.dart
│   ├── connectivity_provider.dart
│   ├── offline_queue_provider.dart
│   ├── circles_provider.dart
│   ├── bazm_provider.dart
│   ├── pockets_provider.dart
│   ├── members_provider.dart
│   ├── programs_provider.dart
│   ├── rudad_provider.dart               # Unified reports+Rudad provider
│   ├── finance_provider.dart
│   ├── donations_provider.dart
│   ├── donation_types_provider.dart
│   ├── books_provider.dart
│   ├── book_loans_provider.dart
│   ├── gamification_provider.dart
│   ├── tasks_provider.dart
│   ├── announcements_provider.dart
│   └── search_provider.dart
│
├── features/
│   ├── auth/
│   │   ├── login_screen.dart
│   │   └── onboarding/
│   │       ├── welcome_screen.dart
│   │       ├── register_name_screen.dart
│   │       ├── hadith_screen.dart
│   │       ├── register_account_screen.dart
│   │       ├── find_circle_screen.dart
│   │       └── announcement_screen.dart
│   │
│   ├── nazim/
│   │   ├── nazim_dashboard.dart
│   │   ├── nazim_circles_screen.dart
│   │   ├── circle_detail_screen.dart
│   │   ├── nazim_bazm_screen.dart
│   │   ├── pocket_detail_screen.dart
│   │   ├── nazim_members_screen.dart      # Roofka list only
│   │   ├── nazim_finance_screen.dart
│   │   ├── nazim_library_screen.dart
│   │   ├── role_assignment_screen.dart
│   │   ├── heatmap_screen.dart
│   │   └── add_nazim_screen.dart
│   │
│   ├── circle/
│   │   ├── circle_dashboard.dart
│   │   ├── circle_members_screen.dart
│   │   ├── circle_programs_screen.dart
│   │   ├── circle_program_form.dart
│   │   ├── circle_expense_form.dart
│   │   ├── circle_join_requests_screen.dart
│   │   └── circle_wall_screen.dart
│   │
│   ├── bazm/
│   │   ├── bazm_dashboard.dart
│   │   ├── bazm_pockets_screen.dart
│   │   ├── bazm_pocket_detail.dart
│   │   ├── bazm_members_screen.dart
│   │   ├── add_pocket_member_screen.dart
│   │   ├── bazm_expense_review.dart
│   │   └── bazm_rudad_screen.dart
│   │
│   ├── pocket/
│   │   ├── pocket_dashboard.dart
│   │   ├── pocket_members_screen.dart
│   │   ├── pocket_programs_screen.dart
│   │   ├── pocket_program_form.dart
│   │   ├── attendance_screen.dart
│   │   ├── pocket_expense_form.dart
│   │   ├── pocket_wall_screen.dart
│   │   └── pocket_rudad_screen.dart
│   │
│   ├── member/
│   │   ├── member_dashboard.dart
│   │   ├── member_profile_screen.dart
│   │   └── member_wall_screen.dart
│   │
│   ├── finance/
│   │   ├── finance_dashboard.dart
│   │   ├── donations_screen.dart
│   │   ├── donation_form_screen.dart
│   │   ├── donation_types_screen.dart
│   │   ├── expenses_screen.dart
│   │   └── finance_reports_screen.dart
│   │
│   ├── library/
│   │   ├── library_dashboard.dart
│   │   ├── books_screen.dart
│   │   ├── book_detail_screen.dart
│   │   ├── book_form_screen.dart         # Bottom sheet — add/edit book
│   │   └── loans_screen.dart
│   │
│   ├── rudad/
│   │   ├── rudad_list_screen.dart        # List of submitted Rudad
│   │   ├── rudad_canvas_screen.dart      # WebView HTML canvas
│   │   └── rudad_yearly_screen.dart
│   │
│   ├── utilities/
│   │   ├── utilities_screen.dart
│   │   ├── prayer_times_screen.dart
│   │   ├── qibla_screen.dart
│   │   └── islamic_date_screen.dart
│   │
│   └── waiting/
│       └── waiting_dashboard.dart        # Pending approval screen
│
└── widgets/
    ├── hero_card.dart
    ├── cockpit_grid.dart                 # 4/6-card grid layout
    ├── cockpit_card.dart                 # Individual cockpit card
    ├── stat_counter.dart                 # Count-up number animation
    ├── app_bottom_nav.dart               # Role-aware bottom nav
    ├── app_card.dart                     # Standard list card
    ├── section_header.dart
    ├── status_badge.dart
    ├── streak_badge.dart
    ├── milestone_badge.dart
    ├── achievement_banner.dart           # Slides in from top, 3s, slides out
    ├── achievement_overlay.dart          # Full-screen, radiating pattern
    ├── empty_state.dart                  # SVG illustration + text
    ├── error_state.dart                  # Network/Supabase error UI
    ├── shimmer_list.dart                 # Loading skeleton
    ├── loading_widget.dart               # Simple centred spinner (fallback only)
    ├── csv_export_button.dart
    ├── success_animation.dart            # Lottie checkmark overlay
    ├── primary_button.dart
    ├── announcement_banner.dart
    ├── task_card.dart
    ├── wall_post_card.dart
    ├── daily_hadith_card.dart
    ├── prayer_times_widget.dart
    ├── geometric_pattern_overlay.dart    # Reusable pattern widget
    ├── geometric_divider.dart
    └── quick_actions_row.dart

assets/
├── fonts/                   # Poppins + Inter (download manually)
├── lottie/
│   └── success_check.json   # Download from lottiefiles.com
├── images/
│   └── logo.png             # Jamiyat logo
├── illustrations/
│   ├── pattern_geo.svg
│   ├── pattern_hero.svg
│   ├── pattern_radiate.svg
│   ├── empty_members.svg
│   ├── empty_programs.svg
│   ├── empty_reports.svg
│   ├── empty_books.svg
│   ├── empty_loans.svg
│   ├── empty_donations.svg
│   ├── empty_wall.svg
│   └── empty_tasks.svg
├── audio/
│   └── adhan_short.mp3      # Provided by developer
├── content/
│   └── hadiths.json
└── rudad/
    ├── circle_template.html
    └── pocket_template.html

design_refs/                 # Visual reference images (not shipped in app)
├── design_ref_01.jpg through design_ref_11.jpg
```

---

## Step 3: theme.dart — DEFINITIVE COLOUR SYSTEM

This is the single source of truth for all colours. No other file defines colours.

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ═══════════════════════════════════════════
// LIGHT MODE COLOURS (default)
// ═══════════════════════════════════════════

// Backgrounds
const Color colorWhite        = Color(0xFFFFFFFF);   // screen backgrounds
const Color colorSurface      = Color(0xFFF4F7FB);   // subtle off-white for cards on white bg

// Primary palette (navy → ocean → cyan)
const Color colorNavy         = Color(0xFF03045E);   // headers, hero cards, primary text
const Color colorPrimary      = Color(0xFF0077B6);   // primary actions, active nav
const Color colorAccent       = Color(0xFF00B4D8);   // highlights, active states, buttons
const Color colorAccentLight  = Color(0xFF90E0EF);   // light cyan backgrounds, tints
const Color colorSkyLight     = Color(0xFFCAF0F8);   // near-white cyan, card fills

// Semantic
const Color colorRed          = Color(0xFFAF1C1E);   // alerts, destructive, overdue, outflow
const Color colorPositive     = Color(0xFF00B4D8);   // positive balance (same as accent)

// Text
const Color colorTextPrimary  = Color(0xFF03045E);   // navy — all primary text
const Color colorTextSecondary = Color(0xFF6B7B8D);  // grey — captions, secondary info

// Borders + Dividers
const Color colorBorder       = Color(0xFFE2E8F0);
const Color colorDivider      = Color(0xFFF0F4F8);

// Finance
const Color colorInflow       = Color(0xFF0077B6);   // blue — inflow/saved
const Color colorOutflow      = Color(0xFFAF1C1E);   // red — outflow/spent

// ═══════════════════════════════════════════
// DARK MODE COLOURS
// ═══════════════════════════════════════════

const Color colorDarkBg         = Color(0xFF020C47);
const Color colorDarkSurface    = Color(0xFF011F65);
const Color colorDarkCard       = Color(0xFF03045E);
const Color colorDarkCardElev   = Color(0xFF0D2B7A);
const Color colorDarkText       = Color(0xFFFFFFFF);
const Color colorDarkTextSec    = Color(0xFF90E0EF);
// colorPrimary, colorAccent, colorRed — unchanged in dark mode

// ═══════════════════════════════════════════
// TEXT STYLES
// ═══════════════════════════════════════════

class AppTextStyles {
  // Display — Poppins, large headings
  static const displayLarge = TextStyle(
    fontFamily: 'Poppins', fontSize: 28, fontWeight: FontWeight.w700,
    color: colorTextPrimary, letterSpacing: -0.5,
  );
  static const displayMedium = TextStyle(
    fontFamily: 'Poppins', fontSize: 22, fontWeight: FontWeight.w600,
    color: colorTextPrimary, letterSpacing: -0.3,
  );

  // Headlines — Poppins, section titles
  static const headlineLarge = TextStyle(
    fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w600,
    color: colorTextPrimary,
  );
  static const headlineMedium = TextStyle(
    fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w600,
    color: colorTextPrimary,
  );

  // Body — Inter, general content
  static const bodyLarge = TextStyle(
    fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w400,
    color: colorTextPrimary,
  );
  static const bodyMedium = TextStyle(
    fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w400,
    color: colorTextSecondary,
  );

  // Labels — Inter, chips, badges, small UI
  static const labelLarge = TextStyle(
    fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600,
    color: colorTextPrimary,
  );
  static const labelSmall = TextStyle(
    fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w500,
    color: colorTextSecondary, letterSpacing: 0.3,
  );

  // Numbers — Poppins, stats on hero cards (always white)
  static const numberLarge = TextStyle(
    fontFamily: 'Poppins', fontSize: 32, fontWeight: FontWeight.w700,
    color: colorWhite, letterSpacing: -1.0,
  );
  static const numberMedium = TextStyle(
    fontFamily: 'Poppins', fontSize: 20, fontWeight: FontWeight.w600,
    color: colorWhite,
  );

  // Hero card — always white
  static const heroGreeting = TextStyle(
    fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w400,
    color: colorWhite,
  );
  static const heroName = TextStyle(
    fontFamily: 'Poppins', fontSize: 22, fontWeight: FontWeight.w700,
    color: colorWhite,
  );
}

// ═══════════════════════════════════════════
// SPACING CONSTANTS
// ═══════════════════════════════════════════

const double spaceMicro    = 4.0;
const double spaceSmall    = 8.0;
const double spaceMedium   = 12.0;
const double spaceStandard = 16.0;
const double spaceScreen   = 20.0;   // horizontal padding on all screens
const double spaceLarge    = 24.0;
const double spaceXL       = 32.0;

// ═══════════════════════════════════════════
// LIGHT THEME
// ═══════════════════════════════════════════

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: colorSurface,
    colorScheme: const ColorScheme.light(
      primary: colorPrimary,
      secondary: colorAccent,
      error: colorRed,
      surface: colorWhite,
      onPrimary: colorWhite,
      onSecondary: colorWhite,
      onSurface: colorTextPrimary,
    ),
    fontFamily: 'Inter',
    appBarTheme: const AppBarTheme(
      backgroundColor: colorWhite,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppTextStyles.headlineMedium,
      iconTheme: IconThemeData(color: colorTextPrimary),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      shape: Border(bottom: BorderSide(color: colorBorder, width: 1)),
    ),
    cardTheme: CardTheme(
      color: colorWhite,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: colorBorder, width: 1),
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: colorWhite,
      selectedItemColor: colorPrimary,
      unselectedItemColor: colorTextSecondary,
      showUnselectedLabels: true,
      elevation: 16,
      type: BottomNavigationBarType.fixed,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: colorBorder, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: colorBorder, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: colorAccent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: colorRed, width: 1.5),
      ),
      labelStyle: AppTextStyles.bodyMedium,
      hintStyle: AppTextStyles.bodyMedium,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colorPrimary,
        foregroundColor: colorWhite,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: AppTextStyles.labelLarge,
        elevation: 0,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colorSurface,
      selectedColor: colorAccentLight,
      labelStyle: AppTextStyles.labelSmall,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      side: const BorderSide(color: colorBorder),
    ),
  );
}

// ═══════════════════════════════════════════
// DARK THEME
// ═══════════════════════════════════════════

ThemeData buildDarkTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: colorDarkBg,
    colorScheme: const ColorScheme.dark(
      primary: colorPrimary,
      secondary: colorAccent,
      error: colorRed,
      surface: colorDarkSurface,
      onPrimary: colorWhite,
      onSurface: colorDarkText,
    ),
    fontFamily: 'Inter',
    appBarTheme: AppBarTheme(
      backgroundColor: colorDarkSurface,
      elevation: 0,
      titleTextStyle: AppTextStyles.headlineMedium.copyWith(color: colorDarkText),
      iconTheme: const IconThemeData(color: colorDarkText),
      shape: const Border(bottom: BorderSide(color: colorDarkCard, width: 1)),
    ),
    cardTheme: CardTheme(
      color: colorDarkCard,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: colorDarkSurface,
      selectedItemColor: colorAccent,
      unselectedItemColor: colorDarkTextSec,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorDarkCard,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: colorDarkCardElev, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: colorAccent, width: 2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colorPrimary,
        foregroundColor: colorWhite,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
    ),
  );
}
```

---

## Step 4: main.dart

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/supabase_config.dart';
import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Firebase (push notifications)
  await Firebase.initializeApp();

  // 2. Supabase
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);

  // 3. Hive — ALL boxes open before runApp, no lazy opening
  await Hive.initFlutter();
  await Future.wait([
    Hive.openBox('members'),
    Hive.openBox('programs'),
    Hive.openBox('wall'),
    Hive.openBox('pending'),       // offline action queue
    Hive.openBox('user'),          // current user cache
    Hive.openBox('engagement'),    // streak + achievement cache
    Hive.openBox('drafts'),        // form drafts
    Hive.openBox('settings'),      // dark mode + preferences
  ]);

  // 4. Check session
  final session = Supabase.instance.client.auth.currentSession;

  // 5. Dark mode preference
  final prefs = await SharedPreferences.getInstance();
  final isDarkMode = prefs.getBool('dark_mode') ?? false;

  runApp(
    ProviderScope(
      child: App(
        isLoggedIn: session != null,
        isDarkMode: isDarkMode,
      ),
    ),
  );
}

final supabase = Supabase.instance.client;
```

---

## Step 5: app/app.dart

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'router.dart';
import 'theme.dart';

class App extends ConsumerWidget {
  final bool isLoggedIn;
  final bool isDarkMode;

  const App({required this.isLoggedIn, required this.isDarkMode, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // isDarkMode will be managed via a Riverpod provider after init
    return MaterialApp.router(
      title: 'Muqaddim',
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
```

---

## Step 6: core/supabase_config.dart

```dart
const String supabaseUrl     = 'YOUR_SUPABASE_PROJECT_URL';
const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
```

---

## Acceptance Criteria

- [ ] `flutter pub get` succeeds with no version conflicts
- [ ] All asset directories exist (even if empty)
- [ ] `flutter run` launches without crash
- [ ] `theme.dart` compiles — all colour constants accessible
- [ ] No hardcoded colour hex values exist anywhere except `theme.dart`
- [ ] Dark mode toggle works if you temporarily set `isDarkMode: true` in main.dart
