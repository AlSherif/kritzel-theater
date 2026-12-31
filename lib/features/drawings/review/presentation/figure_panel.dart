// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import 'figure_thumb.dart';
import 'review_controller.dart';

/// The selected figure's details in the review: an optional name and how it is drawn
/// (ADR-0012: view tiles; left/right for a side view, eight arrows around the figure for a view
/// from above). Its default role is set silently by the pre-sort and changed in the library's
/// figure sheet (plan default-roles), not here.
class FigurePanel extends StatefulWidget {
  const FigurePanel({super.key, required this.controller, this.scrolls = true});

  final ReviewController controller;

  /// Whether the panel scrolls by itself; false inside a sheet, which scrolls as a whole.
  final bool scrolls;

  /// From this width on the name and the view stand side by side.
  static const wideFrom = 640.0;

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
    final heading = Row(children: [
      ReviewFigureThumb(controller: controller, figure: figure, size: 40),
      const SizedBox(width: 8),
      Expanded(
        child: Text(l10n.reviewFigureHeading,
            key: const ValueKey('figurePanelHeading'),
            style: theme.textTheme.titleMedium),
      ),
    ]);
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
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
      ],
    );
    final view = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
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
    );
    return LayoutBuilder(builder: (context, box) {
      // Under the canvas of a tablet held upright the panel is wide and low: the name and
      // the view side by side (usability U34).
      final wide = box.maxWidth >= FigurePanel.wideFrom;
      final content = Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            heading,
            const SizedBox(height: 12),
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: name),
                const SizedBox(width: 24),
                Expanded(flex: 3, child: view),
              ])
            else ...[
              name,
              const SizedBox(height: 8),
              view,
            ],
          ],
        ),
      );
      return widget.scrolls
          ? SingleChildScrollView(
              key: const ValueKey('figurePanel'), child: content)
          : KeyedSubtree(key: const ValueKey('figurePanel'), child: content);
    });
  }
}
