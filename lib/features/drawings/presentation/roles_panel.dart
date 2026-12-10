// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/review.dart';
import 'figure_thumb.dart';
import 'review_canvas.dart';
import 'review_controller.dart';
import 'role_tiles.dart';

/// The selected figure's details: "What is it in a story?" with its suggested role as three
/// big tiles (ADR-0011: input for the AI, stories may still use it differently; a guessed role
/// is marked "guessed" until the family chooses), "can speak" for actors, an optional name and
/// how it is drawn (ADR-0012: view tiles; left/right for a side view, eight arrows around the
/// figure for a view from above).
class RolesPanel extends StatefulWidget {
  const RolesPanel({super.key, required this.controller, this.showRole = true});

  final ReviewController controller;

  /// Whether the heading, hint and role tiles are shown here; false in the phone sheet, where
  /// the role row above the tools shows them.
  final bool showRole;

  @override
  State<RolesPanel> createState() => _RolesPanelState();
}

class _RolesPanelState extends State<RolesPanel> {
  final _name = TextEditingController();
  int? _nameKey;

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
            key: const ValueKey('rolesNone'),
            style: theme.textTheme.titleMedium),
      );
    }
    // Keep the field's text (and cursor) while typing; reset it for another figure or after
    // an undo changed the name.
    if (_nameKey != figure.key || _name.text != figure.name) {
      _name.text = figure.name;
      _nameKey = figure.key;
    }
    final key = figure.key;
    return SingleChildScrollView(
      key: const ValueKey('rolesPanel'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 10, backgroundColor: reviewColorOf(key)),
              if (widget.showRole) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.rolesHeading,
                      key: const ValueKey('rolesHeading'),
                      style: theme.textTheme.titleMedium),
                ),
                if (figure.roleGuessed) const RoleGuessedChip(),
              ],
            ],
          ),
          if (widget.showRole) ...[
            const SizedBox(height: 4),
            Text(l10n.rolesHint,
                key: const ValueKey('rolesHint'),
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            RoleTiles(
              role: figure.role,
              onChanged: (role) => controller.setRole(key, role),
            ),
          ],
          if (figure.role == SuggestedRole.actor)
            SwitchListTile(
              key: const ValueKey('speaks'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              minTileHeight: 56,
              title: Text(l10n.rolesCanSpeak),
              secondary: const Icon(Icons.record_voice_over),
              value: figure.speaks,
              onChanged: (value) => controller.setSpeaks(key, value),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('figureName'),
            controller: _name,
            maxLength: FigureLimits.maxNameLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.rolesName,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) => controller.setName(key, value),
          ),
          const SizedBox(height: 8),
          Text(l10n.rolesView,
              key: const ValueKey('rolesView'),
              style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          OrientationChoice(
            controller: controller,
            figure: figure,
            onChanged: (orientation) =>
                controller.setOrientation(key, orientation),
          ),
        ],
      ),
    );
  }
}

/// Marks a role the app guessed and the family hasn't chosen yet.
class RoleGuessedChip extends StatelessWidget {
  const RoleGuessedChip({super.key});

  @override
  Widget build(BuildContext context) => Chip(
        key: const ValueKey('roleGuessed'),
        avatar: const Icon(Icons.auto_awesome, size: 18),
        label: Text(AppLocalizations.of(context).rolesGuessed),
        visualDensity: VisualDensity.compact,
      );
}

/// "How is it drawn?": four view tiles (side, from above, from the front, no direction); a side
/// view adds the left/right toggle, a view from above eight arrows around the figure's thumbnail.
class OrientationChoice extends StatelessWidget {
  const OrientationChoice({
    super.key,
    required this.controller,
    required this.figure,
    required this.onChanged,
  });

  final ReviewController controller;
  final ReviewFigure figure;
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
    final orientation = figure.orientation;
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
            showSelectedIcon: false,
            style: const ButtonStyle(
                minimumSize: WidgetStatePropertyAll(Size(0, 56))),
            onSelectionChanged: (value) =>
                onChanged(FigureOrientation.side(value.single)),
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
                child: heading == null
                    ? ReviewFigureThumb(
                        controller: controller, figure: figure, size: 56)
                    : arrow(heading),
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
