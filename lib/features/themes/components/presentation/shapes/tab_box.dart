// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../definitions/definitions.dart' show LookEvent;
import '../count_badge.dart';
import '../kritzel_theme_scope.dart';
import '../parts.dart';
import '../specs.dart';
import '../written_text.dart';

/// One tab put together: a background, the icon over the label, a count badge, the chosen
/// one lifted and the others set back. The shape languages give the pieces.
class TabBox extends StatelessWidget {
  const TabBox({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
    required this.axis,
    required this.labelColour,
    this.background,
    this.underline,
    this.tilt = 0,
    this.iconColour,
    this.restOpacity = 0.78,
  });

  final TabSpec spec;
  final bool selected;
  final VoidCallback onTap;
  final Axis axis;
  final int labelColour;
  final Widget? background;

  /// Shown under the chosen tab's label (a neon word's line).
  final Widget? underline;
  final double tilt;
  final int? iconColour;

  /// How much of a tab that is not chosen shows.
  final double restOpacity;

  @override
  Widget build(BuildContext context) {
    final k = componentScaleOf(context);
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge!.copyWith(
        color: Color(labelColour),
        fontSize: 14 * math.min(k, 1.4),
        height: 1.1);
    final rail = axis == Axis.vertical;
    final content = Padding(
      padding: EdgeInsets.fromLTRB(8, rail ? 10 : 9, 8, rail ? 10 : 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (spec.icon != null)
            DrawnIcon(spec.icon!, size: 28 * k, colour: iconColour),
          ReadingLabel(spec.label,
              style: style, maxLines: 2, textAlign: TextAlign.center),
          if (underline != null)
            Visibility(
                visible: selected,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: underline!),
        ],
      ),
    );
    return Pressable(
      key: spec.key,
      label: spec.label,
      selected: selected,
      sound: LookEvent.tab,
      onPressed: onTap,
      minHeight: 56,
      child: Opacity(
        opacity: selected ? 1 : restOpacity,
        child: Transform.translate(
          offset: Offset(0, selected ? -2 : 3),
          child: tilted(
            tilt,
            Stack(clipBehavior: Clip.none, children: [
              if (background != null) Positioned.fill(child: background!),
              ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: 56, minWidth: rail ? double.infinity : 48),
                  child: Center(heightFactor: 1, child: content)),
              if (spec.count != null)
                Positioned(top: 0, right: 2, child: CountBadge(spec.count!)),
            ]),
          ),
        ),
      ),
    );
  }
}
