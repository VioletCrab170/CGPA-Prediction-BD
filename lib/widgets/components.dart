import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../data/models.dart';

const _tabular = [FontFeature.tabularFigures()];

/// Minimal text field: small label above, soft fill, ring only on focus.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.onChanged,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.dense = false,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            label,
            style: t.textTheme.labelMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TextField(
          controller: controller,
          onChanged: onChanged,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          textCapitalization: textCapitalization,
          style: (dense ? t.textTheme.bodyLarge : t.textTheme.titleMedium)
              ?.copyWith(fontWeight: FontWeight.w600, fontFeatures: _tabular),
          decoration: InputDecoration(
            hintText: hint,
            errorText: errorText,
            counterText: '',
          ),
        ),
      ],
    );
  }
}

/// Accepts up to 3 digits and 2 decimals ("123.45"). An edit that would break
/// that shape is rejected as a whole, so pasted or fast-typed junk like
/// "3.455" or "1.2.3" never gets in. A comma is read as a decimal point.
class DecimalInputFormatter extends TextInputFormatter {
  const DecimalInputFormatter({this.intDigits = 3, this.decimals = 2});

  final int intDigits;
  final int decimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = toAsciiDigits(
      newValue.text,
    ).replaceAll(',', '.').replaceAll(' ', '');
    final ok = RegExp(
      '^\\d{0,$intDigits}(\\.\\d{0,$decimals})?\$',
    ).hasMatch(text);
    if (!ok) return oldValue;
    if (text == newValue.text) return newValue;
    return newValue.copyWith(
      text: text,
      selection: TextSelection.collapsed(
        offset: newValue.selection.baseOffset.clamp(0, text.length),
      ),
    );
  }
}

const List<TextInputFormatter> decimalInput = [DecimalInputFormatter()];

/// Bangla keyboards type ০-৯; turn them into 0-9 so numbers still parse.
String toAsciiDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    b.writeCharCode(r >= 0x09E6 && r <= 0x09EF ? r - 0x09E6 + 0x30 : r);
  }
  return b.toString();
}

/// Section heading with optional trailing text.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.action});

  final String title;
  final String? trailing;

  /// Optional small text action at the end, e.g. "Clear".
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final style = t.textTheme.labelLarge?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, Gap.s),
      child: Row(
        children: [
          Expanded(child: Text(title, style: style)),
          if (trailing != null) Text(trailing!, style: style),
          if (action != null) ...[const SizedBox(width: Gap.s), action!],
        ],
      ),
    );
  }
}

/// One-tap grade chips instead of a dropdown.
class GradeChips extends StatelessWidget {
  const GradeChips({
    super.key,
    required this.grades,
    required this.selected,
    required this.onSelected,
    this.compact = false,
  });

  final List<GradeBand> grades;
  final String? selected;
  final ValueChanged<String> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final h = compact ? 30.0 : 36.0;
    final dur = Motion.of(context, Motion.medium);
    final r = BorderRadius.circular(compact ? 10 : AppRadius.chip);
    return SizedBox(
      height: h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: grades.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final g = grades[i];
          final sel = g.letter == selected;
          return Semantics(
            button: true,
            selected: sel,
            label: 'Grade ${g.letter}, ${g.point.toStringAsFixed(2)} points',
            // Color tweens instead of snapping, while the ink ripple still shows.
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: sel ? cs.primary : cs.surface),
              duration: dur,
              curve: Motion.curve,
              builder: (context, bg, child) =>
                  Material(color: bg, borderRadius: r, child: child),
              child: InkWell(
                borderRadius: r,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelected(g.letter);
                },
                child: Container(
                  constraints: BoxConstraints(minWidth: compact ? 36 : 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  child: AnimatedDefaultTextStyle(
                    duration: dur,
                    curve: Motion.curve,
                    style:
                        ((compact
                                    ? t.textTheme.labelMedium
                                    : t.textTheme.labelLarge) ??
                                const TextStyle())
                            .copyWith(
                              fontWeight: FontWeight.w700,
                              color: sel ? cs.onPrimary : cs.onSurface,
                            ),
                    child: Text(g.letter),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// − 3.0 cr + stepper, 0.5 steps.
class CreditStepper extends StatelessWidget {
  const CreditStepper({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    Widget btn(IconData icon, double delta, String tip) => SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        tooltip: tip,
        padding: EdgeInsets.zero,
        iconSize: 18,
        onPressed: () {
          final next = (value + delta).clamp(0.5, 6.0);
          if (next != value) {
            HapticFeedback.selectionClick();
            onChanged(next);
          }
        },
        icon: Icon(icon),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, -0.5, 'Fewer credits'),
          SizedBox(
            width: 46,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${value.toStringAsFixed(1)} cr',
                textAlign: TextAlign.center,
                maxLines: 1,
                style: t.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: _tabular,
                ),
              ),
            ),
          ),
          btn(Icons.add_rounded, 0.5, 'More credits'),
        ],
      ),
    );
  }
}

