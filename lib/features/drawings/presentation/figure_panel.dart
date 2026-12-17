// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import 'figure_thumb.dart';
import 'library_widgets.dart' show typedNameLimit;
import 'review_canvas.dart';
import 'review_controller.dart';
import 'role_tiles.dart';

/// The selected figure's details in the review: an optional name and how it is drawn
/// (ADR-0012: view tiles; left/right for a side view, eight arrows around the figure for a view
/// from above). Its default role is set silently by the pre-sort and changed in the library's
/// figure sheet (plan default-roles), not here.
class FigurePanel extends StatefulWidget {
  const FigurePanel({super.key, required this.controller});

  final ReviewController controller;

  @override
  State<FigurePanel> createState() => _FigurePanelState();
}

class _FigurePanelState extends State<FigurePanel> {
  final _name = TextEditingController();
  int? _nameKey;

  /// The name field's limit: what the family may type, or a longer AI name's length.
  int _nameLimit = FigureLimits.maxTypedNameLength;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Edits only count while editing: during refine, find again or save the panel is inert,
    // so nothing typed or tapped is lost.
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => IgnorePointer(
        ignoring: widget.controller.phase != ReviewPhase.editing,
        child: _build(context),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final figure = controller.session?.selectedFigure;
    final theme = Theme.of(context);
    if (figure == null) {
      _nameKey = null;
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(l10n.rolesNone,
            key: const ValueKey('figurePanelNone'),
            style: theme.textTheme.titleMedium),
      );
    }
    // Keep the field's text (and cursor) while typing; reset it for another figure or after
    // an undo changed the name.
    if (_nameKey != figure.key || _name.text != figure.name) {
      _name.text = figure.name;
      _nameKey = figure.key;
      _nameLimit = typedNameLimit(figure.name);
    }
    final key = figure.key;
    return SingleChildScrollView(
      key: const ValueKey('figurePanel'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            CircleAvatar(radius: 10, backgroundColor: reviewColorOf(key)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l10n.reviewFigureHeading,
                  key: const ValueKey('figurePanelHeading'),
                  style: theme.textTheme.titleMedium),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('figureName'),
            controller: _name,
            maxLength: _nameLimit,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.rolesName,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) => controller.setName(key, value),
          ),
          if (figure.fromAi(FigureField.name))
            Text(l10n.figureNamedByAi,
                key: const ValueKey('figureNamedByAi'),
                style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Text(l10n.rolesView,
              key: const ValueKey('rolesView'),
              style: theme.textTheme.labelLarge),
          if (figure.orientationGuessed)
            Text(l10n.rolesViewGuess,
                key: const ValueKey('rolesViewGuess'),
                style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          OrientationChoice(
            orientation: figure.orientation,
            thumb: ReviewFigureThumb(
                controller: controller, figure: figure, size: 56),
            onChanged: (orientation) =>
                controller.setOrientation(key, orientation),
          ),
        ],
      ),
    );
  }
}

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
                child: ChoiceTile(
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
                icon: const Icon(Icons.arrow_back),
                label: Text(l10n.rolesFacingLeft,
                    key: const ValueKey('facing-left')),
              ),
              ButtonSegment(
                value: StageFacing.right,
                icon: const Icon(Icons.arrow_forward),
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

  static IconData _viewIcon(FigureView view) => switch (view) {
        FigureView.side => Icons.directions_walk,
        FigureView.top => Icons.flight,
        FigureView.front => Icons.accessibility_new,
        FigureView.none => Icons.circle_outlined,
      };

  /// A 3 × 3 grid: the eight arrows around the thumbnail, each where it points.
  Widget _arrows(BuildContext context, int selected) {
    const cell = 60.0;
    Widget arrow(int heading) {
      final l10n = AppLocalizations.of(context);
      final label = l10n.rolesDirection(_directionNames[heading ~/ 45]);
      final icon = Transform.rotate(
        angle: -heading * math.pi / 180,
        child: const Icon(Icons.arrow_forward),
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
