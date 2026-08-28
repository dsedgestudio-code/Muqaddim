import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';
import 'router.dart';
import 'theme.dart';

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Watched, not passed in: the More screens flip this and the whole app has
    // to repaint. `main()` seeds it via `appPrefs` before `runApp`, so the
    // first frame is already the right palette.
    final themeMode = ref.watch(themeModeSettingProvider);

    return MaterialApp.router(
      title: 'Muqaddim',
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
