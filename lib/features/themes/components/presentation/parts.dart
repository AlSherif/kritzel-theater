// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import 'kritzel_look.dart';
import 'kritzel_theme_scope.dart';
import 'look_sounds.dart';

// What the components and the shape languages are put together from: the tappable area, the
// reading-font label with the two-line rule, paper pieces and drawn lines.

/// The text scale the components count with: the device's, up to 2.0 (design system
/// section 5).
double lookTextScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1).clamp(0.8, 2.0);

/// One tappable thing: a button for the screen reader with its [label], at least
/// [minWidth] × [minHeight] points, tappable from the first frame (also while its drawing is
/// still drawn in), usable from a keyboard. The [child] is only looked at. Taking it makes
/// the look's [sound] (a plain tap; a tab and a filter mark have their own; null: none).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.minWidth = 48,
    this.minHeight = 48,
    this.selected,
    this.hint,
    this.autofocus = false,
    this.sound = LookEvent.tap,
  });

  /// The kind of event taking it is, for the look's sounds.
  final LookEvent? sound;

  final String label;
  final VoidCallback? onPressed;
  final Widget child;
  final double minWidth, minHeight;

  /// For a tab or a choice: whether it is the chosen one.
  final bool? selected;
  final String? hint;

  /// Whether it takes the keyboard's focus when it appears (the choice a screen suggests).
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false, _focused = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  void _press() {
    final onPressed = widget.onPressed;
    if (onPressed == null) return;
    if (widget.sound case final sound?) playLookSound(context, sound);
    onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final still = reducedMotionOf(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      focusable: enabled,
      selected: widget.selected,
      label: widget.label,
      hint: widget.hint,
      onTap: enabled ? _press : null,
      child: ExcludeSemantics(
        child: FocusableActionDetector(
          enabled: enabled,
          autofocus: widget.autofocus && enabled,
          mouseCursor:
              enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          actions: {
            ActivateIntent:
                CallbackAction<ActivateIntent>(onInvoke: (_) => _press()),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? _press : null,
            onTapDown: enabled ? (_) => _set(true) : null,
            onTapUp: enabled ? (_) => _set(false) : null,
            onTapCancel: enabled ? () => _set(false) : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minWidth: widget.minWidth, minHeight: widget.minHeight),
              child: DecoratedBox(
                // the keyboard's focus mark, not a button's outline
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: _focused
                      ? Border.all(color: ink, width: 2)
                      : Border.all(color: Colors.transparent, width: 2),
                ),
                child: AnimatedOpacity(
                  opacity: !enabled ? 0.45 : (_down ? 0.72 : 1),
                  duration:
                      still ? Duration.zero : const Duration(milliseconds: 90),
                  child: Center(
                      widthFactor: 1, heightFactor: 1, child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether everything is simply there (design system section 6): the device's reduced motion
/// or the family's "Less motion". No drawing in, no rip, no page turn, no flicker.
bool reducedMotionOf(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    (PictureCacheScope.maybeOf(context)?.lessMotion ?? false);

/// A label in the reading font (plan theme-components, Decision 4; usability review U6 and
/// U14): up to [maxLines] lines at full size, wrapping at spaces; only when it needs more, or
/// a word is wider than its line, it shrinks to fit, and no word is ever cut.
class ReadingLabel extends StatelessWidget {
  const ReadingLabel(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 2,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextAlign textAlign;

  /// The factor (at most 1) that lets [text] in [style] take at most [maxLines] lines of
  /// [width] without breaking a word.
  static double fitFactor(String text, TextStyle style, double width,
      {required int maxLines,
      required TextScaler scaler,
      TextDirection direction = TextDirection.ltr}) {
    if (!width.isFinite || width <= 0) return 1;
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    // a word wider than the line sets the size, however small: a word is never broken
    var widest = 0.0;
    for (final word in words) {
      final p = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1)
        ..layout();
      widest = math.max(widest, p.width);
      p.dispose();
    }
    var factor = widest > width ? width / widest * 0.98 : 1.0;
    // then the lines: smaller until they are few enough
    final least = factor * 0.45;
    for (var i = 0; i < 14; i++) {
      final sized = style.copyWith(fontSize: (style.fontSize ?? 14) * factor);
      final all = TextPainter(
          text: TextSpan(text: text, style: sized),
          textDirection: direction,
          textScaler: scaler,
          maxLines: maxLines)
        ..layout(maxWidth: width);
      final fits = !all.didExceedMaxLines;
      all.dispose();
      if (fits || factor < least) break;
      factor *= 0.92;
    }
    return factor;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final base = DefaultTextStyle.of(context).style.merge(style);
        final factor = fitFactor(text, base, box.maxWidth,
            maxLines: maxLines,
            scaler: MediaQuery.textScalerOf(context),
            direction: Directionality.of(context));
        return Text(
          text,
          textAlign: textAlign,
          maxLines: factor < 0.45 ? maxLines : null,
          overflow: factor < 0.45 ? TextOverflow.ellipsis : null,
          softWrap: true,
          style: factor == 1
              ? base
              : base.copyWith(fontSize: (base.fontSize ?? 14) * factor),
        );
      });
}

/// A piece of paper behind something: torn or cut, in a colour, simply there.
class PaperPiece extends StatelessWidget {
  const PaperPiece({
    super.key,
    required this.paper,
    required this.seed,
  });

  final DrawablePaper paper;
  final int seed;

  @override
  Widget build(BuildContext context) => DrawnBox(
      drawable: paper,
      style: KritzelThemeScope.of(context).drawing(seed),
      drawIn: DrawIn.finished);
}

/// A hand-drawn line across its place in the look's medium (an underline, a panel's neon
/// line), simply there.
class DrawnLine extends StatelessWidget {
  const DrawnLine({
    super.key,
    required this.colour,
    this.seed = 5,
    this.height = 10,
    this.weight = 1,
  });

  final int colour;
  final int seed;
  final double height, weight;

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    return SizedBox(
      height: height,
      child: DrawnBox(
        drawable: DrawablePath(
            [PathPart('M2 5 C28 3 64 7 98 4.5', line: 0, weight: weight)],
            boxWidth: 100, boxHeight: 10, stretch: true),
        style: DrawStyle.of(look.preset, look.mediumFor(),
            seed: seed, palette: [colour], looseLine: colour),
        drawIn: DrawIn.finished,
      ),
    );
  }
}

/// The look and the numbers a shape needs, read once per build.
final class ShapeContext {
  ShapeContext(BuildContext context)
      : look = KritzelThemeScope.of(context),
        scale = componentScaleOf(context),
        textScale = lookTextScaleOf(context),
        fonts = PictureCacheScope.maybeOf(context)?.resources?.fonts;

  final KritzelLook look;
  final double scale, textScale;
  final PenFonts? fonts;
}

/// A small seeded tilt in degrees within ±[most], the same for the same [text].
double tiltOf(String text, double most) =>
    ((hashText(text) % 201) / 100 - 1) * most;

/// [child] turned by [degrees].
Widget tilted(double degrees, Widget child) => degrees == 0
    ? child
    : Transform.rotate(angle: degrees * math.pi / 180, child: child);

/// Paints a ground: its colour with the paper's tooth over it (none: the plain colour).
class GroundPainter extends CustomPainter {
  GroundPainter(this.colour, this.tooth, this.dark);

  final Color colour;
  final PaperTooth? tooth;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = colour);
    tooth?.paintGround(canvas, rect, dark: dark);
  }

  @override
  bool shouldRepaint(GroundPainter old) =>
      old.colour != colour || !identical(old.tooth, tooth) || old.dark != dark;
}
