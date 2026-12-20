// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';

/// The editor's app bar actions: "Play through" (a spinner while [playing]) and "Save" (a
/// spinner while [saving]); a null callback disables its button.
List<Widget> editorActions(BuildContext context,
    {required VoidCallback? onPlayThrough,
    required bool playing,
    required VoidCallback? onSave,
    required bool saving}) {
  final l10n = AppLocalizations.of(context);
  return [
    IconButton(
      key: const ValueKey('stageSetPlayThrough'),
      iconSize: 32,
      constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
      tooltip: l10n.stageSetPlayThrough,
      onPressed: onPlayThrough,
      icon: playing
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                  key: ValueKey('stageSetPlaying'), strokeWidth: 2))
          : const Icon(Icons.play_circle),
    ),
    Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilledButton.icon(
        key: const ValueKey('stageSetSave'),
        style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onSave,
        icon: saving
            ? const SizedBox.square(
                dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.check),
        label: Text(l10n.composerSave),
      ),
    ),
  ];
}
