// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../media/media.dart';
import '../parts.dart';
import '../specs.dart';
import '../written_text.dart';

/// How an action's label is set: written by hand in a colour, or in the reading font.
final class ActionLabel {
  const ActionLabel.written(WrittenSize this.size, int this.colour)
      : style = null;
  const ActionLabel.reading(TextStyle this.style)
      : size = null,
        colour = null;

  final WrittenSize? size;
  final int? colour;
  final TextStyle? style;
}

/// What an action is laid out with, in points at scale 1 (scaled by the component scale).
final class ActionMetrics {
  const ActionMetrics({
    required this.minHeight,
    required this.cap,
    required this.padding,
    this.iconSize = 0,
    this.gap = 10,
    this.minWidth = 48,
    this.endShare = 0,
  });

  /// The least height (64 for a primary action, 48 otherwise): the touch target.
  final double minHeight, minWidth;

  /// The widest the action gets when its place sets no width.
  final double cap;

  /// Around icon and label, inside the shape.
  final EdgeInsets padding;
  final double iconSize, gap;

  /// The share of the action's height its shape needs free at its end (a pull tab's round
  /// grip with its ridges); the end padding is at least that.
  final double endShare;
}

/// The size an action takes in a place [maxWidth] wide (infinite: none set), and its label.
final class ActionLayout {
  ActionLayout._(
      this.size, this.labelSize, this.written, this.readingStyle, this.padding);

  /// Lays the action out: the label gets what is left beside the icon, takes two lines before
  /// it shrinks, and the action is as high as its label needs, at least the touch target.
  factory ActionLayout.of(
    ShapeContext s,
    ActionSpec spec,
    ActionMetrics m,
    ActionLabel label, {
    required double maxWidth,
    bool tight = false,
    TextScaler scaler = TextScaler.noScaling,
    bool hasIcon = true,
  }) {
    final k = s.scale;
    final minHeight = m.minHeight * math.min(k, 1.25);
    var pad = m.padding * k;
    final icon = hasIcon && spec.icon != null ? m.iconSize * k : 0.0;
    final gap = icon > 0 ? m.gap * k : 0.0;
    final cap = maxWidth.isFinite ? maxWidth : m.cap * k;
    EdgeInsets ended(double height) =>
        pad.copyWith(right: math.max(m.padding.right * k, m.endShare * height));
    pad = ended(minHeight);
    late Size labelSize;
    late double height;
    WrittenFit? written;
    TextStyle? reading;
    // a label on two lines makes the action higher, and a higher grip takes more of its end:
    // once more with that, then it stands
    for (var pass = 0; pass < 2; pass++) {
      final room = math.max(24.0, cap - pad.horizontal - icon - gap);
      if (label.size case final size?) {
        final style = s.look.writing(spec.label, colour: label.colour);
        written = fitWritten(
            DrawableText(spec.label,
                penFont: s.look.preset.penFont,
                size: size.points * k,
                colourBy: ColourBy.all),
            style,
            s.fonts,
            width: room,
            textScale: s.textScale);
        labelSize = written.size;
      } else {
        final base = label.style!;
        final sized = base.copyWith(fontSize: (base.fontSize ?? 14) * k);
        final factor = ReadingLabel.fitFactor(spec.label, sized, room,
            maxLines: 2, scaler: scaler);
        reading = factor == 1
            ? sized
            : sized.copyWith(fontSize: sized.fontSize! * factor);
        final p = TextPainter(
            text: TextSpan(text: spec.label, style: reading),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 2)
          ..layout(maxWidth: room);
        labelSize = Size(p.width.ceilToDouble() + 1, p.height.ceilToDouble());
        p.dispose();
      }
      height =
          math.max(minHeight, math.max(labelSize.height, icon) + pad.vertical);
      final next = ended(height);
      if (next.right <= pad.right + 0.5) break;
      pad = next;
    }
    final natural = pad.horizontal + icon + gap + labelSize.width;
    final width =
        tight ? cap : math.min(cap, math.max(natural, m.minWidth * k));
    return ActionLayout._(
        Size(width, height), labelSize, written, reading, pad);
  }

