// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/find_parts_use_case.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/analysis_codec.dart'
    show decodeAnalysis, encodeAnalysis;
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart'
    show measureStoredSync;
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/parts_record_codec.dart'
    show decodeFigureParts, encodeFigureParts;
import 'package:kritzel_theater/features/drawings/library/data/sample_drawing_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show FigureField;
import 'package:kritzel_theater/features/drawings/library/domain/sample_drawings.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart'
    show balancedParts, takenOutFigures;
import 'package:kritzel_theater/features/stories/stage_sets/domain/start_size.dart'
    show hugeFigures;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/domain/script_author.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_making.dart'
    show StoryMaking;
import 'package:kritzel_theater/features/stories/writing/domain/story_request.dart';

import '../../test/eval/ai_wishes_report.dart' show askedJson;
import '../../test/eval/cut_out/cut_out_paths.dart';
import '../../test/eval/cut_out/recorded_model.dart';
import '../../test/features/stories/writing/look_vocabulary_fixture.dart'
    show shippedVocabulary;
import '../../test/support/test_photos.dart';
import 'sample_balance.dart';
import 'sample_polish.dart';
import 'sample_names_en.dart';
import 'sample_recipe.dart';
import '../../test/features/stories/playwright/craft_deck_fixture.dart';

// The sample pack's build (plan sample-stories, Decision 1), with the app's own code:
// 1. drawings: each made-up photo straightened as the scan does, its recorded AI scan answer of the
//    default model, the cut assist with the cut-out model's recorded masks and the review's
//    drafts (`draftOf`, with the cuts' measured looks), every sample figure named in English
//    (`sampleNamesEn`, Decision 8: the scan record's names); its automatic plate and the plates its
//    stage sets stand on painted with the app's fill, so the device paints none at first start;
//    the drawing and its plates measured as adding and storing them measures them;
// 2. the drawings installed through `drawings`' sample port into libraries in a temporary
//    folder; the parts and mouths of their actors asked as the one-tap chain asks them (paid,
//    once; the answers recorded in the repository) or applied from the recorded answers; the
//    stage sets made as "make a stage set" makes them (the scan's draft hints);
// 3. stories written by the app's writer from each recipe's brief (paid; the answers kept
//    outside the repository), or read back from those answers;
// 4. each story polished with the editor's edit operations, stored with the `sample` mark, the
//    mark of the maker's picks (`made-from-picks`) and origin demo (the store checks it), then the pack written with its manifest.

/// The temporary libraries the build stores into, as the app does on a device.
final class SampleLibraries {
  SampleLibraries._(
      this.root, this.drawings, this.db, this.stageSets, this.stories);

  static Future<SampleLibraries> open(Directory root) async {
    final drawings = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${root.path}/drawings')),
        clock: () => sampleDate);
    final db = StoriesDatabase(NativeDatabase.memory());
    return SampleLibraries._(
      root,
      drawings,
      db,
      DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'),
          clock: () => sampleDate, closeDatabase: false),
      DriftStoryLibrary(db, clock: () => sampleDate),
    );
  }

  final Directory root;
  final DriftDrawingLibrary drawings;
  final StoriesDatabase db;
  final DriftStageSetLibrary stageSets;
  final DriftStoryLibrary stories;

  late final material = StoryMaterial(drawings, stageSets,
      looks: shippedVocabulary, deck: shippedDeck);

  Future<void> close() async {
    await drawings.close();
    await stageSets.close();
    await stories.close();
  }
}

/// The figures [recipe]'s screens take out of drawing [drawing], by finding: the scan's draft
/// (every finding not fixed) plus the recipe's fixed ones.
Set<int> takenOutFindings(DrawingAnalysis analysis, ScreenRecipe screen) => {
      for (final (i, f) in analysis.figures.indexed)
        if ((f.role ?? DefaultRole.fixed) != DefaultRole.fixed) i,
      ...screen.alsoOut,
    };

/// The plate id of the screens that take [removed] out of [drawing] (all its cut-outs: its
/// automatic plate).
String plateId(String drawing, Set<int> removed, Set<int> all) =>
    removed.containsAll(all)
        ? '$drawing-plate'
        : '$drawing-plate-${(removed.toList()..sort()).join('-')}';

