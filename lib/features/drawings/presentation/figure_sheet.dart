// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import '../domain/metadata.dart';
import '../domain/tags.dart';
import 'figure_sprite.dart';
import 'library_widgets.dart' show typedNameLimit;
import 'role_tiles.dart';
import 'tag_editor.dart';

/// A figure's sheet in the library: its sprite, name, default role with "makes sounds" (the
/// starting values when it is placed in a stage set, ADR-0015 as amended; not for background
/// plates), the family's tags and up to three measured main colours with their words
/// (ADR-0014). The name is written when it is submitted or the sheet closes, the default role,
/// "makes sounds" and tags at every change. Choosing actor switches "makes sounds" on, fixed or
/// movable off ([defaultMakesSounds]), as in the stage set editor. A name the AI scan gave says
/// so until the family changes it; what the family sets here is theirs from then on (the AI
/// never overwrites it).
class FigureSheet extends StatefulWidget {
  const FigureSheet({
    super.key,
    required this.figure,
    required this.suggestions,
    required this.onRename,
    required this.onTags,
    required this.onDefaultRole,
    this.metadata,
  });

  final Figure figure;

  /// Tags in use in the library.
  final List<TagCount> suggestions;

  /// Writes a new name (`''` clears it).
  final Future<void> Function(String name) onRename;

  /// Writes new tags and returns them as stored.
  final Future<List<String>> Function(List<String> tags) onTags;

  /// Writes a new default role and "makes sounds".
  final Future<void> Function(DefaultRole role, bool makesSounds) onDefaultRole;

  /// The figure's metadata; its measured colours are shown once it completes.
  final Future<FigureMetadata?>? metadata;

  @override
  State<FigureSheet> createState() => _FigureSheetState();
}

class _FigureSheetState extends State<FigureSheet> {
  late final _name = TextEditingController(text: widget.figure.name ?? '');
  late String _savedName = widget.figure.name ?? '';
  late DefaultRole _role = widget.figure.defaultRole;
  late bool _makesSounds = widget.figure.makesSounds;
  // Counts role writes, so only the newest failed write is undone.
  var _roleWrites = 0;

  void _setRole(DefaultRole role, {bool? makesSounds}) {
    if (role == _role && (makesSounds ?? _makesSounds) == _makesSounds) {
      return;
    }
    final sounds = makesSounds ??
        (role == _role ? _makesSounds : defaultMakesSounds(role));
    final (previousRole, previousSounds) = (_role, _makesSounds);
    final write = ++_roleWrites;
    setState(() {
      _role = role;
      _makesSounds = sounds;
    });
    widget.onDefaultRole(role, sounds).catchError((Object _) {
      // A failed write shows the stored values again (unless a newer choice followed).
      if (!mounted || write != _roleWrites) return;
      setState(() {
        _role = previousRole;
        _makesSounds = previousSounds;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    });
  }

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
                message: figure.isPlate
                    ? l10n.figureBackgroundBadge
                    : roleLabel(l10n, _role),
                child: Icon(figure.isPlate ? Icons.wallpaper : roleIcon(_role),
                    key: const ValueKey('figureSheetRole'), size: 32),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('figureName'),
                  controller: _name,
                  maxLength: typedNameLimit(widget.figure.name),
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l10n.figureNameLabel,
                    hintText: figure.isPlate
                        ? l10n.figureBackgroundBadge
                        : roleLabel(l10n, _role),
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
          // The AI scan's name, until the family types their own (plan ai-scan).
          if (figure.namedByAi)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _name,
              builder: (context, value, _) => value.text.trim() == figure.name
                  ? Padding(
                      padding: const EdgeInsets.only(left: 44),
                      child: Text(l10n.figureNamedByAi,
                          key: const ValueKey('figureNamedByAi'),
                          style: Theme.of(context).textTheme.bodySmall),
                    )
                  : const SizedBox.shrink(),
            ),
          if (!figure.isPlate) ...[
            const SizedBox(height: 4),
            Text(l10n.figureDefaultRoleHint,
                key: const ValueKey('figureDefaultRoleHint'),
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            DefaultRoleTiles(role: _role, onChanged: _setRole),
            SwitchListTile(
              key: const ValueKey('figureMakesSounds'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              minTileHeight: 56,
              title: Text(l10n.stageSetMakesSounds),
              secondary: const Icon(Icons.record_voice_over),
              value: _makesSounds,
              onChanged: (on) => _setRole(_role, makesSounds: on),
            ),
          ],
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