/// Segmented control: neutral track, the chosen option lifts as a white pill.
class PillSegmented<T> extends StatelessWidget {
  const PillSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: v == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(v);
                  },
                  child: AnimatedContainer(
                    duration: Motion.of(context, Motion.medium),
                    curve: Motion.curve,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == value ? cs.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                      boxShadow: v == value
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: .10),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: v == value ? cs.onSurface : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The hero card: big number, small pills, thin progress track.
///
/// The number counts from its previous value to the new one, gives a short
/// pulse when it changes, and pills / text like "Done" cross-fade.
class ResultCard extends StatefulWidget {
  const ResultCard({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    this.valueText,
    this.pills = const [],
    this.onLongPress,
  });

  final String label;
  final double value;
  final double max;
  final VoidCallback? onLongPress;

  /// Shown instead of the number when set (e.g. "Done").
  final String? valueText;
  final List<String> pills;

  @override
  State<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<ResultCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.045,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.045,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 60,
    ),
  ]).animate(_pulse);

  @override
  void didUpdateWidget(ResultCard old) {
    super.didUpdateWidget(old);
    final changed =
        (old.value - widget.value).abs() >= 0.005 ||
        old.valueText != widget.valueText;
    if (changed && !Motion.off(context)) _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final fg = cs.onPrimaryContainer;
    final count = Motion.of(context, const Duration(milliseconds: 450));
    final swap = Motion.of(context, Motion.medium);
    final value = widget.value.isFinite ? widget.value : 0.0;
    final progress = widget.max <= 0
        ? 0.0
        : (value / widget.max).clamp(0.0, 1.0);
    final numberStyle = t.textTheme.displayMedium?.copyWith(
      fontSize: 58,
      height: 1.05,
      fontWeight: FontWeight.w800,
      letterSpacing: -2,
      color: fg,
      fontFeatures: _tabular,
    );

    Widget fadeSwitch(Widget child) => AnimatedSwitcher(
      duration: swap,
      switchInCurve: Motion.curve,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      child: child,
    );

    final card = AnimatedContainer(
      duration: Motion.of(context, Motion.slow),
      curve: Motion.curve,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: t.textTheme.labelLarge?.copyWith(
              color: fg.withValues(alpha: .8),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: Gap.xs),
          ScaleTransition(
            scale: _scale,
            alignment: Alignment.centerLeft,
            child: fadeSwitch(
              widget.valueText != null
                  ? FittedBox(
                      key: ValueKey('text:${widget.valueText}'),
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.valueText!,
                        maxLines: 1,
                        style: numberStyle,
                      ),
                    )
                  // Tween(end:) animates from the previous value on updates.
                  : TweenAnimationBuilder<double>(
                      key: const ValueKey('number'),
                      tween: Tween(begin: 0, end: value),
                      duration: count,
                      curve: Motion.curve,
                      // FittedBox keeps the number on one line with large fonts.
                      builder: (_, v, __) => FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          v.toStringAsFixed(2),
                          semanticsLabel: value.toStringAsFixed(2),
                          maxLines: 1,
                          style: numberStyle,
                        ),
                      ),
                    ),
            ),
          ),
          if (widget.pills.isNotEmpty) ...[
            const SizedBox(height: Gap.s),
            fadeSwitch(
              Wrap(
                key: ValueKey(widget.pills.join('|')),
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in widget.pills)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: fg.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        p,
                        style: t.textTheme.labelMedium?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w600,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: Gap.m),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: count,
            curve: Motion.curve,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              minHeight: 6,
              borderRadius: BorderRadius.circular(99),
              color: cs.primary,
              backgroundColor: fg.withValues(alpha: .12),
            ),
          ),
        ],
      ),
    );
    if (widget.onLongPress == null) return card;
    return Semantics(
      onLongPressHint: 'Copy result',
      child: GestureDetector(onLongPress: widget.onLongPress, child: card),
    );
  }
}