/// Step 1: the sample drawings, per photo of [photos].
Future<List<SampleDrawing>> buildSampleDrawings(
    {List<PhotoRecipe> photos = photoRecipes,
    void Function(String)? say}) async {
  final truths = {for (final t in loadTruth()) t.name: t};
  final drawings = <SampleDrawing>[];
  for (final recipe in photos) {
    final run = SheetRun.of(truths[recipe.photo]!);
    final analysis = recordedScan(recordedModels.first.dir, recipe.photo)!;
    final figures = [
      for (final f in await run.assisted(analysis,
          model: RecordedFigureModel(
              modelMasksDir, recipe.photo, analysis.figures)))
        if (f.ai != null) f,
    ]..sort((a, b) => a.ai!.finding.compareTo(b.ai!.finding));
    final cuts = cutOutSync(run.drawing, [for (final f in figures) f.mask]);
    final cutOuts = <SampleCutOut>[];
    for (final (i, figure) in figures.indexed) {
      final cut = cuts[i];
      if (cut == null) continue;
      final finding = figure.ai!.finding;
      var draft = draftOf(figure, cut);
      if (recipe.familyNames[finding] case final familyName?) {
        // The family's name, in English like every sample figure's (Decision 8).
        draft = FigureDraft(
          spritePng: draft.spritePng,
          maskPng: draft.maskPng,
          box: draft.box,
          defaultRole: draft.defaultRole,
          name: englishName(recipe.figure(finding), recorded: familyName),
          makesSounds: draft.makesSounds,
          orientation: draft.orientation,
          familyEdited: {...draft.familyEdited, FigureField.name},
          foundByAi: draft.foundByAi,
          measured: draft.measured,
        );
      }
      cutOuts.add((
        id: FigureId(recipe.figure(finding)),
        draft: draft,
        finding: finding,
        parts: null,
      ));
    }
    final cutFindings = {for (final c in cutOuts) c.finding!};
    // The plates its stage sets' screens stand on.
    final plates = <String, SamplePlate>{};
    for (final set in stageSetRecipes) {
      for (final screen in set.screens.where((s) => s.drawing == recipe.id)) {
        final removed =
            takenOutFindings(analysis, screen).intersection(cutFindings);
        final id = plateId(recipe.id, removed, cutFindings);
        if (plates.containsKey(id)) continue;
        final masks = [
          for (final c in cutOuts)
            if (removed.contains(c.finding))
              (box: c.draft.box, maskPng: c.draft.maskPng),
        ];
        plates[id] = (
          id: FigureId(id),
          jpeg: removeActorsSync(run.drawing, masks),
          removed: {for (final f in removed) FigureId(recipe.figure(f))},
          measured: null,
        );
      }
    }
    // The automatic plate (every cut-out painted out), as a scan's save leaves it: shipped,
    // so the first start paints no plate (TASKS.md, pack 2 follow-up; PR #195).
    final automatic = plateId(recipe.id, cutFindings, cutFindings);
    if (cutOuts.isNotEmpty && !plates.containsKey(automatic)) {
      plates[automatic] = (
        id: FigureId(automatic),
        jpeg: removeActorsSync(run.drawing, [
          for (final c in cutOuts) (box: c.draft.box, maskPng: c.draft.maskPng),
        ]),
        removed: {for (final c in cutOuts) c.id},
        measured: null,
      );
    }
    // Measured as adding a drawing and storing a plate measure them (the cut-outs' looks come
    // with their drafts), so the first start measures nothing (plan sample-pack-artefacts, G2).
    final whole = PixelBox(
        x: 0, y: 0, width: run.drawingWidth, height: run.drawingHeight);
    final measured = measureStoredSync((
      jpeg: run.drawing,
      drawing: true,
      sprites: [for (final p in plates.values) (whole, p.jpeg)],
    ));
    say?.call('${recipe.id}: ${cutOuts.length} cut-outs of '
        '${analysis.figures.length} findings, ${plates.length} plates');
    drawings.add(SampleDrawing(
      id: DrawingId(recipe.id),
      jpeg: run.drawing,
      measured: measured.drawing,
      // The family's names are the drafts' (above); the scan record names the others.
      analysis: withEnglishNames(analysis, {
        for (final c in cutOuts)
          if (!recipe.familyNames.containsKey(c.finding))
            c.finding!: c.id.value,
      }),
      analysedAt: sampleDate,
      cutOuts: cutOuts,
      plates: [
        for (final (i, p) in plates.values.indexed)
          (
            id: p.id,
            jpeg: p.jpeg,
            removed: p.removed,
            measured: measured.figures[i],
          ),
      ],
    ));
  }
  return drawings;
}

