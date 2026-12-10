// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import '../domain/metadata.dart';
import '../domain/tags.dart';
import 'figure_sprite.dart';
import 'role_tiles.dart';
import 'tag_editor.dart';

/// A figure's sheet in the library: its sprite, suggested role, name, the family's tags and up
/// to three measured main colours with their words (ADR-0014). The name is written when it is
/// submitted or the sheet closes, tags at every change.
class FigureSheet extends StatefulWidget {
  const FigureSheet({
    super.key,
    required this.figure,
    required this.suggestions,
    required this.onRename,
    required this.onTags,
    this.metadata,
  });

  final Figure figure;

  /// Tags in use in the library.
  final List<TagCount> suggestions;

  /// Writes a new name (`''` clears it).
  final Future<void> Function(String name) onRename;

  /// Writes new tags and returns them as stored.
  final Future<List<String>> Function(List<String> tags) onTags;

  /// The figure's metadata; its measured colours are shown once it completes.
  final Future<FigureMetadata?>? metadata;

  @override
  State<FigureSheet> createState() => _FigureSheetState();
}

class _FigureSheetState extends State<FigureSheet> {
  late final _name = TextEditingController(text: widget.figure.name ?? '');
  late String _savedName = widget.figure.name ?? '';

  void _saveName() {
    final name = _name.text.trim();
    if (name == _savedName.trim()) return;
    _savedName = name;
    widget.onRename(name);
  }

  @override
  void dispose() {
    // Closing the sheet keeps a typed name.
    _saveName();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figure = widget.figure;
    return SingleChildScrollView(
      key: const ValueKey('figureSheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 160, child: FigureSprite(figure: figure.id)),
          const SizedBox(height: 12),
          Row(
            children: [
              Tooltip(
                message: roleLabel(l10n, figure.role),
                child: Icon(roleIcon(figure.role),
                    key: const ValueKey('figureSheetRole'), size: 32),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('figureName'),
                  controller: _name,
                  maxLength: FigureLimits.maxNameLength,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l10n.figureNameLabel,
                    hintText: roleLabel(l10n, figure.role),
                  ),
                  onSubmitted: (_) => _saveName(),
                  onTapOutside: (_) {
                    _saveName();
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
                ),
              ),
            ],
          ),
          FutureBuilder<FigureMetadata?>(
            future: widget.metadata,
            builder: (context, snapshot) => switch (snapshot.data?.measured) {
              MeasuredLook(:final colours) when colours.isNotEmpty =>
                ColourSwatches(colours: colours),
              _ => const SizedBox.shrink(),
            },
          ),
          const SizedBox(height: 8),
          TagEditor(
            tags: figure.tags,
            suggestions: widget.suggestions,
            onChanged: widget.onTags,
          ),
        ],
      ),
    );
  }
}

/// Up to three colour swatches, each with its localized colour word.
class ColourSwatches extends StatelessWidget {
  const ColourSwatches({super.key, required this.colours});

  final List<ColourShare> colours;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      key: const ValueKey('figureColours'),
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        label: l10n.figureColours,
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.figureColours, style: textTheme.titleSmall),
            for (final (i, colour) in colours.take(maxMainColours).indexed)
              Row(
                key: ValueKey('figureColour-$i'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(colour.argb),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Theme.of(context).colorScheme.outline),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(colourWordLabel(l10n, colour.word),
                      style: textTheme.bodyLarge),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// The localized colour word.
String colourWordLabel(AppLocalizations l10n, ColourWord word) =>
    switch (word) {
      ColourWord.red => l10n.colourRed,
      ColourWord.orange => l10n.colourOrange,
      ColourWord.yellow => l10n.colourYellow,
      ColourWord.green => l10n.colourGreen,
      ColourWord.blue => l10n.colourBlue,
      ColourWord.purple => l10n.colourPurple,
      ColourWord.pink => l10n.colourPink,
      ColourWord.brown => l10n.colourBrown,
      ColourWord.black => l10n.colourBlack,
      ColourWord.grey => l10n.colourGrey,
      ColourWord.white => l10n.colourWhite,
    };