/// Round color dot with the university's short name.
class UniversityDot extends StatelessWidget {
  const UniversityDot({super.key, required this.university, this.size = 32});

  final University university;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = university.color;
    final on = ThemeData.estimateBrightnessForColor(c) == Brightness.dark
        ? Colors.white
        : const Color(0xFF15161A);
    final label = university.shortName.length > 4
        ? university.shortName.substring(0, 4)
        : university.shortName;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      child: Text(
        label,
        style: TextStyle(
          color: on,
          fontSize: size * .28,
          fontWeight: FontWeight.w800,
          letterSpacing: -.2,
        ),
      ),
    );
  }
}

/// Small inline note with a colored dot.
class InlineNote extends StatelessWidget {
  const InlineNote(this.text, {super.key, this.warning = false});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6, right: 8),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: warning ? const Color(0xFFE0A100) : t.colorScheme.primary,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Neutral full-width pill button (secondary action).
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PressScale(
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: cs.surfaceContainerHigh,
          foregroundColor: cs.onSurface,
        ),
        onPressed: onPressed,
        icon: Icon(icon ?? Icons.add_rounded, size: 20),
        label: Text(label),
      ),
    );
  }
}

// ------------------------------------------------------------------ motion

/// Motion tokens. Short and ease-out; zero when the phone's
/// "Remove animations" setting is on.
abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 350);
  static const curve = Curves.easeOutCubic;

  static bool off(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration of(BuildContext context, Duration d) =>
      off(context) ? Duration.zero : d;
}

/// Shrinks the child slightly while pressed, for a tactile feel on buttons.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = .97});

  final Widget child;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Motion.of(context, Motion.fast),
        curve: Motion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Grows and fades a widget in the first time it is built (new course cards,
/// restored cards after Undo).
class AppearIn extends StatefulWidget {
  const AppearIn({super.key, required this.child});

  final Widget child;

  @override
  State<AppearIn> createState() => _AppearInState();
}

class _AppearInState extends State<AppearIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Motion.curve,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      Motion.off(context) ? _c.value = 1 : _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _a,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, .06),
            end: Offset.zero,
          ).animate(_a),
          child: widget.child,
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------- logo

/// The app's logo: a 270° CGPA gauge, mostly filled, ending in a knob.
/// Same geometry as the launcher icon (android/app/src/main/res/drawable/
/// ic_launcher_foreground.xml), drawn in code so it stays sharp and adds no
/// image assets. [color] tints the tile; null uses the brand green.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 56, this.color});

  static const brandGreen = Color(0xFF006A4E);

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'CGPA Predictor BD logo',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _LogoPainter(color ?? brandGreen)),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.tile);

  final Color tile;

  // Geometry on the icon's 72-unit visible area (108-unit canvas minus 18).
  static const _cx = 54.0 - 18, _cy = 57.0 - 18, _r = 22.0;
  static const _stroke = 8.0, _knob = 6.5;
  static const _start = 135.0, _track = 270.0, _progress = 200.0;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 72.0;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * .225),
    );
    canvas.drawRRect(rrect, Paint()..color = tile);

    double rad(double d) => d * 3.141592653589793 / 180;
    final rect = Rect.fromCircle(
      center: Offset(_cx * s, _cy * s),
      radius: _r * s,
    );
    Paint line(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke * s
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      rad(_start),
      rad(_track),
      false,
      line(Colors.white.withValues(alpha: .30)),
    );
    canvas.drawArc(
      rect,
      rad(_start),
      rad(_progress),
      false,
      line(Colors.white),
    );
    final end = rad(_start + _progress);
    final knob = Offset(
      (_cx + _r * math.cos(end)) * s,
      (_cy + _r * math.sin(end)) * s,
    );
    canvas.drawCircle(knob, _knob * s, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.tile != tile;
}
