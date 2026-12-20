// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_drafts.dart';
import 'stage_set_editor_screen.dart';
import 'stage_set_from_image_screen.dart';
import 'stage_sets_providers.dart';

/// "Make a stage set" from one or several images (ADR-0015, plan add-scene-dialog): runs
/// [StageSetFromImageScreen] once per image in order (the images [draftRun] takes: at most
/// [StageSetLimits.maxScreens], a note says so; with [onePerPhoto] all of them),
/// then opens the editor on a new, unsaved stage set with one scene per image, each on its
/// plate with its taken-out parts, joined by ways to the right. Back on an image returns to the
/// one before with its choice preselected (a replaced plate is deleted); back on the first
/// cancels the run and deletes the [ChosenRemoved] plates made in it, unless in use.
///
/// A draft from the AI scan (plan stage-set-drafts) passes [hints]: an image with a hint starts
/// with its [DraftHint.takenOut] parts taken out, and the stage set gets the first hinted title
/// and setting ([draftTitleAndSetting]). With [onePerPhoto] every image becomes a stage set of its own with its own title
/// and setting, saved at once without the editor (Decision 2); a note says how many.
///
/// Everything opens on top of the screen the flow started from, and discarding returns there.
/// Saving in the editor returns there too, with a note "Stage set saved" whose "Open" opens the
/// saved stage set in the editor (plan exploration-fixes, U28). Completes with the stage set
/// saved in the editor (the story maker writes on it, plan prompt-screen, Decision 2); null when
/// none was (cancelled, or [onePerPhoto]).
Future<StageSet?> makeStageSetFromImages(
    BuildContext context, List<DrawingId> images,
    {Map<DrawingId, DraftHint<FigureId>> hints = const {},
    bool onePerPhoto = false}) async {
  final navigator = Navigator.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final tidier = container.read(plateTidierProvider);
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final (:run, :capped) = draftRun(images, onePerPhoto: onePerPhoto);
  if (capped) {
    messenger?.showSnackBar(SnackBar(
        key: const ValueKey('fromImagesCapped'),
        content: Text(l10n.fromImagesCapped(StageSetLimits.maxScreens))));
  }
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
            preselected: hints[run[i]]?.takenOut,
            progress: run.length > 1
                ? l10n.fromImageProgress(i + 1, run.length)
                : null)));
    if (!navigator.mounted) {
      await tidy([...choices, if (choice != null) choice]);
      return null;
    }
    if (choice == null) {
      if (i == 0) {
        await tidy(choices);
        return null;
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
  if (choices.isEmpty) return null;
  final now = DateTime.now().toUtc();
  StageScreen screenOf(PlateChoice choice, {required bool first}) =>
      StageScreen(
        base: PlateScreenBase(FigureRef(choice.plate.id.value)),
        figures: choice.parts,
        way: first ? null : ScreenWay(toward: ScreenDirection.right),
      );
  if (onePerPhoto) {
    final saved = await _saveEach(container, [
      for (final (i, choice) in choices.indexed)
        StageSet(
          id: StageSetId(newStageSetId()),
          title: hints[run[i]]?.title,
          setting: hints[run[i]]?.setting,
          screens: [screenOf(choice, first: true)],
          createdAt: now,
          updatedAt: now,
        ),
    ]);
    // The plates of stage sets that couldn't be saved are not used.
    await tidy([
      for (final (i, choice) in choices.indexed)
        if (!saved[i]) choice
    ]);
    final count = saved.where((s) => s).length;
    messenger?.showSnackBar(SnackBar(
        key: const ValueKey('stageSetDraftsSaved'),
        content: Text(count == choices.length
            ? l10n.stageSetDraftsSaved(count)
            : l10n.actionFailed)));
    return null;
  }
  final (:title, :setting) =
      draftTitleAndSetting([for (final id in run) hints[id]]);
  final draft = StageSet(
    id: StageSetId(newStageSetId()),
    title: title,
    setting: setting,
    screens: [
      for (final (i, choice) in choices.indexed)
        screenOf(choice, first: i == 0),
    ],
    createdAt: now,
    updatedAt: now,
  );
  // The editor pops with the saved stage set (null: left without saving).
  final saved = await navigator.push<StageSet>(MaterialPageRoute(
    builder: (_) => StageSetEditorScreen.fromImage(
      draft: draft,
      madePlates: {
        for (final choice in choices)
          if (choice.plate.plate is ChosenRemoved) choice.plate.id,
      },
    ),
  ));
  if (saved == null || !navigator.mounted) return saved;
  final library = container.read(stageSetLibraryProvider);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      key: const ValueKey('stageSetSaved'),
      content: Text(l10n.stageSetSaved),
      action: SnackBarAction(
        key: const ValueKey('stageSetSavedOpen'),
        label: l10n.stageSetSavedOpen,
        onPressed: () async {
          // As stored now (it may have changed meanwhile); gone: nothing to open.
          final current = await library.stageSet(saved.id);
          if (current == null || !navigator.mounted) return;
          await navigator.push(MaterialPageRoute<void>(
              builder: (_) => StageSetEditorScreen(stageSet: current)));
        },
      ),
    ));
  return saved;
}

