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
/// plate with its taken-out parts, joined by ways to the right. Back on an image returns to the
/// one before with its choice preselected (a replaced plate is deleted); back on the first
/// cancels the run and deletes the [ChosenRemoved] plates made in it, unless in use.
Future<void> makeStageSetFromImages(
    BuildContext context, List<DrawingId> images) async {
  final navigator = Navigator.of(context);
  final tidier = ProviderScope.containerOf(context, listen: false)
      .read(plateTidierProvider);
  final l10n = AppLocalizations.of(context);
  final run = images.take(StageSetLimits.maxScreens).toList();
  final choices = <PlateChoice>[];
  Future<void> tidy(Iterable<PlateChoice> made) => tidier.deleteUnused([
        for (final choice in made)
          if (choice.plate.plate is ChosenRemoved) choice.plate.id.value,
      ]);
  var i = 0;
  while (i < run.length) {
    final previous = i < choices.length ? choices[i] : null;
    final choice = await navigator.push<PlateChoice>(MaterialPageRoute(
        builder: (_) => StageSetFromImageScreen(
            drawing: run[i],
            current: previous?.plate.plate,
            progress: run.length > 1
                ? l10n.fromImageProgress(i + 1, run.length)
                : null)));
    if (!navigator.mounted) {
      await tidy([...choices, if (choice != null) choice]);
      return;
    }
    if (choice == null) {
      if (i == 0) {
        await tidy(choices);
        return;
      }
      i--;
      continue;
    }
    if (previous == null) {
      choices.add(choice);
    } else {
      choices[i] = choice;
      if (previous.plate.id != choice.plate.id) await tidy([previous]);
    }
    i++;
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
