import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../widgets/components.dart';

class CourseCard extends StatefulWidget {
  const CourseCard({
    super.key,
    required this.course,
    required this.university,
    required this.onChanged,
    required this.onRemove,
  });

  final Course course;
  final University university;
  final ValueChanged<Course> onChanged;
  final VoidCallback onRemove;

  @override
  State<CourseCard> createState() => _CourseCardState();
}

class _CourseCardState extends State<CourseCard> {
  late final TextEditingController _name = TextEditingController(
    text: widget.course.name,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Asks for the expected marks and picks the matching grade on this scale.
  Future<void> _gradeFromMarks() async {
    final ctrl = TextEditingController();
    final uni = widget.university;
    final percent = await showDialog<double>(
      context: context,
      builder: (ctx) {
        void submit() {
          final v = double.tryParse(ctrl.text);
          if (v != null && v <= 100) Navigator.pop(ctx, v);
        }

        return AlertDialog(
          title: const Text('Grade from marks'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField(
                label: 'Expected marks (%)',
                controller: ctrl,
                hint: 'e.g. 84',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: decimalInput,
              ),
              const SizedBox(height: 8),
              Text(
                'Uses ${uni.shortName}\'s scale.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(onPressed: submit, child: const Text('Set grade')),
          ],
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => ctrl.dispose());
    if (percent == null || !mounted) return;
    final g = uni.gradeForPercent(percent);
    widget.onChanged(widget.course.copyWith(grade: g.letter));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${percent.toStringAsFixed(percent % 1 == 0 ? 0 : 1)}% is ${g.letter} '
            '(${g.point.toStringAsFixed(2)}) at ${uni.shortName}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = widget.course;
    final grades = widget.university.grades;
    final retakeReplaces = widget.university.retakeRule == RetakeRule.replace;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    style: t.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      filled: false,
                      hintText: 'Course name',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                    onChanged: (v) => widget.onChanged(c.copyWith(name: v)),
                  ),
                ),
                CreditStepper(
                  value: c.credits,
                  onChanged: (v) => widget.onChanged(c.copyWith(credits: v)),
                ),
                IconButton(
                  tooltip: 'Remove course',
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onRemove,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GradeChips(
                grades: grades,
                selected: c.grade,
                onSelected: (g) => widget.onChanged(c.copyWith(grade: g)),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _RetakeToggle(
                  value: c.isRetake,
                  onChanged: (v) => widget.onChanged(c.copyWith(isRetake: v)),
                ),
                // The "was" grades slide open from the switch and fade.
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Motion.of(context, Motion.medium),
                    switchInCurve: Motion.curve,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SizeTransition(
                        sizeFactor: a,
                        axis: Axis.horizontal,
                        alignment: Alignment.centerLeft,
                        child: child,
                      ),
                    ),
                    child: c.isRetake && retakeReplaces
                        ? Row(
                            key: const ValueKey('was'),
                            children: [
                              const SizedBox(width: 6),
                              Text(
                                'was',
                                style: t.textTheme.labelMedium?.copyWith(
                                  color: t.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: GradeChips(
                                  compact: true,
                                  grades: grades,
                                  selected: c.oldGrade,
                                  onSelected: (g) =>
                                      widget.onChanged(c.copyWith(oldGrade: g)),
                                ),
                              ),
                            ],
                          )
                        : const SizedBox(key: ValueKey('none'), height: 30),
                  ),
                ),
                IconButton(
                  tooltip: 'Grade from marks',
                  visualDensity: VisualDensity.compact,
                  onPressed: _gradeFromMarks,
                  icon: const Icon(Icons.percent_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RetakeToggle extends StatelessWidget {
  const _RetakeToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 28,
              child: FittedBox(
                child: Switch(
                  value: value,
                  onChanged: onChanged,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              'Retake',
              style: t.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: value
                    ? t.colorScheme.onSurface
                    : t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
