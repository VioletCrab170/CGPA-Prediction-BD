import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';
import 'home_shell.dart';
import 'theme.dart';
import 'edition.dart';

class CgpaApp extends ConsumerWidget {
  const CgpaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seed = ref.watch(selectedUniversityProvider.select((u) => u.color));
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    // Make sure the session listens for university changes from the start.
    ref.watch(sessionProvider.select((_) => 0));

    // MaterialApp sits above MediaQuery, so read the setting from the platform.
    final reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;

    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(seed, Brightness.light),
      darkTheme: buildTheme(seed, Brightness.dark),
      themeMode: mode,
      // University switch / dark mode cross-fade the whole theme.
      themeAnimationDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 300),
      themeAnimationCurve: Curves.easeOutCubic,
      home: const HomeShell(),
    );
  }
}
