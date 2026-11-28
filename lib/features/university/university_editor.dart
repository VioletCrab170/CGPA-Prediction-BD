import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ads/ad_service.dart';
import '../../app/theme.dart';
import '../../core/university_validator.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/components.dart';
import '../settings/settings_screen.dart' show confirmDeleteUniversity;

/// Opens the editor. With [base] = a custom university, it edits it.
/// With [base] = a built-in university, it makes an editable copy.
/// With no [base], it starts a new university.
Future<void> openUniversityEditor(
  BuildContext context, {
  University? base,
}) async {
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => UniversityEditorScreen(base: base),
    ),
  );
  if (saved == true) AdService.maybeShowInterstitial();
}

const _swatches = [
  Color(0xFFF68B1F),
  Color(0xFFE53935),
  Color(0xFFD81B60),
  Color(0xFF8E24AA),
  Color(0xFF5E35B1),
  Color(0xFF253494),
  Color(0xFF1E88E5),
  Color(0xFF00838F),
  Color(0xFF00897B),
  Color(0xFF2E7D32),
  Color(0xFF7CB342),
  Color(0xFF6D4C41),
];

class _Row {
  _Row(GradeBand g)
    : letter = TextEditingController(text: g.letter),
      min = TextEditingController(text: _n(g.minPercent)),
      point = TextEditingController(text: _n(g.point));

  final TextEditingController letter, min, point;

  GradeRowInput toInput() => GradeRowInput(
    letter.text,
    double.tryParse(min.text),
    double.tryParse(point.text),
  );

  void dispose() {
    letter.dispose();
    min.dispose();
    point.dispose();
  }

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
}

class UniversityEditorScreen extends ConsumerStatefulWidget {
  const UniversityEditorScreen({super.key, this.base});

  final University? base;

  @override
  ConsumerState<UniversityEditorScreen> createState() => _EditorState();
}

class _EditorState extends ConsumerState<UniversityEditorScreen> {
  late final bool _editingCustom = widget.base?.isCustom ?? false;
  late final TextEditingController _name;
  late final TextEditingController _short;
  late final TextEditingController _hex;
  late Color _color;
  late RetakeRule _rule;
  String _template = 'ugc';
  List<_Row> _rows = [];
  List<String> _errors = [];

  @override
  void initState() {
    super.initState();
    final b = widget.base;
    _name = TextEditingController(text: b?.name ?? '');
    _short = TextEditingController(text: b?.shortName ?? '');
    _color = b?.color ?? const Color(0xFF00897B);
    _hex = TextEditingController(text: colorToHex(_color));
    _rule = b?.retakeRule ?? RetakeRule.replace;
    _rows = (b?.grades ?? _templateGrades('ugc')).map(_Row.new).toList();
    _initial = _signature();
  }

  late final String _initial;

  /// Everything the user can change, as one comparable string.
  String _signature() => [
    _name.text,
    _short.text,
    _hex.text.toUpperCase(),
    _rule.name,
    for (final r in _rows) '${r.letter.text}|${r.min.text}|${r.point.text}',
  ].join('\n');

