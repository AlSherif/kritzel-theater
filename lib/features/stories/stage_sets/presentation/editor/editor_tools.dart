// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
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
          const DrawnIcon(KIcons.info, size: 24),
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
      KritzelButton(
        key: const ValueKey('stageSetFront'),
        rank: ActionRank.secondary,
        onPressed: onFront,
        icon: KIcons.toFront,
        label: l10n.composerFront,
      ),
      KritzelButton(
        key: const ValueKey('stageSetBack'),
        rank: ActionRank.secondary,
        onPressed: onBack,
        icon: KIcons.toBack,
        label: l10n.composerBack,
      ),
      KritzelButton(
        key: const ValueKey('stageSetRemove'),
        rank: ActionRank.secondary,
        onPressed: onRemove,
        icon: KIcons.takeOut,
        label: l10n.composerRemove,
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
      KritzelButton(
        key: const ValueKey('stageSetMoveEarlier'),
        rank: ActionRank.secondary,
        onPressed: onEarlier,
        icon: KIcons.back,
        label: l10n.stageSetMoveEarlier,
      ),
      KritzelButton(
        key: const ValueKey('stageSetMoveLater'),
        rank: ActionRank.secondary,
        onPressed: onLater,
        icon: KIcons.forward,
        label: l10n.stageSetMoveLater,
      ),
      KritzelButton(
        key: const ValueKey('stageSetDeleteScreen'),
        rank: ActionRank.secondary,
        onPressed: onDelete,
        icon: KIcons.delete,
        label: l10n.stageSetDeleteScreen,
      ),
    ]);
  }
}
