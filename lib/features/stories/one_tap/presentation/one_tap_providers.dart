// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider, findFiguresProvider;

import '../../playwright/playwright.dart' show craftDeckProvider;
import '../../stage_sets/stage_sets.dart'
    show stageSetFromPicturesProvider, stageSetLibraryProvider;
import '../../writing/writing.dart' show writeStoryProvider;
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