/// The English name of the sample figure [figure] (Decision 8, [sampleNamesEn]); null where the
/// scan named it none ([recorded] null). Throws for a figure without an entry, and for an entry
/// that names a figure the scan left unnamed or leaves a named one without a name.
String? englishName(String figure, {required String? recorded}) {
  if (!sampleNamesEn.containsKey(figure)) {
    throw StateError('No English name for the sample figure $figure');
  }
  final name = sampleNamesEn[figure];
  if ((name == null) != (recorded == null)) {
    throw StateError('$figure: the English name "$name" for "$recorded"');
  }
  return name;
}

/// [analysis] with the English name ([englishName]) of every finding a sample figure shows
/// ([figures]: its id by finding), as the pack's scan record (applied at install, so the
/// figures and the stage sets' screens carry it); the other findings and every other text stay
/// as recorded (German). Rewritten in the record's own JSON, so nothing else changes.
DrawingAnalysis withEnglishNames(
    DrawingAnalysis analysis, Map<int, String> figures) {
  final json = jsonDecode(encodeAnalysis(analysis)) as Map<String, Object?>;
  final findings = json['figures']! as List<Object?>;
  for (final MapEntry(key: finding, value: figure) in figures.entries) {
    final f = findings[finding]! as Map<String, Object?>;
    f['name'] = englishName(figure, recorded: f['name'] as String?);
  }
  return decodeAnalysis(jsonEncode(json));
}

/// The pack's drawings' part: files by path in the pack.
Map<String, Uint8List> drawingFiles(List<SampleDrawing> drawings) => {
      for (final d in drawings)
        ...() {
          final encoded = encodeSampleDrawing(d);
          return {
            'drawings/${d.id.value}.json': _json(encoded.json),
            for (final MapEntry(:key, :value) in encoded.files.entries)
              'drawings/$key': value,
          };
        }(),
    };

/// Step 2a: [drawings] installed through `drawings`' sample port.
Future<void> installDrawings(
    SampleLibraries libs, List<SampleDrawing> drawings) async {
  final files = drawingFiles(drawings);
  final there = await PackSampleDrawings(libs.drawings,
          BackgroundPlates(libs.drawings, const OpenCvActorRemover()))
      .install((path) async => files['drawings/$path']!,
          [for (final d in drawings) d.id.value]);
  if (there.length != drawings.length) {
    throw StateError(
        'Installed ${there.length} of ${drawings.length} drawings');
  }
}

/// The recorded parts answers of the made-up photos (plan sample-pack-artefacts, Decision 3):
/// `<photo>.json` each.
final String partsAnswersDir = '$photosDir/parts-answers';

/// The language the parts are asked in: the scan records' (the pack's drawings were scanned as
/// by a German family).
const samplePartsLanguage = 'de';

