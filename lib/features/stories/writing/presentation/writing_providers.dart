// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../../stage_sets/stage_sets.dart';
import '../../library/library.dart';
import '../data/create_story_choices.dart';
import '../data/openrouter_script_author.dart';
import '../data/story_material.dart';
import '../domain/one_tap_story_use_case.dart';
import '../domain/script_author.dart';

/// The writer (plan script-author): on `ai_access`'s gateway, the story slot.
final scriptAuthorProvider = Provider<ScriptAuthor>(
    (ref) => OpenRouterScriptAuthor(ref.watch(aiGatewayProvider)));

/// What a story brief names, read from the libraries into a story request.
final storyMaterialProvider = Provider<StoryMaterial>((ref) => StoryMaterial(
    ref.watch(figureCatalogProvider), ref.watch(stageSetLibraryProvider)));

/// The way of creating a story chosen last on this device.
final createStoryChoicesProvider =
    Provider<CreateStoryChoices>((ref) => CreateStoryChoices());

/// "One picture, one tap" as a use case (plan one-tap-story): `drawings`' chain, the stage set
/// core, the writer and the story store.
final oneTapStoryProvider = Provider<OneTapStory>((ref) => OneTapStory(
      findFigures: ref.watch(findFiguresProvider),
      figures: ref.watch(figureCatalogProvider),
      stageSets: ref.watch(stageSetFromPicturesProvider),
      material: ref.watch(storyMaterialProvider),
      author: ref.watch(scriptAuthorProvider),
      library: ref.watch(storyLibraryProvider),
    ));
