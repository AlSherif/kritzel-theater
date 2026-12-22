// SPDX-License-Identifier: AGPL-3.0-or-later

// The kept test stories (plan ai-wishes-and-test-stories, Design 7; owner, 2026-12-22: "make
// sure the stories are kept this time"): every story in test/fixtures/test_stories/ still
// decodes with the story storage codec (older versions through its migrations) and passes the
// script's validation, carries the `sample` and `test` marks and origin demo, casts only
// figures of the shipped sample pack and plays on its stage sets or on the one extra stage
// set; runs.json names every story file and no other; the folder holds only JSON, under 1 MB.
// When the story format changes, these stories are migrated or this test says so.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenOfRef;
import 'package:kritzel_theater/features/stories/stories.dart';

const _root = 'test/fixtures/test_stories';
const _extraStageSet = 'test-set-path';

Object? _json(File f) => jsonDecode(f.readAsStringSync());

/// Every figure and plate id of the shipped sample pack.
Set<String> _sampleFigures() => {
      for (final f in Directory('assets/samples/drawings').listSync())
        if (f is File && f.path.endsWith('.json'))
          if (_json(f)
              case {
                'cutOuts': final List<Object?> cuts,
                'plates': final List<Object?> plates
              })
            for (final c in [...cuts, ...plates])
              (c! as Map<String, Object?>)['id']! as String,
    };

void main() {
  final root = Directory(_root);
  final manifest =
      _json(File('assets/samples/manifest.json'))! as Map<String, Object?>;
  final sampleSets = {...(manifest['stageSets']! as List).cast<String>()};
  final figures = _sampleFigures();
  final storyFiles = [
    for (final f
        in Directory('$_root/stories').listSync()
          ..sort((a, b) => a.path.compareTo(b.path)))
      if (f is File) f,
  ];

  test('the folder holds only JSON, under 1 MB', () {
    final files = [
      for (final f in root.listSync(recursive: true))
        if (f is File) f,
    ];
    expect(files.where((f) => !f.path.endsWith('.json')), isEmpty);
    expect(files.fold<int>(0, (s, f) => s + f.lengthSync()), lessThan(1 << 20));
    expect(storyFiles, isNotEmpty);
  });

  test('runs.json names every story file and no other', () {
    final runs = _json(File('$_root/runs.json'))! as Map<String, Object?>;
    final named = {
      for (final r in runs['stories']! as List<Object?>)
        (r! as Map<String, Object?>)['file']! as String,
    };
    expect(named,
        {for (final f in storyFiles) 'stories/${f.uri.pathSegments.last}'});
    expect(runs['totalCostUsd'], isA<num>());
  });

  test('the extra stage set reads and stands on sample figures and plates', () {
    final set = decodeSampleStageSet(
        _json(File('$_root/stage_sets/$_extraStageSet.stage_set.json')),
        _extraStageSet);
    expect(set.id.value, _extraStageSet);
    for (final screen in set.screens) {
      if (screen.base case PlateScreenBase(:final plate)) {
        expect(figures, contains(plate.id));
      }
      for (final placed in screen.figures) {
        expect(figures, contains(placed.figure.id));
      }
    }
  });

  for (final file in storyFiles) {
    final name = file.uri.pathSegments.last;
    test('$name decodes, validates and plays on sample material', () {
      final story = decodeStory(_json(file));
      expect('${story.id.value}.story.json', name);
      expect(story.id.value, startsWith('test-'));
      expect(story.marks,
          containsAll([SystemMark.sample, const SystemMark('test')]));
      expect(story.marks, isNot(contains(SystemMark.draft)));
      expect(story.origin, ResourceOrigin.demo);
      final script = (story.content as ScriptedStory).script;
      expect(validateScript(script), isA<ValidScript>());
      for (final member in script.cast) {
        expect(figures, contains(member.figure.id), reason: member.name);
      }
      for (final scene in script.scenes) {
        if (scene.backdrop case ScreenBackdrop(:final screen)) {
          final set = screenOfRef(screen)!.set.value;
          expect({...sampleSets, _extraStageSet}, contains(set));
        }
      }
    });
  }
}
