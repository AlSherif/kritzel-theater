// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../library/library.dart';
import '../data/openrouter_story_translator.dart';
import '../domain/story_translator.dart';
import '../domain/translate_story_use_case.dart';

/// The translator (plan versions-and-translation): on `ai_access`'s gateway, the story slot.
final storyTranslatorProvider = Provider<StoryTranslator>(
    (ref) => OpenRouterStoryTranslator(ref.watch(aiGatewayProvider)));

/// "Translate this story" as a use case: the translator and the story store.
final translateStoryProvider = Provider<TranslateStory>((ref) => TranslateStory(
      library: ref.watch(storyLibraryProvider),
      translator: ref.watch(storyTranslatorProvider),
    ));