/// Step 2c: the parts and mouths of the actors of [drawings] (installed into [libs]), as the
/// one-tap chain asks them ([FindParts.actorsOf], [FindParts.forActors]; per drawing). A photo
/// with a recorded answer in [answers] gets it applied (no request); one without is asked with
/// [analyzer] (paid; null: left without parts) while the answers stay within [budgetUsd], and
/// every answer (parts, a failure, an actor left out) is recorded there, never dropped. Returns
/// [drawings] with each cut-out's parts answer and what the requests cost.
Future<({List<SampleDrawing> drawings, double spentUsd})> findSampleParts(
    SampleLibraries libs, List<SampleDrawing> drawings,
    {List<PhotoRecipe> photos = photoRecipes,
    DrawingAnalyzer? analyzer,
    Directory? answers,
    double budgetUsd = 0.05,
    void Function(String)? say}) async {
  final dir = answers ?? Directory(partsAnswersDir);
  final pending =
      <({PhotoRecipe recipe, Drawing drawing, List<Figure> actors})>[];
  for (final recipe in photos) {
    final drawing = await libs.drawings.drawing(DrawingId(recipe.id));
    if (drawing == null) continue;
    final file = File('${dir.path}/${recipe.photo}.json');
    if (file.existsSync()) {
      final recorded =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      // A record with an actor left out or failed is not replayed as if it were whole: the
      // pack would ship actors without parts.
      final skipped = recorded['skipped'] as int? ?? 0;
      final failed = recorded['failed'] as Map<String, Object?>? ?? const {};
      if (skipped > 0 || failed.isNotEmpty) {
        throw StateError('${file.path}: $skipped actors left out and '
            '${failed.length} failed; ask them again (delete the record) first');
      }
      final figures = recorded['figures']! as Map<String, Object?>;
      for (final MapEntry(:key, :value) in figures.entries) {
        await libs.drawings.applyParts(FigureId(recipe.figure(int.parse(key))),
            decodeFigureParts(jsonEncode(value)),
            analysedAt: sampleDate);
      }
      say?.call('${recipe.id}: ${figures.length} recorded parts answers');
      continue;
    }
    if (analyzer == null) continue;
    final actors = await FindParts(analyzer: analyzer, library: libs.drawings)
        .actorsOf(await libs.drawings.figures(drawing: drawing.id));
    if (actors.isNotEmpty) {
      pending.add((recipe: recipe, drawing: drawing, actors: actors));
    }
  }
  var spent = 0.0;
  if (analyzer == null || pending.isEmpty) {
    return (drawings: await _withParts(libs, drawings), spentUsd: spent);
  }
  // What the requests can cost at most (one per drawing for up to [drawingPartsActors] actors,
  // each bound with the gateway's repair and word retry): nothing is asked when it could pass
  // the budget (the plan's stop condition). While asking, [FindParts.forActors] also sends a
  // request only while the answers so far plus its bound stay within it, and an actor left
  // out stops the build.
  var most = 0.0, least = 0.0;
  for (final p in pending) {
    for (var from = 0; from < p.actors.length; from += drawingPartsActors) {
      final cost = await analyzer.estimatePartsBound(
          asking: PartsAsking.perDrawing,
          language: samplePartsLanguage,
          figures: math.min(drawingPartsActors, p.actors.length - from));
      if (cost == null) throw StateError('No estimate for the parts requests');
      most += cost.maxUsd;
      least += cost.minUsd;
    }
  }
  say?.call('Parts: ${pending.length} drawings, '
      '${pending.fold(0, (n, p) => n + p.actors.length)} actors, '
      '\$${least.toStringAsFixed(4)} to \$${most.toStringAsFixed(4)} at most '
      '(budget \$${budgetUsd.toStringAsFixed(4)})');
  if (most > budgetUsd) {
    throw StateError('Budget: the parts requests could cost '
        '\$${most.toStringAsFixed(4)}, more than \$${budgetUsd.toStringAsFixed(4)}');
  }
  for (final (:recipe, :drawing, :actors) in pending) {
    int findingOf(FigureId id) =>
        int.parse(id.value.substring(recipe.id.length + 1));
    final file = File('${dir.path}/${recipe.photo}.json');
    final asked = await FindParts(analyzer: analyzer, library: libs.drawings)
        .forActors(drawing, actors,
            language: samplePartsLanguage, budgetUsd: budgetUsd - spent);
    spent += asked.spentUsd;
    final found = <String, Object?>{};
    final failed = <String, Object?>{};
    for (final MapEntry(:key, :value) in asked.outcomes.entries) {
      switch (value) {
        case PartsStored(:final result):
          found['${findingOf(key)}'] =
              jsonDecode(encodeFigureParts(result.result));
        case PartsFailed(:final failure):
          failed['${findingOf(key)}'] = failure.runtimeType.toString();
      }
    }
    dir.createSync(recursive: true);
    file.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert({
          'version': 1,
          'description': 'The parts answers of the sample pack\'s actors of this '
              'made-up photo (plan sample-pack-artefacts, Decision 3): per finding '
              'index of the recorded scan, the parsed answer as the parts record '
              'stores it; failed and skipped actors listed too.',
          'photo': recipe.photo,
          'language': samplePartsLanguage,
          'asking': oneTapPartsAsking.name,
          'actors': [for (final a in actors) findingOf(a.id)],
          'spentUsd': asked.spentUsd,
          'figures': found,
          'failed': failed,
          'skipped': asked.skipped,
        })}\n');
    say?.call('${recipe.id}: ${found.length} of ${actors.length} actors with '
        'parts, ${failed.length} failed, ${asked.skipped} skipped, '
        '\$${asked.spentUsd.toStringAsFixed(4)} (total \$${spent.toStringAsFixed(4)})');
    if (asked.skipped > 0) {
      throw StateError('Budget: ${asked.skipped} actors of ${recipe.id} left '
          'without parts (\$${spent.toStringAsFixed(4)} spent)');
    }
  }
  return (drawings: await _withParts(libs, drawings), spentUsd: spent);
}

