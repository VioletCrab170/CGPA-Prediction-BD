import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ads/ad_service.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/components.dart';
import '../../widgets/top_bar.dart';
import 'course_card.dart';
import '../../app/edition.dart';

String fmtNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String _fieldText(double v, {int decimals = 0}) =>
    v == 0 ? '' : (decimals == 0 ? fmtNum(v) : v.toStringAsFixed(decimals));

/// Shows a short message with an Undo button that calls [SessionNotifier.undo].
void showUndoSnack(BuildContext context, WidgetRef ref, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => ref.read(sessionProvider.notifier).undo(),
      ),
    ),
  );
}

class PredictScreen extends ConsumerStatefulWidget {
  const PredictScreen({super.key});

  @override
  ConsumerState<PredictScreen> createState() => _PredictScreenState();
}

class _PredictScreenState extends ConsumerState<PredictScreen> {
  late final TextEditingController _credits;
  late final TextEditingController _cgpa;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    _credits = TextEditingController(text: _fieldText(s.completedCredits));
    _cgpa = TextEditingController(text: _fieldText(s.currentCgpa, decimals: 2));
  }

  @override
  void dispose() {
    _credits.dispose();
    _cgpa.dispose();
    super.dispose();
  }

  /// Updates a field only when the stored value really differs from what is
  /// typed (e.g. after Finish semester or Undo), so typing is never overwritten.
  void _sync(TextEditingController c, double value, {int decimals = 0}) {
    final typed = double.tryParse(c.text) ?? 0;
    final tolerance = decimals == 0 ? 1e-9 : 0.005;
    if ((typed - value).abs() > tolerance) {
      c.text = _fieldText(value, decimals: decimals);
    }
  }

  Future<void> _finishSemester(University uni) async {
    final notifier = ref.read(sessionProvider.notifier);
    final p = ref.read(predictionProvider);
    if (p.termCredits <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one course with credits first.'),
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish this semester?'),
        content: Text(
          'Your CGPA becomes ${p.cgpa.toStringAsFixed(2)} over ${fmtNum(p.totalCredits)} '
          'credits (term GPA ${p.termGpa.toStringAsFixed(2)}). The courses move to '
          'history on the Target tab and a new semester starts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (notifier.finishSemester()) {
      HapticFeedback.mediumImpact();
      showUndoSnack(
        context,
        ref,
        'Semester saved. CGPA is now ${p.cgpa.toStringAsFixed(2)}.',
      );
      AdService.maybeShowInterstitial();
    }
  }

  void _copySummary(University uni) {
    final p = ref.read(predictionProvider);
    final text =
        'Predicted CGPA ${p.cgpa.toStringAsFixed(2)} at ${uni.shortName} '
        '(${fmtNum(p.totalCredits)} credits, term GPA ${p.termGpa.toStringAsFixed(2)}). '
        '$kAppName';
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Result copied')));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SessionState>(sessionProvider, (prev, next) {
      _sync(_credits, next.completedCredits);
      _sync(_cgpa, next.currentCgpa, decimals: 2);
    });

    final uni = ref.watch(selectedUniversityProvider);
    final session = ref.watch(sessionProvider);
    final p = ref.watch(predictionProvider);
    final notifier = ref.read(sessionProvider.notifier);
    final t = Theme.of(context);

    final cgpaTooHigh = session.currentCgpa > uni.maxPoint;
    final cgpaWithoutCredits =
        session.currentCgpa > 0 && session.completedCredits <= 0;
    final sign = p.delta >= 0 ? '+' : '−';
    final hasHistory = session.completedCredits > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xl),
      children: [
        const TopBar(),
        ResultCard(
          label: 'Predicted CGPA',
          value: p.cgpa,
          max: uni.maxPoint,
          onLongPress: () => _copySummary(uni),
          pills: [
            if (hasHistory) '$sign${p.delta.abs().toStringAsFixed(2)}',
            'Term ${p.termGpa.toStringAsFixed(2)}',
            '${fmtNum(p.totalCredits)} credits',
          ],
        ),
        const SizedBox(height: Gap.section),
        const SectionHeader('Where you stand'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'Credits completed',
                controller: _credits,
                hint: 'e.g. 60',
                errorText: cgpaWithoutCredits ? 'Needed for CGPA' : null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: decimalInput,
                onChanged: (v) =>
                    notifier.setCompletedCredits(double.tryParse(v) ?? 0),
              ),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: LabeledField(
                label: 'Current CGPA',
                controller: _cgpa,
                hint: 'e.g. 3.45',
                errorText: cgpaTooHigh
                    ? 'Max is ${uni.maxPoint.toStringAsFixed(2)}'
                    : null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: decimalInput,
                onChanged: (v) =>
                    notifier.setCurrentCgpa(double.tryParse(v) ?? 0),
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.section),
        SectionHeader(
          'This semester',
          trailing: '${fmtNum(p.termCredits)} cr',
          action: session.courses.isEmpty
              ? null
              : InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    notifier.clearCourses();
                    showUndoSnack(context, ref, 'Courses cleared');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Clear',
                      style: t.textTheme.labelLarge?.copyWith(
                        color: t.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
        ),
        if (session.courses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.l),
            child: Text(
              'No courses yet. Add the courses you are taking this semester.',
              textAlign: TextAlign.center,
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        // Removing a card smoothly closes the gap; new or restored cards grow in.
        _MaybeAnimatedSize(
          child: Column(
            children: [
              for (final c in session.courses)
                AppearIn(
                  key: ValueKey(c.id),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Gap.s),
                    child: CourseCard(
                      key: ValueKey(c.id),
                      course: c,
                      university: uni,
                      onChanged: notifier.updateCourse,
                      onRemove: () {
                        notifier.removeCourse(c.id);
                        showUndoSnack(
                          context,
                          ref,
                          'Removed ${c.name.trim().isEmpty ? 'course' : c.name.trim()}',
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gap.xs),
        Row(
          children: [
            Expanded(
              child: SoftButton(
                label: 'Add course',
                onPressed: notifier.addCourse,
              ),
            ),
            const SizedBox(width: Gap.s),
            Expanded(
              child: PressScale(
                child: FilledButton.icon(
                  onPressed: p.termCredits > 0
                      ? () => _finishSemester(uni)
                      : null,
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Finish semester', maxLines: 1),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.l),
        const InlineNote('Long-press the result to copy it.'),
        if (uni.retakeRule == RetakeRule.countBoth)
          InlineNote(
            'At ${uni.shortName}, a retake counts alongside the old grade.',
          ),
        if (!uni.verified)
          InlineNote(
            "${uni.shortName}'s scale isn't confirmed with the registrar yet. "
            'If it looks wrong, fix it under Settings → Grading scale.',
            warning: true,
          ),
      ],
    );
  }
}

/// AnimatedSize, except when animations are off: a zero-duration AnimatedSize
/// throws a layout assertion in Flutter, so the child is shown as is.
class _MaybeAnimatedSize extends StatelessWidget {
  const _MaybeAnimatedSize({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Motion.off(context)) return child;
    return AnimatedSize(
      duration: Motion.slow,
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