  Future<void> _close() async {
    if (_signature() == _initial) {
      Navigator.pop(context, false);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text("What you've entered here won't be saved."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context, false);
  }

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    _hex.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  List<GradeBand> _templateGrades(String key) {
    if (key == 'blank') {
      return const [GradeBand('A', 80, 4), GradeBand('F', 0, 0)];
    }
    return ref.read(catalogProvider).schemes[key]!;
  }

  void _applyTemplate(String key) {
    setState(() {
      for (final r in _rows) {
        r.dispose();
      }
      _template = key;
      _rows = _templateGrades(key).map(_Row.new).toList();
      _errors = [];
    });
  }

  void _addRow() {
    setState(() {
      final insertAt = _rows.isEmpty ? 0 : _rows.length - 1;
      _rows.insert(insertAt, _Row(const GradeBand('', 0, 0))..min.text = '');
    });
  }

  void _save() {
    final inputs = _rows.map((r) => r.toInput()).toList();
    final errors = validateUniversity(
      name: _name.text,
      shortName: _short.text,
      hex: _hex.text,
      rows: inputs,
    );
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      setState(() => _errors = errors);
      return;
    }
    final b = widget.base;
    final u = University(
      id: _editingCustom
          ? b!.id
          : 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: _name.text.trim(),
      shortName: _short.text.trim(),
      color: colorFromHex(_hex.text)!,
      grades: [
        for (final i in inputs)
          GradeBand(i.letter.trim(), i.minPercent!, i.point!),
      ],
      retakeRule: _rule,
      isCustom: true,
      verified: true,
      basedOn: _editingCustom ? b!.basedOn : b?.id,
    );
    ref.read(customUniversitiesProvider.notifier).upsert(u);
    ref.read(settingsProvider.notifier).selectUniversity(u.id);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final title = _editingCustom
        ? 'Edit university'
        : widget.base != null
        ? 'Copy of ${widget.base!.shortName}'
        : 'New university';

    // Preview the chosen color live in this screen.
    return Theme(
      data: buildTheme(_color, t.brightness),
      child: Builder(
        builder: (context) {
          final t = Theme.of(context);
          // Back gesture / button asks before throwing away edits.
          return PopScope<bool>(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _close();
            },
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  title,
                  style: t.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: t.colorScheme.surface,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                leading: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _close,
                ),
              ),
              body: ListView(
                key: const Key('editor-list'),
                padding: const EdgeInsets.fromLTRB(
                  Gap.l,
                  Gap.s,
                  Gap.l,
                  Gap.xxl,
                ),
                children: [
                  if (widget.base != null && !_editingCustom) ...[
                    InlineNote(
                      'Saves your own copy of ${widget.base!.shortName} on this phone. '
                      'The original stays in the list.',
                    ),
                    const SizedBox(height: Gap.l),
                  ],
                  LabeledField(
                    label: 'Full name',
                    controller: _name,
                    hint: 'e.g. Green University of Bangladesh',
                    textCapitalization: TextCapitalization.words,
                    dense: true,
                  ),
                  const SizedBox(height: Gap.l),
                  LabeledField(
                    label: 'Short name',
                    controller: _short,
                    hint: 'e.g. GUB',
                    maxLength: 8,
                    textCapitalization: TextCapitalization.characters,
                    dense: true,
                  ),
                  const SizedBox(height: Gap.section),
                  const SectionHeader('Theme color'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final c in _swatches)
                        Semantics(
                          button: true,
                          selected: c.toARGB32() == _color.toARGB32(),
                          label: colorToHex(c),
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _color = c;
                              _hex.text = colorToHex(c);
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: c.toARGB32() == _color.toARGB32()
                                      ? t.colorScheme.onSurface
                                      : Colors.transparent,
                                  width: 2.5,
                                  strokeAlign: BorderSide.strokeAlignOutside,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.m),
                  LabeledField(
                    label: 'Or hex code',
                    controller: _hex,
                    hint: '#F68B1F',
                    maxLength: 7,
                    dense: true,
                    onChanged: (v) {
                      final c = colorFromHex(v);
                      if (c != null) setState(() => _color = c);
                    },
                  ),
                  if (widget.base == null) ...[
                    const SizedBox(height: Gap.section),
                    const SectionHeader('Start from'),
                    PillSegmented<String>(
                      options: const [
                        ('ugc', 'UGC'),
                        ('na', 'US-style 4.0'),
                        ('blank', 'Blank'),
                      ],
                      value: _template,
                      onChanged: _applyTemplate,
                    ),
                  ],
                  const SizedBox(height: Gap.section),
                  const SectionHeader('Retake rule'),
                  PillSegmented<RetakeRule>(
                    options: const [
                      (RetakeRule.replace, 'Replace old grade'),
                      (RetakeRule.countBoth, 'Count both'),
                    ],
                    value: _rule,
                    onChanged: (v) => setState(() => _rule = v),
                  ),
                  const SizedBox(height: Gap.section),
                  SectionHeader('Grades', trailing: '${_rows.length} rows'),
                  _GradeHeader(),
                  for (var i = 0; i < _rows.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _GradeRowEditor(
                        key: ObjectKey(_rows[i]),
                        row: _rows[i],
                        index: i,
                        onRemove: _rows.length <= 2
                            ? null
                            : () => setState(() => _rows.removeAt(i).dispose()),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _addRow,
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Add grade'),
                    ),
                  ),
                  const InlineNote(
                    'List grades from highest to lowest. The last row is the failing grade with minimum 0.',
                  ),
                  const SizedBox(height: Gap.xl),
                  if (_errors.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.errorContainer,
                        borderRadius: BorderRadius.circular(AppRadius.field),
                      ),
                      child: Text(
                        _errors.take(4).join('\n'),
                        style: t.textTheme.bodyMedium?.copyWith(
                          color: cs.onErrorContainer,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: Gap.m),
                  ],
                  PressScale(
                    child: FilledButton(
                      onPressed: _save,
                      child: const Text('Save to this phone'),
                    ),
                  ),
                  if (_editingCustom) ...[
                    const SizedBox(height: Gap.s),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: cs.error),
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        await confirmDeleteUniversity(
                          context,
                          ref,
                          widget.base!,
                        );
                        final stillThere = ref
                            .read(customUniversitiesProvider)
                            .any((u) => u.id == widget.base!.id);
                        if (!stillThere) nav.pop(false);
                      },
                      child: const Text('Delete this university'),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GradeHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final style = t.textTheme.labelSmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
      letterSpacing: .6,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 6),
      child: Row(
        children: [
          Expanded(child: Text('LETTER', style: style)),
          const SizedBox(width: 6),
          Expanded(child: Text('MIN %', style: style)),
          const SizedBox(width: 6),
          Expanded(child: Text('POINT', style: style)),
          const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _GradeRowEditor extends StatelessWidget {
  const _GradeRowEditor({
    super.key,
    required this.row,
    required this.index,
    this.onRemove,
  });

  final _Row row;
  final int index;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final style = t.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600);
    InputDecoration dec() => const InputDecoration(
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    );
    const num = decimalInput;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: row.letter,
            style: style,
            decoration: dec(),
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [LengthLimitingTextInputFormatter(3)],
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: row.min,
            style: style,
            decoration: dec(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: num,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: row.point,
            style: style,
            decoration: dec(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: num,
          ),
        ),
        SizedBox(
          width: 40,
          child: IconButton(
            tooltip: 'Remove row ${index + 1}',
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ),
      ],
    );
  }
}
