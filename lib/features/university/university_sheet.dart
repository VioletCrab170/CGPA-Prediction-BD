import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/components.dart';
import 'university_editor.dart';

Future<void> showUniversitySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: .9, child: UniversitySheet()),
  );
}

class UniversitySheet extends ConsumerStatefulWidget {
  const UniversitySheet({super.key});

  @override
  ConsumerState<UniversitySheet> createState() => _UniversitySheetState();
}

class _UniversitySheetState extends ConsumerState<UniversitySheet> {
  String _query = '';

  bool _matches(University u) {
    final q = _query.trim().toLowerCase();
    return q.isEmpty ||
        u.name.toLowerCase().contains(q) ||
        u.shortName.toLowerCase().contains(q);
  }

  void _pick(University u) {
    ref.read(settingsProvider.notifier).selectUniversity(u.id);
    Navigator.pop(context);
  }

  void _edit(University u) {
    final nav = Navigator.of(context);
    nav.pop();
    openUniversityEditor(nav.context, base: u);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final selectedId = ref.watch(
      settingsProvider.select((s) => s.universityId),
    );
    final custom = ref
        .watch(customUniversitiesProvider)
        .where(_matches)
        .toList();
    final builtIn = ref
        .watch(catalogProvider)
        .universities
        .where(_matches)
        .toList();

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      child: Text(
        text.toUpperCase(),
        style: t.textTheme.labelSmall?.copyWith(
          color: t.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );

    Widget row(University u) => _UniversityRow(
      university: u,
      selected: u.id == selectedId,
      onTap: () => _pick(u),
      onEdit: () => _edit(u),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.l),
      child: Column(
        children: [
          TextField(
            autofocus: false,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search universities',
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(99),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(99),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(99),
                borderSide: BorderSide(
                  color: t.colorScheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: Gap.xs),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (custom.isNotEmpty) ...[
                  header('Your custom'),
                  ...custom.map(row),
                ],
                header('All universities'),
                if (builtIn.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'No match. Add it as a custom university below.',
                      style: t.textTheme.bodyMedium?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ...builtIn.map(row),
                const SizedBox(height: Gap.s),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: Gap.l),
            child: Padding(
              padding: const EdgeInsets.only(top: Gap.s),
              child: FilledButton.icon(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  openUniversityEditor(nav.context);
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add custom university'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UniversityRow extends StatelessWidget {
  const _UniversityRow({
    required this.university,
    required this.selected,
    required this.onTap,
    required this.onEdit,
  });

  final University university;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final u = university;
    final sub = u.isCustom
        ? 'Custom'
        : '${u.schemeLabel}${u.verified ? '' : ' · unverified'}';
    return Material(
      color: selected ? t.colorScheme.surfaceContainerHigh : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 2, 8),
          child: Row(
            children: [
              UniversityDot(university: u),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      sub,
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_rounded,
                  color: t.colorScheme.primary,
                  size: 20,
                ),
              IconButton(
                tooltip: u.isCustom ? 'Edit' : 'Make an editable copy',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
