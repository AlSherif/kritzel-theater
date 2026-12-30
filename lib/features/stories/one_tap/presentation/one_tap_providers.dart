// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show DrawingId, figureCatalogProvider, findFiguresProvider;
import 'package:material_ui/material_ui.dart' show BuildContext;

import '../../library/library.dart' show storyLibraryProvider;
import '../../playwright/playwright.dart' show craftDeckProvider;
import '../../stage_sets/stage_sets.dart'
    show StageSetId, stageSetFromPicturesProvider, stageSetLibraryProvider;
import '../../writing/writing.dart' show writeStoryProvider;
import '../domain/made_together_use_case.dart';
import '../domain/one_tap_story_use_case.dart';

/// "One picture, one tap" as a use case (plan one-tap-story): `drawings`' chain, the stage set
/// core and the one write path ([writeStoryProvider]).
final oneTapStoryProvider = Provider<OneTapStory>((ref) => OneTapStory(
      findFigures: ref.watch(findFiguresProvider),
      figures: ref.watch(figureCatalogProvider),
      stageSets: ref.watch(stageSetFromPicturesProvider),
      stageSetLibrary: ref.watch(stageSetLibraryProvider),
      writer: ref.watch(writeStoryProvider),
      deck: () => ref.read(craftDeckProvider.future),
    ));

/// "Made together" as a use case (ADR-0033, decision 5): the chain of a picture or a story,
/// read from the three libraries; home's "Carry on" asks it too.
final madeTogetherProvider = Provider<MadeTogether>((ref) => MadeTogether(
      figures: ref.watch(figureCatalogProvider),
      stageSets: ref.watch(stageSetLibraryProvider),
      stories: ref.watch(storyLibraryProvider),
    ));

/// The one-tap runs that go on (their screens count them).
final class OneTapRuns extends Notifier<int> {
  @override
  int build() => 0;

  void began() {
    if (ref.mounted) state++;
  }

  /// Also called after a screen is gone, when the app may be too.
  void ended() {
    if (ref.mounted && state > 0) state--;
  }
}

final oneTapRunsProvider = NotifierProvider<OneTapRuns, int>(OneTapRuns.new);

/// Whether a one-tap run goes on. While it does, the app shell offers no second "Story in one
/// tap" on the pages its rows open: two runs on one picture would look and cut twice (code
/// review).
final oneTapRunningProvider =
    Provider<bool>((ref) => ref.watch(oneTapRunsProvider) > 0);

/// The doors from the one-tap screen and the chooser into the library to pick what a story
/// starts from (plan one-tap-from-anywhere, Decision 9: the library's own tabs in pick mode,
/// no second picker): "From my pictures" completes with the picked pictures (1 to the stage
/// set's screen limit, in tap order), "From a stage set" with the picked stage set; null when
/// the family went back. The `one_tap` part defines them; the app shell implements them with
/// the library's tabs ([pickForOneTapOverrides]), so the tabs know nothing of this part.
final class PickForOneTap {
  const PickForOneTap({required this.pictures, required this.stageSet});

  final Future<List<DrawingId>?> Function(BuildContext context) pictures;
  final Future<StageSetId?> Function(BuildContext context) stageSet;
}

/// The doors the part uses; null until the app shell wires them (the ways that need them are
/// then not offered).
final pickForOneTapProvider = Provider<PickForOneTap?>((ref) => null);

/// The override that wires [pick] into the module (the composition root's
/// `lib/app/app_overrides.dart`).
List<Override> pickForOneTapOverrides(PickForOneTap pick) =>
    [pickForOneTapProvider.overrideWithValue(pick)];
