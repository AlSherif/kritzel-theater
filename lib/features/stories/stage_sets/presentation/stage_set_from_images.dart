// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_drafts.dart';
import '../domain/stage_set_from_pictures_use_case.dart';
import 'stage_set_editor_screen.dart';
import 'item_links.dart';
import 'stage_set_from_image_screen.dart';
import 'stage_set_page.dart';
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
/// Saving in the editor ends on the saved stage set's page (plan item-pages-and-links, U28: a
/// flow ends on what it made), opened on top of that screen with a note "Stage set saved";
/// without [showPage] it returns there with the note only (the story maker, which goes on
/// writing on the stage set). Completes with the stage set
/// saved in the editor (the story maker writes on it, plan prompt-screen, Decision 2); null when
/// none was (cancelled, or [onePerPhoto]).
Future<StageSet?> makeStageSetFromImages(
    BuildContext context, List<DrawingId> images,
    {Map<DrawingId, DraftHint<FigureId>> hints = const {},
    bool onePerPhoto = false,
    bool showPage = true}) async {
  final navigator = Navigator.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final tidier = container.read(plateTidierProvider);
  final fromPictures = container.read(stageSetFromPicturesProvider);
  final l10n = AppLocalizations.of(context);
  final (:run, :capped) = draftRun(images, onePerPhoto: onePerPhoto);
  if (capped) {
    showNote(context, l10n.fromImagesCapped(StageSetLimits.maxScreens),
        key: const ValueKey('fromImagesCapped'));
  }
  final choices = <PlateChoice>[];
  Future<void> tidy(Iterable<PlateChoice> made) => tidier.deleteUnused([
        for (final choice in made)
          if (choice.plate.plate is ChosenRemoved) choice.plate.id.value,
      ]);
  var i = 0;
  while (i < run.length) {
    final previous = i < choices.length ? choices[i] : null;
    // This step's own values: the route builds its page again while it leaves (after the
    // loop has moved on), and must not read the loop's counter then.
    final step = i;
    final drawing = run[step];
    final choice = await navigator.push<PlateChoice>(themedRoute(
      (_) => StageSetFromImageScreen(
          drawing: drawing,
          current: previous?.plate.plate,
          preselected: hints[drawing]?.takenOut,
          progress: run.length > 1
              ? l10n.fromImageProgress(step + 1, run.length)
              : null),
    ));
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
  final drafts = fromPictures.draft(choices,
      hints: [for (final id in run.take(choices.length)) hints[id]],
      onePerPhoto: onePerPhoto,
      now: DateTime.now().toUtc());
  if (onePerPhoto) {
    final saved = await _saveEach(fromPictures, drafts);
    // The plates of stage sets that couldn't be saved are not used.
    await tidy([
      for (final (i, choice) in choices.indexed)
        if (!saved[i]) choice
    ]);
    final count = saved.where((s) => s).length;
    if (navigator.mounted) {
      showNote(
          _underOverlay(navigator),
          count == choices.length
              ? l10n.stageSetDraftsSaved(count)
              : l10n.actionFailed,
          key: const ValueKey('stageSetDraftsSaved'));
    }
    return null;
  }
  final draft = drafts.single;
  // The editor pops with the saved stage set (null: left without saving).
  final saved = await navigator.push<StageSet>(themedRoute(
    (_) => StageSetEditorScreen.fromImage(
      draft: draft,
      madePlates: {
        for (final choice in choices)
          if (choice.plate.plate is ChosenRemoved) choice.plate.id,
      },
    ),
  ));
  if (saved == null || !navigator.mounted) return saved;
  showNote(_underOverlay(navigator), l10n.stageSetSaved,
      key: const ValueKey('stageSetSaved'));
  if (showPage) {
    // The flow ends on what it made (U28): the stage set's page, with the app's doors when
    // they are wired. Not awaited: the caller has its stage set while the page is open.
    final item = ResourceRef(ResourceKind.stageSet, saved.id.value);
    final open = container.read(storiesItemLinksProvider).open;
    unawaited(open == null
        ? openStageSet(navigator.context, saved.id)
        : open(navigator.context, item));
  }
  return saved;
}

/// Saves each of [sets] and paints its flat images (as the editor's save does); per set whether
/// it was saved. A flat image that fails is painted again on first use.
Future<List<bool>> _saveEach(
    StageSetFromPictures fromPictures, List<StageSet> sets) async {
  final saved = <bool>[];
  for (final set in sets) {
    try {
      await fromPictures.save(set);
      saved.add(true);
    } on Object {
      saved.add(false);
    }
  }
  return saved;
}

/// "Make a stage set from these" after the AI scan (plan stage-set-drafts): the hints of the
/// analysed ones among [images] ([draftHints]), then [makeStageSetFromImages] with them. Built
/// on the device; no AI request. Completes as [makeStageSetFromImages] does.
Future<StageSet?> makeStageSetDrafts(
    BuildContext context, List<DrawingId> images,
    {required bool onePerPhoto, bool showPage = true}) async {
  final library = ProviderScope.containerOf(context, listen: false)
      .read(figureCatalogProvider);
  final Map<DrawingId, DraftHint<FigureId>> hints;
  try {
    hints = await draftHints(library, images);
  } on Object {
    if (context.mounted) {
      showNote(context, AppLocalizations.of(context).actionFailed);
    }
    return null;
  }
  if (!context.mounted) return null;
  return makeStageSetFromImages(context, images,
      hints: hints, onePerPhoto: onePerPhoto, showPage: showPage);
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

/// The context of the screen on top of [navigator]: a note lies on the overlay, which the
/// navigator's own context is above (the screen that started the flow may be gone by now).
BuildContext _underOverlay(NavigatorState navigator) {
  BuildContext? top;
  // Reads the route on top; `true` at once, so nothing is popped.
  navigator.popUntil((route) {
    top = route is ModalRoute ? route.subtreeContext : null;
    return true;
  });
  return top ?? navigator.context;
}
