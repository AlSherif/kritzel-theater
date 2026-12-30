// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/figure_orientation.dart';
import 'role_tiles.dart';

/// "How is it drawn?": four view tiles (side, from above, from the front, no direction); a side
/// view adds the left/right toggle, a view from above eight arrows around the figure's thumbnail.
/// Shared by the review's panel and the figure fields of the library and the AI results.
class OrientationChoice extends StatelessWidget {
  const OrientationChoice({
    super.key,
    required this.orientation,
    required this.thumb,
    required this.onChanged,
  });

  /// The selected orientation.
  final FigureOrientation orientation;

  /// The figure's thumbnail (about 56 px) in the middle of the arrows.
  final Widget thumb;
  final ValueChanged<FigureOrientation> onChanged;

  /// The headings the arrows offer (45° steps), counter-clockwise from right.
  static const headings = [0, 45, 90, 135, 180, 225, 270, 315];

  /// The orientation when the family picks [view] while [current] is set: a side view keeps the
  /// nearer look, a view from above starts from the current heading (else pointing right).
  static FigureOrientation switchTo(
      FigureView view, FigureOrientation current) {
    if (view == current.view) return current;
    final heading = current.headingDeg;
    return switch (view) {
      FigureView.side => FigureOrientation.side(
          heading != null && heading > 90 && heading < 270
              ? StageFacing.left
              : StageFacing.right),
      FigureView.top => FigureOrientation.top(heading ?? 0),
      FigureView.front => FigureOrientation.front,
      FigureView.none => FigureOrientation.none,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          for (final view in FigureView.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: LookChoiceTile(
                  key: ValueKey('view-${view.name}'),
                  icon: _viewIcon(view),
                  label: switch (view) {
                    FigureView.side => l10n.rolesViewSide,
                    FigureView.top => l10n.rolesViewTop,
                    FigureView.front => l10n.rolesViewFront,
                    FigureView.none => l10n.rolesViewNone,
                  },
                  selected: orientation.view == view,
                  compact: false,
                  onPressed: () => onChanged(switchTo(view, orientation)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        if (orientation.view == FigureView.side) ...[
          Text(l10n.rolesFacing, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          SegmentedButton<StageFacing>(
            segments: [
              ButtonSegment(
                value: StageFacing.left,
                icon: const DrawnIcon(KIcons.back, size: 24),
                label: Text(l10n.rolesFacingLeft,
                    key: const ValueKey('facing-left')),
              ),
              ButtonSegment(
                value: StageFacing.right,
                icon: const DrawnIcon(KIcons.forward, size: 24),
                label: Text(l10n.rolesFacingRight,
                    key: const ValueKey('facing-right')),
              ),
            ],
            selected: {orientation.drawnLook},
            // Tapping the selected side reports an empty set: that confirms the (guessed) look.
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            style: const ButtonStyle(
                minimumSize: WidgetStatePropertyAll(Size(0, 56))),
            onSelectionChanged: (value) => onChanged(FigureOrientation.side(
                value.isEmpty ? orientation.drawnLook : value.single)),
          ),
        ],
        if (orientation.view == FigureView.top) ...[
          Text(l10n.rolesPointsTo,
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Center(child: _arrows(context, orientation.headingDeg!)),
        ],
      ],
    );
  }

  static IconId _viewIcon(FigureView view) => switch (view) {
        FigureView.side => KIcons.viewSide,
        FigureView.top => KIcons.viewTop,
        FigureView.front => KIcons.viewFront,
        FigureView.none => KIcons.none,
      };

  /// A 3 × 3 grid: the eight arrows around the thumbnail, each where it points.
  Widget _arrows(BuildContext context, int selected) {
    const cell = 60.0;
    Widget arrow(int heading) {
      final l10n = AppLocalizations.of(context);
      final label = l10n.rolesDirection(_directionNames[heading ~/ 45]);
      final icon = Transform.rotate(
        angle: -heading * math.pi / 180,
        child: const DrawnIcon(KIcons.forward, size: 24),
      );
      final style = IconButton.styleFrom(minimumSize: const Size(56, 56));
      return heading == selected
          ? IconButton.filled(
              key: ValueKey('heading-$heading'),
              tooltip: label,
              isSelected: true,
              style: style,
              onPressed: () {},
              icon: icon)
          : IconButton.filledTonal(
              key: ValueKey('heading-$heading'),
              tooltip: label,
              style: style,
              onPressed: () => onChanged(FigureOrientation.top(heading)),
              icon: icon);
    }

    // Grid cells, row by row from the top: the heading at each place (null: the thumbnail).
    const layout = [
      [135, 90, 45],
      [180, null, 0],
      [225, 270, 315],
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final row in layout)
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final heading in row)
            SizedBox(
              width: cell,
              height: cell,
              child: Center(
                child: heading == null ? thumb : arrow(heading),
              ),
            ),
        ]),
    ]);
  }

  static const _directionNames = [
    'right',
    'upRight',
    'up',
    'upLeft',
    'left',
    'downLeft',
    'down',
    'downRight',
  ];
}
