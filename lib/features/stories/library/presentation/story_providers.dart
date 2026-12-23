// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider;
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../stage_sets/stage_sets.dart';
import '../data/drift_story_library.dart';
import '../data/pack_sample_stories.dart';
import '../data/stage_set_screen_resolver.dart';
import '../data/stories_resource_usage.dart';
import '../domain/playable_story.dart';
import '../domain/sample_stories.dart';
import '../domain/story_library.dart';

/// The family's stories on this device (tables in the shared `stories.sqlite`). Tests override
/// it (e.g. with a library on an in-memory database).
final storyLibraryProvider = Provider<StoryLibrary>((ref) {
  final library = DriftStoryLibrary(ref.watch(storiesDatabaseProvider),
      closeDatabase: false);
  ref.onDispose(library.close);
  return library;
});

/// Installs `stories`' part of the app's sample pack (plan sample-stories): the stage sets
/// through the stage set part, then the stories into the [storyLibraryProvider]; removes test
/// material and checks a story's cast on `drawings`' figure catalog (review "Lighting & looks",
/// F4).
final sampleStoriesProvider = Provider<SampleStories>((ref) =>
    PackSampleStories(
        ref.watch(sampleStageSetsProvider), ref.watch(storyLibraryProvider),
        stageSetLibrary: ref.watch(stageSetLibraryProvider),
        figures: ref.watch(figureCatalogProvider)));

/// The stored stories made ready to play, with their screens resolved over the stage sets as
/// they are now: what the theater reads of a story (ADR-0023).
final playableStoriesProvider = Provider<PlayableStories>((ref) =>
    PlayableStories(
        ref.watch(storyLibraryProvider),
        StageSetScreenResolver(
            ref.watch(stageSetLibraryProvider),
            ref.watch(stageSetFlatsProvider),
            ref.watch(figureCatalogProvider))));

/// Where the family's resources are used in stories and stage sets ([StoriesResourceUsage],
/// plan story-store, Decision 4).
final storiesResourceUsageProvider = Provider<ResourceUsage>((ref) =>
    StoriesResourceUsage(
        ref.watch(storyLibraryProvider), ref.watch(stageSetLibraryProvider)));

/// The overrides that wire the stories' usage into the module's own parts: the stage sets ask
/// it before a delete or an overwrite. The composition root applies them (and gives the same
/// [storiesResourceUsageProvider] to `drawings`); integration tests too.
List<Override> storiesUsageOverrides() => [
      stageSetUsageProvider
          .overrideWith((ref) => ref.watch(storiesResourceUsageProvider)),
    ];
