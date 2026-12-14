// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';
import 'stage_set_editor_screen.dart';
import 'stage_set_from_image_screen.dart';
import 'stories_providers.dart';

/// "Make a stage set" from one or several images (ADR-0015, plan add-scene-dialog): runs
/// [StageSetFromImageScreen] once per image in order (at most [StageSetLimits.maxScreens]),
/// then opens the editor on a new, unsaved stage set with one scene per image, each on its
/// plate with its taken-out parts, joined by ways to the right. Back on any image cancels the
/// whole run and deletes the [ChosenRemoved] plates made in it, unless in use.
Future<void> makeStageSetFromImages(
    BuildContext context, List<DrawingId> images) async {
  final navigator = Navigator.of(context);
  final tidier = ProviderScope.containerOf(context, listen: false)
      .read(plateTidierProvider);
  final l10n = AppLocalizations.of(context);
  final run = images.take(StageSetLimits.maxScreens).toList();
  final choices = <PlateChoice>[];
  Future<void> cancel() => tidier.deleteUnused([
        for (final choice in choices)
          if (choice.plate.plate is ChosenRemoved) choice.plate.id.value,
      ]);
  for (var i = 0; i < run.length; i++) {
    final choice = await navigator.push<PlateChoice>(MaterialPageRoute(
        builder: (_) => StageSetFromImageScreen(
            drawing: run[i],
            progress: run.length > 1
                ? l10n.fromImageProgress(i + 1, run.length)
                : null)));
    if (choice == null || !navigator.mounted) {
      if (choice != null) choices.add(choice);
      await cancel();
      return;
    }
    choices.add(choice);
  }
  if (choices.isEmpty) return;
  final now = DateTime.now().toUtc();
  final draft = StageSet(
    id: StageSetId(newStageSetId()),
    screens: [
      for (final (i, choice) in choices.indexed)
        StageScreen(
          base: PlateScreenBase(FigureRef(choice.plate.id.value)),
          figures: choice.parts,
          way: i == 0 ? null : ScreenWay(toward: ScreenDirection.right),
        ),
    ],
    createdAt: now,
    updatedAt: now,
  );
  await navigator.push(MaterialPageRoute<void>(
    builder: (_) => StageSetEditorScreen.fromImage(
      draft: draft,
      madePlates: {
        for (final choice in choices)
          if (choice.plate.plate is ChosenRemoved) choice.plate.id,
      },
    ),
  ));
}
