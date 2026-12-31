// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';

/// The editor's heading actions: "Play through" (the waiting mark while [playing]) and "Save"
/// (the waiting mark while [saving]); a null callback disables its button. "Save" is the
/// screen's labelled action (`PaperScreen.roomyActions`).
({Widget playThrough, Widget save}) editorActions(BuildContext context,
    {required VoidCallback? onPlayThrough,
    required bool playing,
    required VoidCallback? onSave,
    required bool saving}) {
  final l10n = AppLocalizations.of(context);
  return (
    playThrough: IconAction(
      key: const ValueKey('stageSetPlayThrough'),
      busy: playing,
      icon: KIcons.storyPlay,
      label: l10n.stageSetPlayThrough,
      size: 34,
      target: 56,
      onPressed: onPlayThrough,
    ),
    save: KritzelButton(
      key: const ValueKey('stageSetSave'),
      onPressed: onSave,
      busy: saving,
      icon: KIcons.done,
      label: l10n.composerSave,
    ),
  );
}
