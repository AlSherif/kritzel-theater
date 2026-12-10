// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import '../domain/tags.dart';
import 'figure_sprite.dart';
import 'role_tiles.dart';
import 'tag_editor.dart';

/// A figure's sheet in the library: its sprite, suggested role, name and the family's tags.
/// The name is written when it is submitted or the sheet closes, tags at every change.
class FigureSheet extends StatefulWidget {
  const FigureSheet({
    super.key,
    required this.figure,
    required this.suggestions,
    required this.onRename,
    required this.onTags,
  });

  final Figure figure;

  /// Tags in use in the library.
  final List<TagCount> suggestions;

  /// Writes a new name (`''` clears it).
  final Future<void> Function(String name) onRename;

  /// Writes new tags and returns them as stored.
  final Future<List<String>> Function(List<String> tags) onTags;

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
