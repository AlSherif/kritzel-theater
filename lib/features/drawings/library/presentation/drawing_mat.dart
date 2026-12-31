// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

/// The mat's colour in the look around [context] (plan design-scan): plain paper in the light
/// looks, a dark grey on Nachtmarker's wall. Neutral on purpose: a family's picture is never
/// tinted, textured or framed by the theme, it only lies on something calm.
Color drawingMatColourOf(BuildContext context) {
  final look = KritzelThemeScope.of(context);
  return look.preset.dark
      ? const Color(0xFF2B2B31)
      : Color(look.colours.surface);
}

/// The neutral mat a family's picture is shown on wherever it is worked on (the paper crop,
/// the review's canvas, a figure chooser): the mat's colour ([drawingMatColourOf]) and, in a
/// dark look, a thin light edge around the mat. The [child] (the picture with whatever is
/// drawn over it) is laid on it untouched, [padding] away from the mat's edge.
class DrawingMat extends StatelessWidget {
  const DrawingMat(
      {super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = KritzelThemeScope.of(context).preset.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: drawingMatColourOf(context),
        border: dark ? Border.all(color: const Color(0x66FFFFFF)) : null,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
