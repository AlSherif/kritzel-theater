// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../ai_wishes/ai_wishes.dart' show aiWishLogProvider;
import '../../stage_sets/stage_sets.dart';
import '../../library/library.dart';
import '../../playwright/playwright.dart'
    show
        craftDeckProvider,
        factDeckProvider,
        playwrightProvider,
        writerStepsProvider;
import '../data/openrouter_script_author.dart';
import '../data/openrouter_story_translator.dart';
import '../data/story_material.dart';
import '../domain/script_author.dart';
import '../domain/story_translator.dart';
import '../domain/translate_story_use_case.dart';
import '../domain/write_story_use_case.dart';
import 'look_vocabulary_provider.dart';

/// The writer (plan script-author): on `ai_access`'s gateway, the story slot.
final scriptAuthorProvider = Provider<ScriptAuthor>(
    (ref) => OpenRouterScriptAuthor(ref.watch(aiGatewayProvider)));

/// What a story brief names, read from the libraries into a story request; with the library,
/// the candidates scored by their text and how often stories use them (plan story-types-b-c).
final storyMaterialProvider = Provider<StoryMaterial>((ref) => StoryMaterial(
      ref.watch(figureCatalogProvider),
      ref.watch(stageSetLibraryProvider),
      looks: ref.watch(lookVocabularyProvider),
      deck: () => ref.read(craftDeckProvider.future),
      facts: () => ref.read(factDeckProvider.future),
      lights: ref.watch(lightLookupProvider),
      usage: ref.watch(storiesResourceUsageProvider),
      tagLabels: fixedTagLabelsIn,
    ));

/// "Write a story" as a use case (review E2): the request from the libraries, the writer and
/// the story store; the maker and the one-tap ways share it. The writer is the pipeline
/// (ADR-0038): the playwright, then the author as the stager, for the audience the parent
/// chose; [writerStepsProvider] can switch back to the single call.
final writeStoryProvider = Provider<WriteStory>((ref) => WriteStory(
      material: ref.watch(storyMaterialProvider),
      author: ref.watch(scriptAuthorProvider),
      playwright: ref.watch(playwrightProvider),
      steps: ref.watch(writerStepsProvider),
      audience: () async =>
          (await ref.read(currentAudienceProvider.future)).audience.id,
      library: ref.watch(storyLibraryProvider),
      wishes: ref.watch(aiWishLogProvider),
    ));

/// The labels of the fixed tag words (`TagCategory.fixedWords`) in [language] (`de`, `en`),
/// by word id: the pre-selection's language bridge (plan story-types-b-c, Decision 3).
Map<String, String> fixedTagLabelsIn(String language) {
  final AppLocalizations l10n;
  try {
    l10n = lookupAppLocalizations(Locale(language));
  } on Object {
    return const {};
  }
  return {
    for (final MapEntry(:key, :value) in fixedTagWordLabels.entries)
      key: value(l10n),
  };
}

/// The translator (plan versions-and-translation): on `ai_access`'s gateway, the story slot.
final storyTranslatorProvider = Provider<StoryTranslator>(
    (ref) => OpenRouterStoryTranslator(ref.watch(aiGatewayProvider)));

/// "Translate this story" as a use case: the translator and the story store.
final translateStoryProvider = Provider<TranslateStory>((ref) => TranslateStory(
      library: ref.watch(storyLibraryProvider),
      translator: ref.watch(storyTranslatorProvider),
    ));
