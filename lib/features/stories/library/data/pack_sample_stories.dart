// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/drawings/drawings.dart'
    show FigureCatalog, FigureId;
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
/// script) unless one is stored. [removeMarked] deletes through the [StageSetLibrary] and the
/// [StoryLibrary]; [castOnDevice] looks the cast's figures up in `drawings`' [FigureCatalog]
/// (a `FigureRef` names the drawings `FigureId` with the same string).
final class PackSampleStories implements SampleStories {
  PackSampleStories(this._stageSets, this._library,
      {required StageSetLibrary stageSetLibrary,
      required FigureCatalog figures})
      : _stageSetLibrary = stageSetLibrary,
        _figures = figures;

  final SampleStageSets _stageSets;
  final StoryLibrary _library;
  final StageSetLibrary _stageSetLibrary;
  final FigureCatalog _figures;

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
        final story = await _packStory(files, id);
        if (story == null) continue;
        await _library.save(story);
        there.add(id);
      } on Object {
        // Left out: tried again at the next start (no details logged).
      }
    }
    return there;
  }

  @override
  Future<Set<String>> replaceOutdated(
      SampleFiles files, Iterable<String> stories) async {
    final left = <String>{};
    for (final id in stories) {
      try {
        await _library.story(StoryId(id));
      } on StoryUnreadable catch (e) {
        if (e.problem != StoryRowProblem.outdated) continue;
        try {
          // Read first: the old row goes only when the pack's story can take its place.
          final story = await _packStory(files, id);
          if (story == null) {
            left.add(id);
            continue;
          }
          await _library.save(story);
        } on Object {
          left.add(id);
        }
      } on Object {
        // Not readable for another reason: not this method's case.
      }
    }
    return left;
  }

  /// The pack's sample story [id] from [files]; null if the file holds no sample story of
  /// that id. Throws what reading the file throws.
  Future<Story?> _packStory(SampleFiles files, String id) async {
    final story =
        decodeStory(jsonDecode(utf8.decode(await files(sampleStoryFile(id)))));
    if (story.id.value != id ||
        !story.marks.contains(SystemMark.sample) ||
        story.marks.contains(SystemMark.draft) ||
        story.origin != ResourceOrigin.demo) {
      return null;
    }
    return story;
  }

  @override
  Future<void> paintFlats(Iterable<String> stageSets) =>
      _stageSets.paintFlats(stageSets);

  @override
  Future<({int stories, int stageSets})> removeMarked(SystemMark mark,
      {required String stageSetIdPrefix}) async {
    if (SystemMark.known.contains(mark)) {
      throw ArgumentError.value(mark.name, 'mark', 'reserved by the app');
    }
    if (stageSetIdPrefix.isEmpty) {
      throw ArgumentError.value(
          stageSetIdPrefix, 'stageSetIdPrefix', 'must not be empty');
    }
    // A failed delete is not skipped: it throws, so the caller fails visibly instead of
    // installing over a test story or stage set that stayed (a sample install never
    // overwrites a stored one; code review).
    var stories = 0;
    for (final summary in await _library.stories()) {
      if (!summary.marks.contains(mark)) continue;
      await _library.delete(summary.id);
      stories++;
    }
    var stageSets = 0;
    for (final set in await _stageSetLibrary.stageSets()) {
      if (!set.id.value.startsWith(stageSetIdPrefix)) continue;
      await _stageSetLibrary.delete(set.id);
      stageSets++;
    }
    return (stories: stories, stageSets: stageSets);
  }

  @override
  Future<bool> castOnDevice(StoryId id) async {
    try {
      if ((await _library.story(id))?.content
          case ScriptedStory(:final script)) {
        for (final member in script.cast) {
          if (await _figures.figure(FigureId(member.figure.id)) == null) {
            return false;
          }
        }
        return true;
      }
      return false;
    } on Object {
      return false;
    }
  }

  /// Whether a story with [id] is stored, also one this version can't read. One stored in an
  /// older format (not read until the public release, owner 2026-12-30) is deleted, so the
  /// pack's current one takes its place.
  Future<bool> _stored(StoryId id) async {
    try {
      return await _library.story(id) != null;
    } on StoryUnreadable catch (e) {
      if (e.problem != StoryRowProblem.outdated) return true;
      await _library.delete(id);
      return false;
    }
  }
}
