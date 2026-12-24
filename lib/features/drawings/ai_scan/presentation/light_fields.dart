// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, TagCategory, TagSet;

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/field_row.dart';
import '../../library/library.dart';
import 'ai_labels.dart';

/// Writes [tags] as the family's change of the light or glow field [row] (`light`, `glow`);
/// [redo]: the AI's words put back.
typedef LightTagsChanged = void Function(TagSet tags,
    {required String row, bool redo});

/// A figure's light and glow fields (plan glow-tags, Decisions 1, 3 and 9), shared by the AI
/// results and the library's figure sheet through `FigureFields`: what kind of light the figure
/// is (one word of [TagCategory.lightsource]) and, once it is one, how it glows (`optional`: only
/// when the story says so, and one colour hint of [TagCategory.glow]). Both are words of the
/// figure's tags, so an edit is the family's edit of the tags; tapping a chosen word again
/// clears it. A word the AI wrote outside the lists shows as written, chosen, and can be
/// cleared. Each row offers the undo back to its words before the AI ([applied]) and the redo
/// back to the AI's, by the tags field's rule ([AppliedFigure.canUndoTags]); [redone] holds the
/// rows whose last change was a redo.
class LightFields extends StatelessWidget {
  const LightFields({
    super.key,
    required this.tags,
    required this.onChanged,
    this.description,
    this.applied,
    this.redone = const {},
  });

  /// The rows, by id, and the category each edits.
  static const rows = {
    'light': TagCategory.lightsource,
    'glow': TagCategory.glow
  };

  final TagSet tags;
  final LightTagsChanged onChanged;

  /// The figure's description as shown (for the undo).
  final FigureDescription? description;

  /// What the AI last set on the figure (null: no undo).
  final AppliedFigure? applied;
  final Set<String> redone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = tags.words[TagCategory.lightsource] ?? const <String>[];
    final glow = tags.words[TagCategory.glow] ?? const <String>[];
    return Column(
      key: const ValueKey('lightFields'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _row(context, l10n, 'light', [
          for (final word in _shown(TagCategory.lightsource, light))
            _chip(context, l10n, TagCategory.lightsource, word,
                selected: light.contains(word),
                onSelected: (on) => _write(
                    TagCategory.lightsource,
                    'light',
                    on
                        ? [word]
                        : [
                            for (final w in light)
                              if (w != word) w
                          ])),
        ]),
        // How it glows matters once it is a light (or still holds glow words to clear).
        if (light.isNotEmpty || glow.isNotEmpty)
          _row(context, l10n, 'glow', [
            for (final word in _shown(TagCategory.glow, glow))
              _chip(context, l10n, TagCategory.glow, word,
                  selected: glow.contains(word),
                  onSelected: (on) => _write(TagCategory.glow, 'glow', [
                        // `optional` goes with one colour hint: a hint replaces the others.
                        for (final w in glow)
                          if (w != word &&
                              (!on ||
                                  word == LightTags.optionalWord ||
                                  w == LightTags.optionalWord))
                            w,
                        if (on) word,
                      ])),
          ]),
      ],
    );
  }

  /// The fixed words of [category], then the words of [words] outside the list (as written).
  static List<String> _shown(TagCategory category, List<String> words) => [
        ...?category.fixedWords,
        for (final word in words)
          if (category.fixedWordOf(word) == null) word,
      ];

  void _write(TagCategory category, String row, List<String> words) =>
      onChanged(tags.withCategoriesFrom(TagSet({category: words}), [category]),
          row: row);

  Widget _row(BuildContext context, AppLocalizations l10n, String id,
      List<Widget> chips) {
    final categories = [rows[id]!];
    final applied = this.applied;
    final description = this.description;
    return FieldRow(
      id: id,
      label: tagCategoryLabel(l10n, rows[id]!),
      onUndo: applied != null &&
              description != null &&
              applied.canUndoTags(description, categories,
                  afterRedo: redone.contains(id))
          ? () => onChanged(applied.undoneTags(description, categories).tags,
              row: id)
          : null,
      onRedo: applied != null &&
              description != null &&
              applied.canRedoTags(description, categories)
          ? () => onChanged(applied.redoneTags(description, categories).tags,
              row: id, redo: true)
          : null,
      child: Wrap(spacing: 8, runSpacing: 8, children: chips),
    );
  }

  Widget _chip(BuildContext context, AppLocalizations l10n,
          TagCategory category, String word,
          {required bool selected, required ValueChanged<bool> onSelected}) =>
      ChoiceChip(
        key: ValueKey('${category.name}-$word'),
        label: Text(tagWordLabel(l10n, category, word),
            style: Theme.of(context).textTheme.titleSmall),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        selected: selected,
        onSelected: onSelected,
      );
}
