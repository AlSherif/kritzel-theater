// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';

/// One sun (plan light-rig, Decision 12; the owner saw two suns on the tablet): at the start of
/// every scene of the sample pack (`assets/samples`) and the test pack
/// (`test/fixtures/test_stories`) at most one sun body shows: a sun the scene's plate still
/// shows, a fixed sun figure of its stage set screen (painted in or a light layer), a cast role
/// on stage whose figure is a sun. The stage adds none of its own (the quick wins removed the
/// corner sky and the sky cut-outs). Read from the packs' data, the way the stage gets it: a
/// drawing's findings tagged `lightsource: sun`, the cut-outs made of them, the plates that
/// paint them out, the screens' fixed figures.

const _samples = 'assets/samples';
const _testPack = 'test/fixtures/test_stories';

Object? _json(String path) => jsonDecode(File(path).readAsStringSync());

/// The sun cut-outs of the sample drawings, and the plates that still show a sun.
({Set<String> sunFigures, Set<String> sunPlates}) _suns() {
  final sunFigures = <String>{}, sunPlates = <String>{};
  for (final f in Directory('$_samples/drawings').listSync()) {
    if (f is! File || !f.path.endsWith('.json')) continue;
    final drawing = _json(f.path)! as Map<String, Object?>;
    final analysis = drawing['analysis']! as Map<String, Object?>;
    final result = analysis['result']! as Map<String, Object?>;
    final findings = (result['figures']! as List).cast<Map<String, Object?>>();
    final sunFindings = {
      for (final (i, finding) in findings.indexed)
        if (((finding['tags'] as Map?)?['lightsource'] as List?)
                ?.contains('sun') ??
            false)
          i,
    };
    final cuts = {
      for (final c
          in (drawing['cutOuts']! as List).cast<Map<String, Object?>>())
        if (c['finding'] case final int finding) finding: c['id']! as String,
    };
    final sunCuts = {
      for (final i in sunFindings)
        if (cuts[i] case final id?) id
    };
    sunFigures.addAll(sunCuts);
    for (final p in (drawing['plates']! as List).cast<Map<String, Object?>>()) {
      final removed = (p['removed']! as List).cast<String>().toSet();
      // A sun found but never cut out, or cut out and left on this plate.
      final shows = sunFindings.any((i) => !cuts.containsKey(i)) ||
          sunCuts.any((id) => !removed.contains(id));
      if (shows) sunPlates.add(p['id']! as String);
    }
  }
  return (sunFigures: sunFigures, sunPlates: sunPlates);
}

/// Every screen of the packs' stage sets: its base plate and its fixed figures.
Map<String, ({String? plate, List<String> fixed})> _screens() {
  final files = [
    for (final dir in ['$_samples/stories', '$_testPack/stage_sets'])
      for (final f in Directory(dir).listSync())
        if (f is File && f.path.endsWith('.stage_set.json')) f,
  ];
  return {
    for (final f in files)
      for (final screen in ((_json(f.path)! as Map)['screens']! as List)
          .cast<Map<String, Object?>>())
        screen['id']! as String: (
          plate: (screen['base'] as Map?)?['figure'] as String?,
          fixed: [
            for (final placed
                in (screen['figures']! as List).cast<Map<String, Object?>>())
              if (placed['role'] == 'fixed') placed['figure']! as String,
          ],
        ),
  };
}

/// The stories of both packs, by file name.
Map<String, StoryScript> _stories() {
  final manifest = _json('$_samples/manifest.json')! as Map<String, Object?>;
  final files = [
    for (final id in (manifest['stories']! as List).cast<String>())
      File('$_samples/stories/$id.story.json'),
    for (final f in Directory('$_testPack/stories').listSync())
      if (f is File && f.path.endsWith('.json')) f,
  ];
  return {
    for (final f in files)
      f.uri.pathSegments.last: switch (decodeStory(_json(f.path)).content) {
        ScriptedStory(:final script) => script,
      },
  };
}

void main() {
  final suns = _suns();
  final screens = _screens();
  final stories = _stories();

  test('the packs have suns to check: plates, cut-outs and stories', () {
    expect(suns.sunFigures, isNotEmpty);
    expect(suns.sunPlates, isNotEmpty);
    expect(stories.length, greaterThan(10));
  });

  test('every scene starts with at most one sun', () {
    var scenes = 0, withSun = 0;
    final twice = <String>[];
    for (final MapEntry(key: file, value: script) in stories.entries) {
      final cast = {for (final c in script.cast) c.id: c.figure.id};
      for (final scene in script.scenes) {
        scenes++;
        final found = <String>[];
        switch (scene.backdrop) {
          case ScreenBackdrop(:final screen):
            final id = screen.id.split('/').last;
            final s = screens[id];
            expect(s, isNotNull, reason: '$file ${scene.id}: screen $id');
            if (suns.sunPlates.contains(s!.plate)) {
              found.add('plate ${s.plate}');
            }
            for (final f in s.fixed) {
              if (suns.sunFigures.contains(f)) found.add('screen figure $f');
            }
          case ImageBackdrop(:final drawing):
            if (suns.sunPlates.contains(drawing.id)) {
              found.add('plate ${drawing.id}');
            }
          case CanvasBackdrop(:final items):
            for (final item in items) {
              if (suns.sunFigures.contains(item.figure.id)) {
                found.add('item ${item.figure.id}');
              }
            }
        }
        for (final placed in scene.onStage) {
          final figure = placed.figure?.id ?? cast[placed.role];
          if (suns.sunFigures.contains(figure)) {
            found.add('role ${placed.role}');
          }
        }
        if (found.isNotEmpty) withSun++;
        if (found.length > 1) twice.add('$file ${scene.id}: $found');
      }
    }
    expect(twice, isEmpty, reason: 'scenes with two suns');
    expect(scenes, greaterThan(100));
    expect(withSun, greaterThan(10), reason: 'the check sees the suns');
  });

  test('the stage adds no sun of its own', () {
    final sources = [
      for (final f
          in Directory('lib/features/theater').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f.readAsStringSync(),
    ].join('\n');
    for (final gone in ['class CornerSky', 'class SkyCutouts']) {
      expect(sources.contains(gone), isFalse, reason: gone);
    }
  });
}
