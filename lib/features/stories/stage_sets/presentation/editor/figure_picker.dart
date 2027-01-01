// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';
import '../background_figures.dart';

/// What the figure chooser shows only: one drawing's figures, or those with one tag; neither:
/// all.
typedef FigureFilter = ({DrawingId? drawing, String? tag});

/// "Add figures": filter chips (all, each drawing by its title and thumbnail, each tag) and the
/// [figures] the [filter] lets through; a tap adds one ([onAdd]); [onScreen] are those already
/// on the current screen (shown chosen).
class StageSetFigurePicker extends StatelessWidget {
  const StageSetFigurePicker({
    super.key,
    required this.drawings,
    required this.figures,
    required this.tags,
    required this.titles,
    required this.onScreen,
    required this.filter,
    required this.onFilter,
    required this.onAdd,
  });

  /// The drawings figures can be added from.
  final List<Drawing> drawings;
  final List<Figure> figures;
  final List<TagCount> tags;

  /// The drawings' titles (the AI's or the family's); a drawing without one shows its date.
  final Map<DrawingId, String> titles;

  /// The library ids of the figures on the current screen.
  final Set<String> onScreen;
  final FigureFilter filter;
  final ValueChanged<FigureFilter> onFilter;
  final ValueChanged<Figure> onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (drawing: drawingFilter, tag: tagFilter) = filter;
    final offered = [
      for (final f in figures)
        if ((drawingFilter == null || f.drawing == drawingFilter) &&
            (tagFilter == null ||
                f.tags.any((t) => t.toLowerCase() == tagFilter.toLowerCase())))
          f
    ];
    final drawingLabels = drawingChipLabels(context, drawings);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
            key: const ValueKey('stageSetFilter-all'),
            label: Text(l10n.composerAllDrawings),
            selected: drawingFilter == null && tagFilter == null,
            onSelected: (_) => onFilter((drawing: null, tag: null)),
          ),
          // A drawing by its title (else its date) and a thumbnail big enough to recognise it
          // (exploration U27).
          for (final drawing in drawings)
            ChoiceChip(
              key: ValueKey('stageSetFilter-${drawing.id.value}'),
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(
                    dimension: 48, child: DrawingThumbnail(drawing: drawing)),
                const SizedBox(width: 8),
                // Shrinks with an ellipsis where the panel is narrow (phone landscape beside a
                // notch).
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                        titles[drawing.id] ?? drawingLabels[drawing.id]!,
                        overflow: TextOverflow.ellipsis),
                  ),
                ),
              ]),
              selected: drawingFilter == drawing.id,
              onSelected: (_) => onFilter((drawing: drawing.id, tag: null)),
            ),
          for (final (:tag, count: _) in tags)
            ChoiceChip(
              key: ValueKey('stageSetFilter-tag-$tag'),
              avatar: const DrawnIcon(KIcons.tag, size: 24),
              label: Text(tag),
              selected: tagFilter == tag,
              onSelected: (_) => onFilter((drawing: null, tag: tag)),
            ),
        ]),
        const SizedBox(height: 8),
        if (figures.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(l10n.stageSetNoFigures,
                key: const ValueKey('stageSetNoFigures')),
          )
        else
          TileWrap(
            tileSize: FigureTile.size,
            itemCount: offered.length,
            itemBuilder: (context, i) {
              final figure = offered[i];
              return FigureTile(
                key: ValueKey('stageSetAdd-${figure.id.value}'),
                figure: figure,
                chosen: onScreen.contains(figure.id.value),
                onTap: () => onAdd(figure),
              );
            },
          ),
      ],
    );
  }
}
