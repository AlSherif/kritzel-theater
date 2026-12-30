// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show FigureId, sampleDrawingsProvider;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater_stage.dart'
    show LayerLight;

// The pack format's one codec, shared with the player (see web_stage_bundle.dart).
// ignore: avoid_relative_lib_imports
import '../../../webplayer/webstage/lib/src/stage_pack.dart';
import '../story_quality/pairs_page.dart'
    show playId, withPlayButtons, withoutReveal;
import '../../support/test_photos.dart' show onCommittedPhotos;
import 'web_stage_bundle.dart';

/// The web stage's bundle (plan web-stage-spike, T5). In `flutter test`: a dry run of the
/// builder on a committed made-up story (one drawing cut, installed and played as the app plays
/// it; every picture its stage asks for read back from the pack the player reads). The full
/// bundle is opt-in, local only, and never committed:
///
/// ```sh
/// KRITZEL_WEB_STAGE_BUNDLE=publish flutter test test/eval/web_stage/web_stage_bundle_test.dart
/// KRITZEL_WEB_STAGE_BUNDLE=local [KRITZEL_WEB_STAGE_WRITERS=1] [KRITZEL_REAL_DRAWINGS=<pack>] \
///     flutter test test/eval/web_stage/web_stage_bundle_test.dart
/// ```
///
/// `scripts/build_web_stage.py` runs it. `KRITZEL_EVALDATA` names the evaluation data folder
/// (default `../kritzel-theater-evaldata`); `KRITZEL_WEB_STAGE_OUT` the output (default
/// `build/web_stage/<mode>`); `KRITZEL_WEB_STAGE_RUNS` more run folders as
/// `<writer>=<folder>,…` (a writer's `s<k>/<input>.json` files). The publish build takes only the
/// five-way page's stories on made-up drawings and fails on any other ([checkedForPublish]); the
/// local build also takes, with `KRITZEL_REAL_DRAWINGS` naming a sample pack folder of real
/// drawings (its `manifest.json`, `drawings/`, `stories/`), the stories of those drawings found
/// in the pack and in the evaluation data, as far as their pictures resolve.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final env = Platform.environment;
  final mode = env['KRITZEL_WEB_STAGE_BUNDLE'];

  test('dry run: a made-up story bundled and read back as the player reads it',
      () async {
    final libs = await BundleLibraries.open();
    final out = await Directory.systemTemp.createTemp('web_stage_dry_run');
    addTearDown(() async {
      await libs.close();
      out.deleteSync(recursive: true);
    });
    final story = decodeStory(jsonDecode(
        File('test/eval/web_stage/fixtures/knights-dry-run.story.json')
            .readAsStringSync()));
    final installed =
        await installMadeUp(libs, 'knights-and-dragon-sideways', 'de');
    final writer = BundleWriter('publish');
    await writer.add((
      id: 'dry-run-a',
      input: 'dry-run',
      letter: 'A',
      group: null,
      writer: null,
      pack: 'knights-and-dragon-sideways-de',
      story: story,
    ), libs, aliases: installed.aliases);
    writer.write(out);
    expect(writer.missing, isEmpty);

    final index = jsonDecode(File('${out.path}/index.json').readAsStringSync())
        as Map<String, Object?>;
    final entry = (index['stories']! as List).single as Map;
    expect(entry['id'], 'dry-run-a');
    expect(entry.containsKey('writer'), isFalse);
    final played = decodeStory(
        jsonDecode(File('${out.path}/${entry['file']}').readAsStringSync()));
    final script = (played.content as ScriptedStory).script;
    expect(validateScript(script), isA<ValidScript>());
    // The screen is resolved to its flat image, as the app plays it.
    final backdrop = script.scenes.single.backdrop;
    expect(backdrop, isA<ImageBackdrop>());
    final pack = StagePack.fromJson(jsonDecode(
        File('${out.path}/${(entry['packs'] as List).single}')
            .readAsStringSync()) as Map<String, Object?>);
    final images = PackImages([pack]);
    for (final member in script.cast) {
      final figure = await images.figure(member.figure);
      expect(figure, isNotNull, reason: member.figure.id);
      expect(_isPng(figure!.bytes), isTrue);
    }
    final drawing = (backdrop as ImageBackdrop).drawing;
    expect(await images.drawing(drawing), isNotNull);
    expect(await images.palette(drawing), isNotEmpty);
    // The same answers the app's pictures port gives.
    final app = (await libs.playable(story)).images;
    expect(await images.palette(drawing), await app.palette(drawing));
    expect((await images.lights(drawing)).length,
        (await app.lights(drawing)).length);
    // The drawn sun stands once: as its layer (the stage hides it at night), not also painted
    // on the plate and lit there (the owner's check of story C: a second sun in the sky).
    final suns = [
      for (final light in await images.lights(drawing))
        if (light.light.kind == 'sun') light,
    ];
    expect(suns, [isA<LayerLight>()]);
    expect(await images.setting(drawing), await app.setting(drawing));
    final cast = script.cast.first.figure;
    final appFigure = await app.figure(FigureRef(installed.aliases[cast.id]!));
    expect((await images.figure(cast))!.bytes, appFigure!.bytes);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('by hand: the web stage bundle (publish or local)', () async {
    final evaldata = env['KRITZEL_EVALDATA'] ?? '../kritzel-theater-evaldata';
    final out =
        Directory(env['KRITZEL_WEB_STAGE_OUT'] ?? 'build/web_stage/$mode');
    final publish = mode == 'publish';
    if (publish && !onCommittedPhotos) {
      fail(
          'The publish build reads the committed made-up photos only: unset KRITZEL_PHOTOS_DIR '
          '(plan web-stage-spike, Decision 9)');
    }
    final withWriters = !publish && env['KRITZEL_WEB_STAGE_WRITERS'] == '1';
    final keyFile = '$evaldata/claude-judges-2026-12-29/five-inputs.key.json';
    final key =
        jsonDecode(File(keyFile).readAsStringSync()) as Map<String, Object?>;
    final fiveWay = fiveWayStories(key);
    final madeUp = madeUpDrawings();
    final roots = <String, String>{
      'writers-S': '$evaldata/claude-judges-2026-12-29/runs/writers-S',
      'writers-H2': '$evaldata/claude-judges-2026-12-29/runs/writers-H2',
      'writers-C': '$evaldata/claude-direct-2026-12-29/runs/writers-C-stories',
      for (final pair in (env['KRITZEL_WEB_STAGE_RUNS'] ?? '')
          .split(',')
          .where((p) => p.contains('=')))
        pair.split('=').first: pair.substring(pair.indexOf('=') + 1),
    };

    // The stories: every story the five-way page shows, as far as its run file is here.
    final rows = <String>[];
    final chosen = <({String id, Map<String, Object?> record, Story story})>[];
    for (final MapEntry(key: id, value: page) in fiveWay.entries) {
      final writer = id.split('.').first;
      final rest = id.substring(writer.length + 1);
      final sample = rest.split('~').first;
      final root = roots[writer];
      final file = File('$root/$sample/${page.input}.json');
      final shown = playId(page.input, page.letter);
      if (root == null || !file.existsSync()) {
        rows.add('| `$shown` | ${page.input} | ${page.letter} | not bundled: '
            'no run file here |');
        continue;
      }
      final record =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      // The publish build fails on any story it may not take (Decision 9).
      final story = checkedForPublish(id, record, fiveWay, madeUp);
      chosen.add((id: id, record: record, story: story));
      rows.add('| `$shown` | ${page.input} | ${page.letter} | bundled: '
          '${record['input']}, ${record['language']}, ${record['audience']}, '
          '${record['scenes']} scenes |');
    }

    final libs = await BundleLibraries.open();
    addTearDown(libs.close);
    final writer = BundleWriter(publish ? 'publish' : 'local');
    final installed = <String, InstalledDrawing>{};
    for (final c in chosen) {
      final photo = c.record['input']! as String;
      final language = c.record['language']! as String;
      final pack = '$photo-$language';
      final drawing = installed[pack] ??= await installMadeUp(
          libs, photo, language,
          say: (line) => stdout.writeln(line));
      final page = fiveWay[c.id]!;
      await writer.add((
        id: playId(page.input, page.letter),
        input: page.input,
        letter: page.letter,
        group: null,
        writer: withWriters ? c.id.split('.').first : null,
        pack: pack,
        story: c.story,
      ), libs, aliases: drawing.aliases);
    }

    // Local only: the stories of real drawings, from a sample pack of them.
    final real = env['KRITZEL_REAL_DRAWINGS'];
    final realRows = <String>[];
    if (!publish && real != null && real.isNotEmpty) {
      await _addRealDrawings(Directory(real), evaldata, libs, writer, realRows);
    }

    writer.write(Directory('${out.path}/bundle'));
    // The ratings page with a play button on every bundled story (Decision 8).
    final fiveHtml =
        File('$evaldata/claude-judges-2026-12-29/five-inputs.html');
    // The published page is blind: the owner's page keeps a hidden reveal of the writers and
    // the judge's readings, which only the local build with the writers keeps.
    final page = fiveHtml.readAsStringSync();
    File('${out.path}/ratings.html').writeAsStringSync(
        withPlayButtons(withWriters ? page : withoutReveal(page), [
      for (final trio in key['trios']! as List)
        (trio as Map)['input']! as String
    ], {
      for (final s in writer.stories)
        if (s['letter'] != null) s['id']! as String
    }));
    final report = StringBuffer()
      ..writeln('# Web stage bundle ($mode)')
      ..writeln()
      ..writeln('| Id | Input | Letter | |')
      ..writeln('| --- | --- | --- | --- |')
      ..writeAll(rows.map((r) => '$r\n'));
    if (realRows.isNotEmpty) {
      report
        ..writeln()
        ..writeln('Real drawings (local only):')
        ..writeAll(realRows.map((r) => '- $r\n'));
    }
    report
      ..writeln()
      ..writeln('Missing pictures: ${writer.missing.isEmpty ? 'none' : ''}');
    for (final MapEntry(:key, :value) in writer.missing.entries) {
      report.writeln('- $key: ${value.join(', ')}');
    }
    File('${out.path}/bundle-report.md').writeAsStringSync(report.toString());
    stdout.writeln(report);
    expect(writer.stories, isNotEmpty);
  },
      skip: mode == 'publish' || mode == 'local'
          ? false
          : 'Set KRITZEL_WEB_STAGE_BUNDLE=publish or local (local only; '
              'scripts/build_web_stage.py)',
      timeout: const Timeout(Duration(minutes: 30)));
}

bool _isPng(Uint8List bytes) =>
    bytes.length > 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

/// Local only (Decision 9): installs the sample pack of real drawings in [pack] and adds the
/// stories of its drawings: the pack's own and those in the evaluation data's real-drawing
/// folders, each as far as every figure it plays is in the library. One pack per story.
Future<void> _addRealDrawings(Directory pack, String evaldata,
    BundleLibraries libs, BundleWriter writer, List<String> rows) async {
  final manifest = SampleManifest.fromJson(
      jsonDecode(File('${pack.path}/manifest.json').readAsStringSync()));
  await installSamples(manifest,
      files: (path) async => File('${pack.path}/$path').readAsBytesSync(),
      drawings: libs.container.read(sampleDrawingsProvider),
      stories: libs.container.read(sampleStoriesProvider),
      memory: _Memory(),
      waitForFlats: true);
  final files = <File>[
    if (Directory('${pack.path}/stories').existsSync())
      ...Directory('${pack.path}/stories')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.story.json')),
    for (final folder in [
      '$evaldata/samples',
      '$evaldata/test-pack/real-archive',
      '$evaldata/story-quality/real',
    ])
      if (Directory(folder).existsSync())
        ...Directory(folder)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.json')),
  ];
  final seen = <String>{};
  final skipped = <String, int>{};
  void skip(String why) => skipped[why] = (skipped[why] ?? 0) + 1;
  for (final file in files) {
    Story story;
    try {
      final json = jsonDecode(file.readAsStringSync());
      story = decodeStory(asCurrentStoryFormat(
          json is Map && json['format'] == null
              ? (json['script'] ?? json['story'])
              : json));
    } on Object {
      skip('not a story of the current format');
      continue;
    }
    final content = story.content;
    if (content is! ScriptedStory ||
        validateScript(content.script) is! ValidScript) {
      skip('breaks the script rules');
      continue;
    }
    String? missing;
    for (final ref in figureRefsOf(content.script)) {
      if (await libs.drawings.figure(FigureId(ref)) == null) {
        missing = ref;
        break;
      }
    }
    final id = 'real-${story.id.value.toLowerCase()}'
        .replaceAll(RegExp(r'[^a-z0-9-]+'), '-');
    if (missing != null) {
      skip('a figure is not in the pack');
      continue;
    }
    if (!seen.add(id)) {
      skip('the same story twice');
      continue;
    }
    await writer.add((
      id: id,
      input: story.title,
      letter: null,
      group: 'Real drawings (local only)',
      writer: null,
      pack: id,
      story: story,
    ), libs);
    rows.add('$id: ${story.title}');
  }
  rows.add('${files.length} files read; skipped: '
      '${skipped.entries.map((e) => '${e.value} ${e.key}').join(', ')}');
}

final class _Memory implements SampleMemory {
  final ids = <String>{};

  @override
  Future<Set<String>> installed() async => {...ids};

  @override
  Future<int?> pack() async => null;

  @override
  Future<void> remember(int pack, Set<String> ids) async =>
      this.ids.addAll(ids);
}
