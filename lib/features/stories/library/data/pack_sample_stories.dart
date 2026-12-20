// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceOrigin, SampleFiles, SystemMark;

import '../../stage_sets/stage_sets.dart';
import '../domain/sample_stories.dart';
import '../domain/story.dart';
import '../domain/story_library.dart';
import 'story_storage_codec.dart';

/// The file name of the sample story [id] in the pack's `stories/` folder.
String sampleStoryFile(String id) => '$id.story.json';

/// [SampleStories] on the stage set part's [SampleStageSets] and the [StoryLibrary]: a sample
/// story is read in the storage format ([decodeStory], migrated like any stored story), must
/// carry the `sample` mark and origin demo, and is saved under its id (the store checks its
/// script) unless one is stored.
final class PackSampleStories implements SampleStories {
  PackSampleStories(this._stageSets, this._library);

  final SampleStageSets _stageSets;
  final StoryLibrary _library;

  @override
  Future<Set<String>> install(SampleFiles files,
      {required Iterable<String> stageSets,
      required Iterable<String> stories}) async {
    final there = {...await _stageSets.install(files, stageSets)};
    for (final id in stories) {
      try {
        if (await _stored(StoryId(id))) {
          there.add(id);
          continue;
        }
        final story = decodeStory(
            jsonDecode(utf8.decode(await files(sampleStoryFile(id)))));
        if (story.id.value != id ||
            !story.marks.contains(SystemMark.sample) ||
            story.marks.contains(SystemMark.draft) ||
            story.origin != ResourceOrigin.demo) {
          continue;
        }
        await _library.save(story);
        there.add(id);
      } on Object {
        // Left out: tried again at the next start (no details logged).
      }
    }
    return there;
  }

  /// Whether a story with [id] is stored, also one this version can't read.
  Future<bool> _stored(StoryId id) async {
    try {
      return await _library.story(id) != null;
    } on StoryUnreadable {
      return true;
    }
  }
}
