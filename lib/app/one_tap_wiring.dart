// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/themes/themes.dart'
    show PaperScreen, themedRoute;
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/drawings/drawings.dart'
    show
        DrawingId,
        FindNotifier,
        ImagesTab,
        picturesFindProvider,
        picturesInOneTapProvider,
        storyInOneTapProvider;
import '../features/stories/stories.dart'
    show
        PickForOneTap,
        StageSetId,
        StageSetLimits,
        StageSetsTab,
        oneTapPicturesProvider,
        oneTapRunningProvider,
        pickForOneTapOverrides,
        stageSetOneTapProvider,
        stageSetsFindProvider;
import 'item_links.dart' show libraryDoorsProvider;

/// Wires "Story in one tap" from anywhere (plan one-tap-from-anywhere): the doors on a
/// picture's page, the Pictures tab's pick bar, the end of a scan and a stage set's page
/// follow the library's story doors (none on a trip from the story maker, whose rules are
/// `stories`'), the pictures a run works on are known to `drawings`, whose pages hold back
/// deleting and cutting more meanwhile, and "From my pictures" and "From a stage set" pick in the library's own tabs
/// ([pickPicturesForOneTap], [pickStageSetForOneTap]; Decision 9: no second picker). Part of
/// `appOverrides()`.
List<Override> oneTapOverrides() => [
      // None while a run goes on: its rows open these pages, and a second run on the same
      // picture would look and cut twice.
      storyInOneTapProvider.overrideWith((ref) =>
          ref.watch(oneTapRunningProvider)
              ? null
              : ref.watch(libraryDoorsProvider).oneTapFromPictures),
      stageSetOneTapProvider.overrideWith((ref) =>
          ref.watch(oneTapRunningProvider)
              ? null
              : ref.watch(libraryDoorsProvider).oneTapOnStageSet),
      // The pages and the tab hold back "Delete" and "Cut more" for these.
      picturesInOneTapProvider
          .overrideWith((ref) => ref.watch(oneTapPicturesProvider)),
      ...pickForOneTapOverrides(const PickForOneTap(
          pictures: pickPicturesForOneTap, stageSet: pickStageSetForOneTap)),
    ];

/// "From my pictures": the library's Pictures tab in its picker form, with its own search,
/// filters and sorting (what the family set in the library stays as it is); completes with the
/// picked pictures, or null when the family went back.
Future<List<DrawingId>?> pickPicturesForOneTap(BuildContext context) =>
    Navigator.of(context)
        .push(themedRoute<List<DrawingId>>((_) => ProviderScope(
              overrides: [picturesFindProvider.overrideWith(FindNotifier.new)],
              child: Builder(
                builder: (context) => _PickScreen(
                  key: const ValueKey('oneTapPickPictures'),
                  title: AppLocalizations.of(context)
                      .oneTapPickPicturesTitle(StageSetLimits.maxScreens),
                  child: ImagesTab(
                      maxImagesPerStageSet: StageSetLimits.maxScreens,
                      pickForStory: (context, pictures) =>
                          Navigator.of(context).pop(pictures)),
                ),
              ),
            )));

/// "From a stage set": the library's Stage sets tab in its picker form; completes with the
/// picked stage set, or null when the family went back.
Future<StageSetId?> pickStageSetForOneTap(BuildContext context) =>
    Navigator.of(context).push(themedRoute<StageSetId>((_) => ProviderScope(
          overrides: [stageSetsFindProvider.overrideWith(FindNotifier.new)],
          child: Builder(
            builder: (context) => _PickScreen(
              key: const ValueKey('oneTapPickStageSet'),
              title: AppLocalizations.of(context).oneTapPickStageSetTitle,
              child: StageSetsTab(
                  pickForStory: (context, stageSet) =>
                      Navigator.of(context).pop(stageSet)),
            ),
          ),
        )));

/// One library tab alone on a screen, to pick from.
class _PickScreen extends StatelessWidget {
  const _PickScreen({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => PaperScreen(
      title: title, screenId: 'oneTapPick', pictures: true, body: child);
}