/// Saves each of [sets] and paints its flat images (as the editor's save does); per set whether
/// it was saved. A flat image that fails is painted again on first use.
Future<List<bool>> _saveEach(
    ProviderContainer container, List<StageSet> sets) async {
  final library = container.read(stageSetLibraryProvider);
  final flats = container.read(stageSetFlatsProvider);
  final saved = <bool>[];
  for (final set in sets) {
    final StageSet stored;
    try {
      stored = await library.save(set);
    } on Object {
      saved.add(false);
      continue;
    }
    saved.add(true);
    for (final screen in stored.screens) {
      for (final paint in [flats.flatOf, flats.tileFlatOf]) {
        try {
          await paint(stored.id, screen);
        } on Object {
          // Painted again on first use.
        }
      }
    }
  }
  return saved;
}

/// "Make a stage set from these" after the AI scan (plan stage-set-drafts): the hints of the
/// analysed ones among [images] ([draftHints]), then [makeStageSetFromImages] with them. Built
/// on the device; no AI request. Completes as [makeStageSetFromImages] does.
Future<StageSet?> makeStageSetDrafts(
    BuildContext context, List<DrawingId> images,
    {required bool onePerPhoto}) async {
  final library = ProviderScope.containerOf(context, listen: false)
      .read(figureCatalogProvider);
  final Map<DrawingId, DraftHint<FigureId>> hints;
  try {
    hints = await draftHints(library, images);
  } on Object {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    }
    return null;
  }
  if (!context.mounted) return null;
  return makeStageSetFromImages(context, images,
      hints: hints, onePerPhoto: onePerPhoto);
}

/// The draft hints of the analysed ones among [images] ([draftHintOf]): read from the library,
/// the cut-outs (no background plates) with whether their default role is fixed, and the
/// description's stage set title and setting. An image that wasn't analysed gets none (it starts
/// as without the AI).
Future<Map<DrawingId, DraftHint<FigureId>>> draftHints(
    FigureCatalog library, List<DrawingId> images) async {
  final hints = <DrawingId, DraftHint<FigureId>>{};
  for (final id in images) {
    final drawing = await library.drawing(id);
    if (drawing == null) continue;
    final analysed = drawing.analysedAt != null;
    final description =
        analysed ? (await library.drawingMetadata(id))?.description : null;
    final hint = draftHintOf(
      analysed: analysed,
      cutOuts: analysed
          ? [
              for (final f in await library.figures(drawing: id))
                (id: f.id, fixed: f.defaultRole == DefaultRole.fixed),
            ]
          : const <DraftCutOut<FigureId>>[],
      title: description?.stageSetTitle,
      setting: description?.setting,
    );
    if (hint != null) hints[id] = hint;
  }
  return hints;
}
