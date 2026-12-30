// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiTextLanguageOf;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../library/library.dart';
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../../writing/writing.dart';
import 'maker_providers.dart';
import 'story_maker_screen.dart';
import 'story_review_screen.dart';

/// The ways into the writer (plan prompt-screen, Decision 1: one screen, four doors). The
/// library's tabs don't use `maker` (the Stories and Stage sets tabs are other parts, the
/// Figures and Images tabs another module): the composition root passes these to them.

/// "Make a story" (the Stories tab, a stage set, picked figures, a picture): opens the maker
/// pre-filled, in the app's language. Each picture first becomes a stage set (Decision 2): one
/// with stage sets offers them ("Make a new stage set" too); one without, or "new", opens the
/// existing "stage set from an image" flow (pre-filled with the AI's drafts when it was
/// analysed); the stage set saved there is used. Leaving that flow without saving opens nothing.
/// A [prompt] pre-fills the idea; the library switch starts as given ([withLibrary]) or as the
/// family left it last time on this device (plan story-types-b-c).
Future<void> openStoryMaker(BuildContext context,
    {List<StageSetId> stageSets = const [],
    List<DrawingId> pictures = const [],
    List<FigureId> figures = const [],
    String prompt = '',
    bool? withLibrary}) async {
  final navigator = Navigator.of(context);
  final language = aiTextLanguageOf(context);
  final choices = ProviderScope.containerOf(context, listen: false)
      .read(createStoryChoicesProvider);
  final sets = [...stageSets];
  for (final picture in pictures) {
    if (!context.mounted) return;
    final set = await _stageSetOf(context, picture);
    if (set == null) return;
    if (!sets.contains(set)) sets.add(set);
  }
  final library = withLibrary ?? await choices.withLibrary(StoryMaking.picks);
  final everyone = await choices.everyonePlays(StoryMaking.picks);
  await navigator.push(MaterialPageRoute<void>(
    builder: (_) => StoryMakerScreen(
      inputs: MakerInputs(
        stageSets: sets,
        figures: [for (final f in figures) FigureRef(f.value)],
        pictures: [for (final p in pictures) DrawingRef(p.value)],
        prompt: prompt,
        language: language,
        withLibrary: library,
        everyonePlays: everyone,
      ),
    ),
  ));
}

/// The stage set the story plays on for [picture] (Decision 2); null when the family left.
Future<StageSetId?> _stageSetOf(BuildContext context, DrawingId picture) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final List<StageSet> made;
  final Map<FigureId, Figure> figures;
  try {
    figures = {
      for (final f in await container
          .read(figureCatalogProvider)
          .figures(withPlates: true))
        f.id: f
    };
    made = stageSetsShowing(picture,
        await container.read(stageSetLibraryProvider).stageSets(), figures);
  } on Object {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    }
    return null;
  }
  if (!context.mounted) return null;
  if (made.isNotEmpty) {
    final l10n = AppLocalizations.of(context);
    final choice = await showFullSheet<String>(
      context,
      closeKey: 'makerPictureClose',
      builder: (context) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(l10n.makerPictureStageSets,
                  key: const ValueKey('makerPictureStageSets'),
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            for (final set in made)
              ListTile(
                key: ValueKey('makerUseStageSet-${set.id.value}'),
                minTileHeight: 80,
                leading: SizedBox(
                  width: 96,
                  child: AspectRatio(
                    aspectRatio: StageFrame.aspectRatio,
                    child: StageSetCanvas(
                        screen: set.screens.first, figures: figures),
                  ),
                ),
                title: Text(set.title ?? l10n.stageSetUnnamed),
                onTap: () => Navigator.of(context).pop(set.id.value),
              ),
            ListTile(
              key: const ValueKey('makerNewStageSet'),
              minTileHeight: 64,
              leading: const Icon(Icons.add, size: 32),
              title: Text(l10n.makerPictureNewStageSet),
              onTap: () => Navigator.of(context).pop(''),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return null;
    if (choice.isNotEmpty) return StageSetId(choice);
    if (!context.mounted) return null;
  }
  return (await makeStageSetDrafts(context, [picture],
          onePerPhoto: false, showPage: false))
      ?.id;
}

/// Opens the stored draft [id] in the review where the family left it (the Stories tab).
Future<void> openStoryDraft(BuildContext context, StoryId id) async {
  final library = ProviderScope.containerOf(context, listen: false)
      .read(storyLibraryProvider);
  final Story? story;
  try {
    story = await library.story(id);
  } on Object {
    if (context.mounted) _failed(context);
    return;
  }
  if (story == null || !context.mounted) return;
  await openStoryInReview(context, story);
}

/// "Make a new story from this" on story [id] (Decision 12): a new draft based on it, opened in
/// the review; the original stays as it is.
Future<void> makeNewStoryFrom(BuildContext context, StoryId id) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final library = container.read(storyLibraryProvider);
  Story? copy;
  try {
    final story = await library.story(id);
    if (story == null) return;
    copy = await container.read(writeStoryProvider).newVersion(story);
  } on Object {
    copy = null;
  }
  if (!context.mounted) return;
  if (copy == null) {
    _failed(context);
    return;
  }
  await openStoryInReview(context, copy);
}

void _failed(BuildContext context) =>
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