  /// Around icon and label: the metrics' padding, its end widened for the shape's grip.
  final EdgeInsets padding;
  final Size size, labelSize;
  final WrittenFit? written;
  final TextStyle? readingStyle;
}

/// An action put together: a background that fills its size, an icon and the label. The
/// shape languages give the pieces.
class ActionBox extends StatelessWidget {
  const ActionBox({
    super.key,
    required this.spec,
    required this.metrics,
    required this.label,
    required this.background,
    this.icon,
    this.tilt = 0,
    this.compactLabel,
    this.badge,
  });

  final ActionSpec spec;
  final ActionMetrics metrics;
  final ActionLabel label;

  /// What lies behind (a paper piece), or null for an action without a box.
  final Widget? background;

  /// The icon in a square of the given side.
  final Widget Function(double size)? icon;
  final double tilt;

  /// Not null: the action is its icon alone, and this is what the screen reader says.
  final String? compactLabel;
  final Widget? badge;

  /// The width the action wants on one line when nothing limits it.
  static double naturalWidth(BuildContext context, ActionSpec spec,
      ActionMetrics metrics, ActionLabel label) {
    final s = ShapeContext(context);
    return ActionLayout.of(s, spec, metrics, label,
            maxWidth: double.infinity, scaler: MediaQuery.textScalerOf(context))
        .size
        .width;
  }

  @override
  Widget build(BuildContext context) {
    final s = ShapeContext(context);
    final k = s.scale;
    if (compactLabel != null) {
      final side = math.max(48.0, metrics.minHeight * math.min(k, 1.25));
      return Pressable(
        key: spec.key,
        label: spec.semanticLabel ?? compactLabel!,
        onPressed: spec.onPressed,
        minWidth: side,
        minHeight: side,
        child: SizedBox.square(
          dimension: side,
          child: Stack(clipBehavior: Clip.none, children: [
            if (background != null) Positioned.fill(child: background!),
            Center(child: icon?.call(metrics.iconSize * k)),
            if (badge != null) Positioned(top: 0, right: 0, child: badge!),
          ]),
        ),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final lay = ActionLayout.of(s, spec, metrics, label,
          maxWidth: box.maxWidth,
          tight: box.hasTightWidth,
          scaler: MediaQuery.textScalerOf(context),
          hasIcon: icon != null);
      final pad = lay.padding;
      final hasIcon = icon != null && spec.icon != null;
      final Widget text = lay.written != null
          ? DrawnBox(
              drawable: lay.written!.text,
              style: s.look.writing(spec.label, colour: label.colour),
              drawIn: s.look.drawIn,
              visit: s.look.visit,
              textScale: s.textScale)
          : Text(spec.label, maxLines: 2, style: lay.readingStyle);
      return Pressable(
        key: spec.key,
        label: spec.semanticLabel ?? spec.label,
        onPressed: spec.onPressed,
        minHeight: lay.size.height,
        child: tilted(
          tilt,
          SizedBox.fromSize(
            size: lay.size,
            child: Stack(clipBehavior: Clip.none, children: [
              if (background != null) Positioned.fill(child: background!),
              Positioned.fill(
                  child: Padding(
                padding: pad,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (hasIcon) ...[
                      icon!(metrics.iconSize * k),
                      SizedBox(width: metrics.gap * k),
                    ],
                    Flexible(
                      child: SizedBox.fromSize(
                          size: lay.labelSize,
                          child: lay.written != null
                              ? text
                              : Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: text)),
                    ),
                  ],
                ),
              )),
              if (badge != null) Positioned(top: -2, right: -2, child: badge!),
            ]),
          ),
        ),
      );
    });
  }
}

/// A plain drawn icon of an action, in a square of [size].
Widget Function(double size)? plainIcon(ActionSpec spec, {int? colour}) =>
    spec.icon == null
        ? null
        : (size) => DrawnIcon(spec.icon!, size: size, colour: colour);
