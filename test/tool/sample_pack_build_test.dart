// SPDX-License-Identifier: AGPL-3.0-or-later

// The sample pack's build tool (tool/sample_stories) as a dry run: one made-up photo, a fake
// writer (no request leaves the machine), the pack written to a temporary folder and installed
// by the app's sample install into fresh libraries.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart'
    show AnalysisCost, drawingPartsActors;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart'
    show FigureParts, PartFinding;
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/pack_sample_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_making.dart'
    show StoryMaking;

import '../../tool/sample_stories/sample_build.dart';
import '../../tool/sample_stories/sample_names_en.dart';
import '../../tool/sample_stories/sample_recipe.dart';
import '../features/drawings/ai_scan/fake_analyzer.dart';
import '../features/stories/writing/fake_script_author.dart';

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

/// A parts answer with a drawn mouth (what the fake analyzer answers for every actor).
final _parts = FigureParts(
  formatVersion: 2,
  model: 'test/model',
  costUsd: 0.0002,
  language: samplePartsLanguage,
  parts: [PartFinding(label: 'der Schwanz', box: NormRect(0.6, 0.4, 1, 0.7))],
  mouth: NormRect(0.1, 0.3, 0.25, 0.4),
);

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('every sample figure in the shipped pack carries its English name', () {
    var figures = 0;
    for (final file in Directory('assets/samples/drawings')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))) {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final findings = ((json['analysis']! as Map)['result']!
          as Map)['figures']! as List<Object?>;
      for (final c in (json['cutOuts']! as List).cast<Map<String, Object?>>()) {
        final id = c['id']! as String;
        // The family's name is the cut-out's own; the scan record names the others.
        final name = c['name'] ??
            (findings[c['finding']! as int]! as Map<String, Object?>)['name'];
        expect(sampleNamesEn.containsKey(id), isTrue, reason: id);
        expect(name, sampleNamesEn[id], reason: id);
        figures++;
      }
    }
    expect(figures, sampleNamesEn.length);
  });

  test('builds a pack from a test photo that the app installs', () async {
    final temp = await Directory.systemTemp.createTemp('sample_pack_build');
    final libs = await SampleLibraries.open(Directory('${temp.path}/build'));
    final dog = photoRecipe('sample-dog');
    const set = StageSetRecipe(
        'sample-set-dog', [(drawing: 'sample-dog', alsoOut: {})]);
    const story = StoryRecipe('sample-story-test',
        stageSet: 'sample-set-dog',
        tone: 'calm',
        prompts: {
          'de': 'Der Hund schläft ein.',
          'en': 'The dog falls asleep.'
        });
    final out = Directory('${temp.path}/pack');
    try {
      final drawings = await buildSampleDrawings(photos: [dog]);
      final drawing = drawings.single;
      // The recorded scan's four findings, each cut out under its fixed id.
      expect([for (final c in drawing.cutOuts) c.id.value],
          ['sample-dog-0', 'sample-dog-1', 'sample-dog-2', 'sample-dog-3']);
      // The dog set takes out every cut-out: its plate is the automatic one.
      expect(drawing.plates.single.id.value, 'sample-dog-plate');

      await installDrawings(libs, drawings);
      // Named by the scan record when installed, as the review names them: in English
      // (Decision 8; the recorded answer says "der Hund").
      expect((await libs.drawings.figure(const FigureId('sample-dog-0')))?.name,
          'the dog');

      // The parts of the actors: asked once (a fake analyzer: nothing leaves the machine) and
      // recorded, then applied from the record without a request.
      final analyzer = FakeAnalyzer(const [], drawingPartsAnswers: [
        [for (var i = 0; i < drawingPartsActors; i++) _parts]
      ]);
      final partsDir = Directory('${temp.path}/parts-answers');
      final asked = await findSampleParts(libs, drawings,
          photos: [dog], analyzer: analyzer, answers: partsDir);
      expect(analyzer.drawingPartsSent, hasLength(1));
      final actors = analyzer.drawingPartsSent.single.actors.length;
      expect(actors, greaterThan(0));
      // The request's reported cost: the shares of every entry the fake answered.
      expect(asked.spentUsd, closeTo(drawingPartsActors * 0.0002, 1e-9));
      final record = jsonDecode(
          File('${partsDir.path}/${dog.photo}.json').readAsStringSync()) as Map;
      expect((record['figures'] as Map).length, actors);
      expect([
        for (final c in asked.drawings.single.cutOuts)
          if (c.parts != null) c.id.value
      ], hasLength(actors));
      final replayed = await findSampleParts(libs, drawings,
          photos: [dog], analyzer: analyzer, answers: partsDir);
      expect(analyzer.drawingPartsSent, hasLength(1));
      expect([
        for (final c in replayed.drawings.single.cutOuts)
          (c.id, c.parts?.result.mouth)
      ], [
        for (final c in asked.drawings.single.cutOuts)
          (c.id, c.parts?.result.mouth)
      ]);
      final withParts = replayed.drawings;
      // A record with an actor left out is refused, never replayed as if it were whole.
      final recordFile = File('${partsDir.path}/${dog.photo}.json');
      final kept = recordFile.readAsStringSync();
      recordFile.writeAsStringSync(jsonEncode({...record, 'skipped': 1}));
      await expectLater(
          findSampleParts(libs, drawings, photos: [dog], answers: partsDir),
          throwsStateError);
      // Nothing is asked when the requests could pass the budget.
      recordFile.deleteSync();
      analyzer.partsBound = const AnalysisCost(minUsd: 0.01, maxUsd: 0.06);
      await expectLater(
          findSampleParts(libs, drawings,
              photos: [dog], analyzer: analyzer, answers: partsDir),
          throwsStateError);
      expect(analyzer.drawingPartsSent, hasLength(1));
      recordFile.writeAsStringSync(kept);
      final sets = await makeStageSets(libs, recipes: [set]);
      final screen = sets.single.screens.single;
      expect(screen.figures, hasLength(4));
      expect((screen.base as PlateScreenBase).plate,
          const FigureRef('sample-dog-plate'));

      final author = FakeScriptAuthor(title: 'Gute Nacht, Hund');
      final answers = Directory('${temp.path}/answers');
      final spent = await writeStories(libs, author, answers, recipes: [story]);
      expect(author.requests, hasLength(2));
      expect(spent, closeTo(0.004, 1e-9)); // the costs the fake reports
      // Written stories are not written again.
      await writeStories(libs, author, answers, recipes: [story]);
      expect(author.requests, hasLength(2));

      final stories = await buildStories(libs, answers, recipes: [story]);
      expect([for (final s in stories) s.id.value],
          ['sample-story-test-de', 'sample-story-test-en']);
      expect(stories.first.marks,
          unorderedEquals([SystemMark.sample, StoryMaking.picks.mark]));
      expect(stories.first.origin, ResourceOrigin.demo);
      expect(stories.first.sources, [const DrawingId('sample-dog')]);

      writePack(out,
          drawings: withParts,
          sets: sets,
          stories: stories,
          home: {'de': 'sample-story-test-de', 'en': 'sample-story-test-en'});
      final manifestJson =
          jsonDecode(File('${out.path}/manifest.json').readAsStringSync())
              as Map<String, Object?>;
      for (final file in manifestJson['files']! as List) {
        final entry = file as Map<String, Object?>;
        final bytes = File('${out.path}/${entry['path']}').readAsBytesSync();
        expect(bytes.length, entry['bytes']);
        expect(sha256.convert(bytes).toString(), entry['sha256']);
      }

      // The app installs it into fresh libraries.
      final drawingLibrary = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => Directory('${temp.path}/app/drawings')));
      final db = StoriesDatabase(NativeDatabase.memory());
      final stageSets = DriftStageSetLibrary(
          db, () async => Directory('${temp.path}/app/stories'),
          closeDatabase: false);
      final storyLibrary = DriftStoryLibrary(db);
      try {
        final manifest = SampleManifest.fromJson(manifestJson);
        final done = await installSamples(manifest,
            files: (path) async => File('${out.path}/$path').readAsBytes(),
            drawings: PackSampleDrawings(drawingLibrary,
                BackgroundPlates(drawingLibrary, const OpenCvActorRemover())),
            stories: PackSampleStories(
                PackSampleStageSets(stageSets), storyLibrary,
                stageSetLibrary: stageSets, figures: drawingLibrary),
            memory: _Memory());
        expect(done, manifest.ids);
        expect(
            await drawingLibrary.figures(
                drawing: const DrawingId('sample-dog')),
            hasLength(4));
        // The parts answers stored and applied at install, as `applyParts` does.
        for (final c in withParts.single.cutOuts) {
          final stored = await drawingLibrary.partsRecord(c.id);
          expect(stored?.result.mouth, c.parts?.result.mouth,
              reason: c.id.value);
          if (c.parts != null) {
            expect(
                (await drawingLibrary.figureMetadata(c.id))?.description?.mouth,
                _parts.mouth);
          }
        }
        final installed =
            await storyLibrary.story(const StoryId('sample-story-test-en'));
        expect(installed?.title, 'Gute Nacht, Hund');
      } finally {
        await drawingLibrary.close();
        await stageSets.close();
        await storyLibrary.close();
      }
    } finally {
      await libs.close();
      await temp.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