/// [drawings] with each cut-out's parts answer as stored in [libs].
Future<List<SampleDrawing>> _withParts(
        SampleLibraries libs, List<SampleDrawing> drawings) async =>
    [
      for (final d in drawings)
        SampleDrawing(
          id: d.id,
          jpeg: d.jpeg,
          measured: d.measured,
          analysis: d.analysis,
          analysedAt: d.analysedAt,
          cutOuts: [
            for (final c in d.cutOuts)
              (
                id: c.id,
                draft: c.draft,
                finding: c.finding,
                parts: switch (await libs.drawings.partsRecord(c.id)) {
                  null => null,
                  final record => (
                      result: record.result,
                      analysedAt: record.analysedAt
                    ),
                },
              ),
          ],
          plates: d.plates,
        ),
    ];

/// Step 2b: the stage sets of [recipes], made from the installed drawings as "make a stage set"
/// makes them, and stored.
Future<List<StageSet>> makeStageSets(SampleLibraries libs,
    {List<StageSetRecipe> recipes = stageSetRecipes}) async {
  final sets = <StageSet>[];
  for (final recipe in recipes) {
    final screens = <StageScreen>[];
    for (final (i, screen) in recipe.screens.indexed) {
      final drawing = (await libs.drawings.drawing(DrawingId(screen.drawing)))!;
      final record = (await libs.drawings.analysis(drawing.id))!;
      final cutOuts = await libs.drawings.figures(drawing: drawing.id);
      final cutFindings = {
        for (final f in cutOuts)
          int.parse(f.id.value.substring(screen.drawing.length + 1)),
      };
      final removed =
          takenOutFindings(record.analysis, screen).intersection(cutFindings);
      final plate = plateId(screen.drawing, removed, cutFindings);
      final taken = {for (final f in removed) FigureId('${screen.drawing}-$f')};
      // Balanced as "make a stage set" balances them (plan figure-balancing, pack 3).
      final parts = takenOutFigures(drawing, cutOuts, taken);
      final balanced = balancedParts(
          (await libs.drawings.figure(FigureId(plate)))!, cutOuts, parts,
          huge: await hugeFigures(libs.drawings, parts));
      screens.add(StageScreen(
        id: ScreenId('${recipe.id}-$i'),
        base: PlateScreenBase(FigureRef(plate)),
        figures: [
          for (final (j, placed) in balanced.indexed)
            PlacedFigure(
              id: PlacedFigureId('${recipe.id}-$i-$j'),
              figure: placed.figure,
              x: placed.x,
              y: placed.y,
              scale: placed.scale,
              facing: placed.facing,
              role: placed.role,
              makesSounds: placed.makesSounds,
              name: placed.name,
            ),
        ],
        way: i == 0 ? null : ScreenWay(toward: ScreenDirection.right),
      ));
    }
    final first = (await libs.drawings
            .drawingMetadata(DrawingId(recipe.screens.first.drawing)))
        ?.description;
    sets.add(await libs.stageSets.save(StageSet(
      id: StageSetId(recipe.id),
      title: recipe.title ?? first?.stageSetTitle,
      setting: recipe.setting ?? first?.setting,
      screens: screens,
      createdAt: sampleDate,
      updatedAt: sampleDate,
    )));
  }
  return sets;
}

