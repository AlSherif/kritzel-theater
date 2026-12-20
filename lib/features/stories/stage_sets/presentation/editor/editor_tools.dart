// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';

/// A note at the top of the editor's panel (missing figures, a missing plate, too many roles).
class EditorNote extends StatelessWidget {
  const EditorNote(this.text, {super.key, required this.textKey});

  final String text;

  /// The key of the note's text (what tests find).
  final String textKey;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: 8),
          Expanded(child: Text(text, key: ValueKey(textKey))),
        ]),
      );
}

/// The selected figure's tools: to front, to back, remove; disabled without a selection
/// (a null callback).
class FigureTools extends StatelessWidget {
  const FigureTools(
      {super.key,
      required this.onFront,
      required this.onBack,
      required this.onRemove});

  final VoidCallback? onFront;
  final VoidCallback? onBack;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      OutlinedButton.icon(
        key: const ValueKey('stageSetFront'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onFront,
        icon: const Icon(Icons.flip_to_front),
        label: Text(l10n.composerFront),
      ),
      OutlinedButton.icon(
        key: const ValueKey('stageSetBack'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onBack,
        icon: const Icon(Icons.flip_to_back),
        label: Text(l10n.composerBack),
      ),
      OutlinedButton.icon(
        key: const ValueKey('stageSetRemove'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onRemove,
        icon: const Icon(Icons.remove_circle_outline),
        label: Text(l10n.composerRemove),
      ),
    ]);
  }
}

/// The current screen's tools on a path of several: move it earlier or later, delete it.
class ScreenTools extends StatelessWidget {
  const ScreenTools(
      {super.key,
      required this.onEarlier,
      required this.onLater,
      required this.onDelete});

  final VoidCallback? onEarlier;
  final VoidCallback? onLater;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      OutlinedButton.icon(
        key: const ValueKey('stageSetMoveEarlier'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onEarlier,
        icon: const Icon(Icons.arrow_back),
        label: Text(l10n.stageSetMoveEarlier),
      ),
      OutlinedButton.icon(
        key: const ValueKey('stageSetMoveLater'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onLater,
        icon: const Icon(Icons.arrow_forward),
        label: Text(l10n.stageSetMoveLater),
      ),
      OutlinedButton.icon(
        key: const ValueKey('stageSetDeleteScreen'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline),
        label: Text(l10n.stageSetDeleteScreen),
      ),
    ]);
  }
}
