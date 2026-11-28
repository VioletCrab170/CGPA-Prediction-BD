import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/university/university_sheet.dart';
import '../state/providers.dart';
import 'components.dart';

/// Screen header: either a title or the university pill, plus the theme toggle.
class TopBar extends StatelessWidget {
  const TopBar({super.key, this.title});

  /// When null, the university pill is shown instead.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: title == null
                  ? const UniversityPill()
                  : Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        title!,
                        style: t.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
            ),
          ),
          const ThemeToggleButton(),
        ],
      ),
    );
  }
}

class UniversityPill extends ConsumerWidget {
  const UniversityPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uni = ref.watch(selectedUniversityProvider);
    final t = Theme.of(context);
    return Material(
      key: const Key('university-pill'),
      color: t.colorScheme.surfaceContainerHigh,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => showUniversitySheet(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              UniversityDot(university: uni, size: 26),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  uni.shortName,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: t.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ThemeToggleButton extends ConsumerWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      onPressed: () => ref
          .read(settingsProvider.notifier)
          .setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (c, a) => RotationTransition(
          turns: Tween(begin: .75, end: 1.0).animate(a),
          child: FadeTransition(opacity: a, child: c),
        ),
        child: Icon(
          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          key: ValueKey(isDark),
        ),
      ),
    );
  }
}