/// One written story as kept outside the repository: what was asked and what the writer
/// answered (the mapped script in the storage format, the answer as the model wrote it).
Map<String, Object?> answerRecord(StoryRecipe recipe, String language,
        StoryBrief brief, AuthoredStory story) =>
    {
      'story': recipe.storyId(language),
      'language': language,
      'brief': {
        'prompt': brief.prompt,
        'ownLines': [for (final line in brief.ownLines) '$line'],
        'tone': brief.tone,
        'genre': brief.genre,
        'seed': brief.seed,
        'stageSets': [for (final s in brief.stageSets) s.value],
      },
      'title': story.title,
      'storyLanguage': story.language,
      'outline': [
        for (final o in story.outline) {'scene': o.scene, 'summary': o.summary}
      ],
      'takenFromBackground': story.takenFromBackground.length,
      'needs': story.needs,
      'asked': askedJson(story.asked),
      'model': story.model,
      'costUsd': story.costUsd,
      'sends': story.sends,
      'answer': story.answer,
      'script': encodeStory(Story(
        id: StoryId(recipe.storyId(language)),
        title: story.title,
        language: story.language,
        createdAt: sampleDate,
        updatedAt: sampleDate,
        content: ScriptedStory(story.script),
      )),
    };

/// Step 3 (paid): writes the stories of [recipes] with [author] into [answers] (one JSON per
/// story id); a story already answered there is not written again. Stops before a write whose
/// estimate would pass [budgetUsd] (with what was [spent] before). Returns the spend.
Future<double> writeStories(
    SampleLibraries libs, ScriptAuthor author, Directory answers,
    {List<StoryRecipe> recipes = storyRecipes,
    double budgetUsd = 0.40,
    double spent = 0,
    void Function(String)? say}) async {
  answers.createSync(recursive: true);
  for (final recipe in recipes) {
    for (final language in recipe.languages) {
      final file = File('${answers.path}/${recipe.storyId(language)}.json');
      if (file.existsSync()) continue;
      final brief = recipe.brief(language);
      final build = await libs.material.build(brief, language: language);
      if (build is! StoryRequestReady) {
        say?.call('${recipe.storyId(language)}: too much material ($build)');
        continue;
      }
      final estimate = await author.estimateCostUsd(build.request) ?? 0.05;
      if (spent + estimate > budgetUsd) {
        say?.call('Budget: stopped before ${recipe.storyId(language)} '
            '(${spent.toStringAsFixed(4)} spent, estimate ${estimate.toStringAsFixed(4)})');
        return spent;
      }
      try {
        final story = await author.write(build.request);
        spent += story.costUsd ?? estimate;
        file.writeAsStringSync(const JsonEncoder.withIndent(' ')
            .convert(answerRecord(recipe, language, brief, story)));
        say?.call('${recipe.storyId(language)}: "${story.title}", '
            '${story.script.scenes.length} scenes, ${story.sends} sends, '
            '\$${(story.costUsd ?? 0).toStringAsFixed(4)} (total \$${spent.toStringAsFixed(4)})');
      } on AuthorProblem catch (problem) {
        // Kept too (never dropped): what the writer answered and why the app refused it.
        spent += problem.costUsd ?? 0;
        File('${answers.path}/${recipe.storyId(language)}.problem.json')
            .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
          'story': recipe.storyId(language),
          'problem': problem.runtimeType.toString(),
          'detail': problem.toString(),
          'costUsd': problem.costUsd,
          'sends': problem.sends,
          'answer': problem.answer,
        }));
        say?.call('${recipe.storyId(language)}: ${problem.runtimeType} '
            '(total \$${spent.toStringAsFixed(4)})');
      }
    }
  }
  return spent;
}

