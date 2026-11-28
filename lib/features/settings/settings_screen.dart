import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/components.dart';
import '../../widgets/top_bar.dart';
import '../predict/predict_screen.dart' show showUndoSnack;
import '../university/university_editor.dart';
import '../university/university_sheet.dart';
import '../../app/edition.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final uni = ref.watch(selectedUniversityProvider);
    final custom = ref.watch(customUniversitiesProvider);
    final t = Theme.of(context);
    final cs = t.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xl),
      children: [
        const TopBar(title: 'Settings'),
        const SectionHeader('Theme'),
        PillSegmented<ThemeMode>(
          options: const [
            (ThemeMode.system, 'System'),
            (ThemeMode.light, 'Light'),
            (ThemeMode.dark, 'Dark'),
          ],
          value: settings.themeMode,
          onChanged: ref.read(settingsProvider.notifier).setThemeMode,
        ),
        const SizedBox(height: Gap.s),
        InlineNote(
          'Colors follow ${uni.shortName}. Change university to change them.',
        ),
        const SizedBox(height: Gap.section),
        const SectionHeader('University'),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            leading: UniversityDot(university: uni, size: 36),
            title: Text(
              uni.name,
              style: t.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(uni.isCustom ? 'Custom' : uni.schemeLabel),
            trailing: TextButton(
              onPressed: () => showUniversitySheet(context),
              child: const Text('Change'),
            ),
          ),
        ),
        const SizedBox(height: Gap.section),
        SectionHeader(
          'Grading scale',
          trailing: uni.retakeRule == RetakeRule.replace
              ? 'Retake replaces'
              : 'Retake counts both',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final h in ['Grade', 'Min %', 'Point'])
                      Expanded(
                        child: Text(
                          h,
                          style: t.textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .6,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final g in uni.grades)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.letter,
                            style: t.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            g.minPercent == 0
                                ? '< ${_prevMin(uni, g)}'
                                : '${_n(g.minPercent)}+',
                            style: t.textTheme.bodyMedium,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            g.point.toStringAsFixed(2),
                            style: t.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => openUniversityEditor(context, base: uni),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(
                      uni.isCustom ? 'Edit this scale' : 'Fix this scale',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!uni.verified) ...[
          const SizedBox(height: Gap.s),
          const InlineNote(
            'Not yet confirmed with the registrar. "Fix this scale" saves your own copy on this phone.',
            warning: true,
          ),
        ],
        const SizedBox(height: Gap.section),
        SectionHeader('Custom universities', trailing: '${custom.length}'),
        if (custom.isEmpty)
          const InlineNote(
            'None yet. Add one from the university list if yours is missing or wrong.',
          )
        else
          Card(
            child: Column(
              children: [
                for (final c in custom)
                  ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
                    leading: UniversityDot(university: c),
                    title: Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text('${c.grades.length} grades'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit',
                          onPressed: () =>
                              openUniversityEditor(context, base: c),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: () =>
                              confirmDeleteUniversity(context, ref, c),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: Gap.section),
        const SectionHeader('About'),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, Gap.m),
          child: Row(
            children: [
              const AppLogo(size: 48),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kAppName,
                      style: t.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Version 1.0.0 · $kEditionLabel',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const InlineNote(
          'Grading data checked November 2026. Universities change their rules, so '
          'confirm important results with your registrar. Everything you enter stays on this phone.',
        ),
        const SizedBox(height: Gap.s),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: cs.error),
            onPressed: () => _confirmReset(context, ref),
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('Reset my CGPA data'),
          ),
        ),
      ],
    );
  }

  static Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset your CGPA data?'),
        content: const Text(
          'Clears credits, CGPA, courses and past semesters. Your university, '
          'custom universities and theme stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      ref.read(sessionProvider.notifier).resetAll();
      showUndoSnack(context, ref, 'Data reset');
    }
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static String _prevMin(University u, GradeBand g) {
    final i = u.grades.indexOf(g);
    return i > 0 ? _n(u.grades[i - 1].minPercent) : '0';
  }
}

Future<void> confirmDeleteUniversity(
  BuildContext context,
  WidgetRef ref,
  University u,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Delete ${u.shortName}?'),
      content: const Text(
        'This custom university will be removed from this phone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true) {
    ref.read(customUniversitiesProvider.notifier).delete(u.id);
  }
}
