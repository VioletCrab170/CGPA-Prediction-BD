import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/cgpa_engine.dart';
import '../../state/providers.dart';
import '../../widgets/components.dart';
import '../../widgets/top_bar.dart';
import '../predict/predict_screen.dart' show fmtNum, showUndoSnack;

class TargetScreen extends ConsumerStatefulWidget {
  const TargetScreen({super.key});

  @override
  ConsumerState<TargetScreen> createState() => _TargetScreenState();
}

class _TargetScreenState extends ConsumerState<TargetScreen> {
  late final TextEditingController _goal;
  late final TextEditingController _remaining;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    _goal = TextEditingController(text: s.targetCgpa.toStringAsFixed(2));
    _remaining = TextEditingController(text: fmtNum(s.remainingCredits));
  }

  @override
  void dispose() {
    _goal.dispose();
    _remaining.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Finish semester / undo change the remaining credits from outside this screen.
    ref.listen<SessionState>(sessionProvider, (prev, next) {
      final typed = double.tryParse(_remaining.text) ?? 0;
      if ((typed - next.remainingCredits).abs() > 1e-9) {
        _remaining.text = fmtNum(next.remainingCredits);
      }
    });
    final uni = ref.watch(selectedUniversityProvider);
    final s = ref.watch(sessionProvider);
    final notifier = ref.read(sessionProvider.notifier);

    final need = CgpaEngine.requiredAverage(
      completedCredits: s.completedCredits,
      currentCgpa: s.currentCgpa,
      targetCgpa: s.targetCgpa,
      remainingCredits: s.remainingCredits,
    );
    final max = uni.maxPoint;

    String? valueText;
    String pill;
    String? advice;
    if (need == null) {
      valueText = '—';
      pill = 'Enter credits left';
    } else if (need <= 0) {
      valueText = 'Done';
      pill = 'Already at or above ${s.targetCgpa.toStringAsFixed(2)}';
    } else if (need > max + 1e-9) {
      pill = 'Not reachable. Top grade is ${max.toStringAsFixed(2)}';
      advice = 'Try a lower target or more remaining credits.';
    } else {
      pill = 'Over the next ${fmtNum(s.remainingCredits)} credits';
      final g = CgpaEngine.lowestGradeFor(need, uni);
      if (g != null) {
        advice =
            'That is about ${g.letter} (${g.point.toStringAsFixed(2)}) or better '
            'in every course.';
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xl),
      children: [
        const TopBar(title: 'Target'),
        ResultCard(
          label: 'Average you need',
          value: need == null ? 0 : need.clamp(0, max * 2).toDouble(),
          max: max,
          valueText: valueText,
          pills: [pill],
        ),
        const SizedBox(height: Gap.section),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'Target CGPA',
                controller: _goal,
                hint: 'e.g. 3.60',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: decimalInput,
                errorText: s.targetCgpa > max
                    ? 'Max is ${max.toStringAsFixed(2)}'
                    : null,
                onChanged: (v) =>
                    notifier.setTargetCgpa(double.tryParse(v) ?? 0),
              ),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: LabeledField(
                label: 'Credits left',
                controller: _remaining,
                hint: 'e.g. 30',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: decimalInput,
                onChanged: (v) =>
                    notifier.setRemainingCredits(double.tryParse(v) ?? 0),
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.l),
        if (advice != null) InlineNote(advice),
        const SizedBox(height: Gap.s),
        InlineNote(
          s.completedCredits > 0
              ? 'Starts from ${fmtNum(s.completedCredits)} credits at '
                    '${s.currentCgpa.toStringAsFixed(2)}, from the Predict tab.'
              : 'Enter your completed credits and CGPA on the Predict tab first.',
        ),
        if (s.history.isNotEmpty) ...[
          const SizedBox(height: Gap.section),
          SectionHeader('Past semesters', trailing: '${s.history.length}'),
          Card(
            child: Column(
              children: [
                if (s.history.length >= 2)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: CgpaSparkline(
                      values: [
                        s.history.first.cgpaBefore > 0
                            ? s.history.first.cgpaBefore
                            : s.history.first.cgpaAfter,
                        for (final h in s.history) h.cgpaAfter,
                      ],
                      max: uni.maxPoint,
                    ),
                  ),
                for (var i = s.history.length - 1; i >= 0; i--)
                  _HistoryRow(index: i + 1, record: s.history[i]),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _undoLast(context),
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: const Text('Undo last semester'),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _undoLast(BuildContext context) async {
    final last = ref.read(sessionProvider).history.last;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Undo last semester?'),
        content: Text(
          'Your CGPA goes back to ${last.cgpaBefore.toStringAsFixed(2)} over '
          '${fmtNum(last.creditsBefore)} credits and its courses return to Predict.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Undo'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      ref.read(sessionProvider.notifier).undoLastSemester();
      showUndoSnack(context, ref, 'Semester removed from history');
    }
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.index, required this.record});

  final int index;
  final SemesterRecord record;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final r = record;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      title: Text(
        r.label,
        style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '#$index · ${fmtNum(r.termCredits)} cr · term ${r.termGpa.toStringAsFixed(2)}',
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            r.cgpaAfter.toStringAsFixed(2),
            style: t.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'CGPA',
            style: t.textTheme.labelSmall?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiny CGPA trend line, drawn by hand so no chart package is needed.
class CgpaSparkline extends StatelessWidget {
  const CgpaSparkline({super.key, required this.values, required this.max});

  final List<double> values;
  final double max;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label:
          'CGPA trend from ${values.first.toStringAsFixed(2)} to ${values.last.toStringAsFixed(2)}',
      child: SizedBox(
        height: 56,
        width: double.infinity,
        // Draws itself in from left to right when it first appears.
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Motion.of(context, const Duration(milliseconds: 500)),
          curve: Motion.curve,
          builder: (_, t, __) => CustomPaint(
            painter: _SparkPainter(
              values,
              max,
              cs.primary,
              cs.outlineVariant,
              t,
            ),
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.max, this.color, this.grid, this.progress);

  final List<double> values;
  final double max;
  final Color color;
  final Color grid;

  /// 0..1: how much of the line is drawn.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    // Zoom to the data range so small changes are visible.
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 0.2) {
      final mid = (hi + lo) / 2;
      lo = mid - 0.1;
      hi = mid + 0.1;
    }
    lo = lo.clamp(0, max);
    hi = hi.clamp(lo + 0.01, max + 0.01);
    const pad = 5.0;
    Offset at(int i) => Offset(
      pad + (size.width - 2 * pad) * i / (values.length - 1),
      pad + (size.height - 2 * pad) * (1 - (values[i] - lo) / (hi - lo)),
    );

    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()..color = grid,
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()..color = color.withValues(alpha: .12 * progress),
    );
    // Draw only the first [progress] of the line's length.
    final partial = Path();
    for (final m in line.computeMetrics()) {
      partial.addPath(m.extractPath(0, m.length * progress), Offset.zero);
    }
    canvas.drawPath(
      partial,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if (progress >= 1) {
      canvas.drawCircle(at(values.length - 1), 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.values != values ||
      old.color != color ||
      old.max != max ||
      old.progress != progress;
}