/// Step 4: the stories of [recipes] read from [answers], polished ([samplePolish]) and stored
/// as samples. A recipe without an answer is left out (named in [missing]).
Future<List<Story>> buildStories(SampleLibraries libs, Directory answers,
    {List<StoryRecipe> recipes = storyRecipes,
    List<String>? missing,
    void Function(String)? say}) async {
  final stories = <Story>[];
  final balance = await _storyBalance(libs);
  for (final recipe in recipes) {
    for (final language in recipe.languages) {
      final id = recipe.storyId(language);
      final file = File('${answers.path}/$id.json');
      if (!file.existsSync()) {
        missing?.add(id);
        continue;
      }
      final record =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final written = decodeStory(record['script']);
      var script = (written.content as ScriptedStory).script;
      for (final edit in samplePolish[id] ?? const <SampleEdit>[]) {
        script = switch (edit.apply(script)) {
          Edited(:final script) || Unchanged(:final script) => script,
          EditRefused(:final reason) => throw StateError(
              '$id: the polish "${edit.what}" was refused ($reason)'),
        };
      }
      // Rebalanced once on the balanced stage sets (plan figure-balancing, pack 3).
      script = balancedScript(script,
          pictureOf: (screen) => balance.pictures[screen.id],
          aspectOf: (figure) => balance.aspects[figure.id],
          hugeOf: (figure) => balance.huge.contains(figure.id));
      final brief = recipe.brief(language);
      final sources = await libs.material.drawingsOf(brief.stageSets);
      final story = await libs.stories.save(Story(
        id: StoryId(id),
        title: sampleTitles[id] ?? written.title,
        language: written.language,
        createdAt: sampleDate,
        updatedAt: sampleDate,
        // The maker's picks made it (chosen stage sets and a brief), as `draftOf` marks it.
        marks: [SystemMark.sample, StoryMaking.picks.mark],
        sources: sources,
        origin: ResourceOrigin.demo,
        brief: brief,
        content: ScriptedStory(script),
      ));
      say?.call('$id: "${story.title}" stored');
      stories.add(story);
    }
  }
  return stories;
}

/// What [balancedScript] reads of the libraries: every stored screen's picture on the stage (by
/// screen ref), every figure's aspect and the figures whose size class is `huge` (by id).
Future<
    ({
      Map<String, PictureArea> pictures,
      Map<String, double> aspects,
      Set<String> huge
    })> _storyBalance(SampleLibraries libs) async {
  final figures = {
    for (final f in await libs.drawings.figures(withPlates: true)) f.id.value: f
  };
  final pictures = <String, PictureArea>{};
  for (final set in await libs.stageSets.stageSets()) {
    for (final screen in set.screens) {
      if (screen.base case PlateScreenBase(:final plate)) {
        if (figures[plate.id] case final p?) {
          pictures[screenRefOf(set.id, screen.id).id] =
              containedInFlat(p.box.width, p.box.height);
        }
      }
    }
  }
  final cutOuts = [
    for (final f in figures.values)
      if (f.plate == null) f
  ];
  final huge = await hugeFigures(libs.drawings, [
    for (final f in cutOuts)
      PlacedFigure(
          figure: FigureRef(f.id.value),
          x: 0.5,
          y: 0.5,
          role: StageRole.actor,
          makesSounds: false),
  ]);
  return (
    pictures: pictures,
    aspects: {
      for (final f in cutOuts)
        if (f.box.width > 0 && f.box.height > 0)
          f.id.value: f.box.width / f.box.height,
    },
    huge: {for (final f in huge) f.value},
  );
}

/// The pack's stories' part: files by path in the pack.
Map<String, Uint8List> storyFiles(List<StageSet> sets, List<Story> stories) => {
      for (final s in sets)
        'stories/${sampleStageSetFile(s.id.value)}':
            _json(encodeSampleStageSet(s)),
      for (final s in stories)
        'stories/${sampleStoryFile(s.id.value)}': _json(encodeStory(s)),
    };

/// Writes the pack into [out] (replacing it): the files and `manifest.json` with each file's
/// size and SHA-256; the home plays [home] per language.
void writePack(Directory out,
    {required List<SampleDrawing> drawings,
    required List<StageSet> sets,
    required List<Story> stories,
    required Map<String, String> home}) {
  if (out.existsSync()) out.deleteSync(recursive: true);
  final files = {...drawingFiles(drawings), ...storyFiles(sets, stories)};
  final paths = files.keys.toList()..sort();
  for (final path in paths) {
    File('${out.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(files[path]!);
  }
  File('${out.path}/manifest.json').writeAsBytesSync(_json({
    'format': 1,
    'pack': samplePackVersion,
    'drawings': [for (final d in drawings) d.id.value],
    'stageSets': [for (final s in sets) s.id.value],
    'stories': [for (final s in stories) s.id.value],
    'home': home,
    'files': [
      for (final path in paths)
        {
          'path': path,
          'bytes': files[path]!.length,
          'sha256': sha256.convert(files[path]!).toString(),
        },
    ],
  }));
}

Uint8List _json(Object? value) => Uint8List.fromList(
    utf8.encode('${const JsonEncoder.withIndent(' ').convert(value)}\n'));
