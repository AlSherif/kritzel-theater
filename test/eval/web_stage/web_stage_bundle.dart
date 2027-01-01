// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart'
    show measureStoredSync;
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/parts_record_codec.dart'
    show decodeFigureParts;
import 'package:kritzel_theater/features/drawings/library/data/sample_drawing_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/sample_drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart'
    show drawingLibraryProvider;
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenOfRef;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/theater_stage.dart';

// The pack format's one codec, shared with the player it writes for (the web stage package
// depends on the app, so the app cannot depend on it; plan web-stage-spike, Decision 9).
// ignore: avoid_relative_lib_imports
import '../../../webplayer/webstage/lib/src/stage_pack.dart';
import '../../support/test_photos.dart';
import '../cut_out/cut_out_paths.dart' show SheetRun;
import '../cut_out/recorded_model.dart' show modelMasksDir;
import '../story_eval.dart' show inputMaterial;
import '../story_quality/matrix.dart' show setMInputs;

// The web stage's bundle (plan web-stage-spike, T5, Decision 9): the stored stories of the
// clean-inputs runs with everything their stages ask the pictures port for, answered on the host
// by the app's own `TheaterImages` (`StageTheaterImages`) over libraries built the way the app
// builds them: each made-up drawing cut with the cut assist (the recorded scan answer in the
// story's language, the cut-out model's recorded masks), its plates painted out, installed
// through `drawings`' sample port; the inputs' stage set (the clean-inputs harness's own,
// `inputMaterial`) saved into the stage set store with the library's figures; each story made
// playable as the app makes it (`PlayableStories`: its screens resolved to their flat images).
// Nothing here is committed: the bundle goes to `build/web_stage/`.

/// The made-up drawings: the committed set's photos (a folder and a `.jpg` each).
Set<String> madeUpDrawings() => {
      for (final dir
          in Directory(committedPhotosDir).listSync().whereType<Directory>())
        if (File('${dir.path}.jpg').existsSync())
          dir.uri.pathSegments.where((s) => s.isNotEmpty).last,
    };

/// A run's story document [json] in the current story format: the clean-inputs runs wrote
/// format 6 and later runs format 7. Format 7 only adds the brief's `everyonePlays` and
/// `leftOut` (a brief without them keeps every figure in: `false` and none), and format 8
/// writes each own line with its speaker (ADR-0044: a run's `Name: words` row is that figure's
/// line by name, a row without a name the narrator's), so such a document is rebuilt in the
/// current format as the committed fixtures were (no migrations before the release; the app
/// itself reads no older format). Anything else is returned as it is.
Object? asCurrentStoryFormat(Object? json) {
  if (json is! Map<String, Object?> ||
      json['format'] != 'kritzel-theater.story' ||
      (json['version'] != 6 && json['version'] != 7)) {
    return json;
  }
  Object? row(Object? line) => line is! String
      ? line
      : switch (ownLinesOf([line]).firstOrNull) {
          null => line,
          OwnLine(:final speaker, :final text) => {
              'speaker': {
                'kind': speaker.kind,
                'figures': [
                  for (final figure in speaker.figures)
                    {'name': figure.name, 'ref': null},
                ],
              },
              'text': text,
            },
        };
  final story = json['story'];
  return {
    ...json,
    'version': 8,
    if (story is Map<String, Object?>)
      'story': {
        ...story,
        if (story['brief'] case final Map<String, Object?> brief)
          'brief': {
            'everyonePlays': false,
            'leftOut': <String>[],
            ...brief,
            if (brief['ownLines'] case final List<Object?> lines)
              'ownLines': [for (final line in lines) row(line)],
          },
      },
  };
}

/// A story the publish build refuses (Decision 9), with the reason.
final class PublishRefused implements Exception {
  const PublishRefused(this.story, this.reason);

  final String story;
  final String reason;

  @override
  String toString() => 'PublishRefused: $story: $reason';
}

/// The stories the five-way page shows (its key, `five-inputs.key.json`): per story id
/// (`writers-S.s1~little-tone-funny`) its input and letter.
Map<String, ({String input, String letter})> fiveWayStories(
        Map<String, Object?> key) =>
    {
      for (final trio in key['trios']! as List)
        for (final letter in const ['A', 'B', 'C', 'D', 'E'])
          if ((trio as Map)[letter] case final String id)
            id: (input: trio['input']! as String, letter: letter),
    };

/// The story of a run file, checked for the publish build (Decision 9): its [id] must be on the
/// five-way page ([fiveWay]), its input one of the [madeUp] drawings, its record valid, its story
/// must decode and pass `stories`' rules, and every figure and screen it names must be of that
/// drawing. Anything else throws [PublishRefused]: the build fails.
Story checkedForPublish(String id, Map<String, Object?> record,
    Map<String, ({String input, String letter})> fiveWay, Set<String> madeUp) {
  final page = fiveWay[id];
  if (page == null) {
    throw PublishRefused(id, 'not on the five-way page (five-inputs.key.json)');
  }
  final input = record['input'];
  if (input is! String || !madeUp.contains(input)) {
    throw PublishRefused(id, 'its drawing "$input" is not a made-up drawing');
  }
  if (record['valid'] != true) {
    throw PublishRefused(id, 'the run marked it invalid');
  }
  final Story story;
  try {
    story = decodeStory(asCurrentStoryFormat(record['story']));
  } on Object catch (e) {
    throw PublishRefused(id, 'it does not decode ($e)');
  }
  final content = story.content;
  if (content is! ScriptedStory ||
      validateScript(content.script) is! ValidScript) {
    throw PublishRefused(id, 'it breaks the script rules');
  }
  for (final ref in [
    ...figureRefsOf(content.script),
    ...screenRefsOf(content.script)
  ]) {
    if (!ref.startsWith('$input/')) {
      throw PublishRefused(id, '"$ref" is not of its drawing $input');
    }
  }
  return story;
}

/// Every figure [script] names: the cast, the placements, transformations, particles and
/// canvas items.
Set<String> figureRefsOf(StoryScript script) {
  final found = <String>{for (final c in script.cast) c.figure.id};
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case TransformStep(:final to):
          found.add(to.id);
        case ParticlesStep(spec: ParticleSpec(:final sprite?)):
          found.add(sprite.id);
        case TogetherStep(:final steps):
          walk(steps);
        default:
          break;
      }
    }
  }

  for (final scene in script.scenes) {
    for (final placement in scene.onStage) {
      if (placement.figure case final figure?) found.add(figure.id);
    }
    for (final backdrop in [scene.backdrop, scene.travel?.tile]) {
      if (backdrop case CanvasBackdrop(:final items)) {
        found.addAll(items.map((i) => i.figure.id));
      }
    }
    walk([...?scene.travel?.during, ...scene.timeline]);
  }
  return found;
}

/// Every stage set screen [script] names.
Set<String> screenRefsOf(StoryScript script) => {
      for (final scene in script.scenes)
        for (final backdrop in [scene.backdrop, scene.travel?.tile])
          if (backdrop case ScreenBackdrop(:final screen)) screen.id,
    };

/// Every drawing [script] shows (after its screens were resolved).
Set<String> drawingRefsOf(StoryScript script) => {
      for (final scene in script.scenes)
        for (final backdrop in [scene.backdrop, scene.travel?.tile])
          if (backdrop case ImageBackdrop(:final drawing)) drawing.id,
    };

/// The libraries of one bundle build, wired as the app wires them (the app's providers over
/// in-memory stores in a temporary folder).
final class BundleLibraries {
  BundleLibraries._(
      this.root, this.drawings, this.stageSets, this.stories, this.container);

  static Future<BundleLibraries> open() async {
    final root = await Directory.systemTemp.createTemp('web_stage_bundle');
    final drawings = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${root.path}/drawings')));
    final db = StoriesDatabase(NativeDatabase.memory());
    final stageSets = DriftStageSetLibrary(
        db, () async => Directory('${root.path}/stories'),
        closeDatabase: false);
    final stories = DriftStoryLibrary(db);
    final container = ProviderContainer(overrides: [
      drawingLibraryProvider.overrideWithValue(drawings),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
    ]);
    return BundleLibraries._(root, drawings, stageSets, stories, container);
  }

  final Directory root;
  final DriftDrawingLibrary drawings;
  final DriftStageSetLibrary stageSets;
  final DriftStoryLibrary stories;
  final ProviderContainer container;

  Future<void> close() async {
    container.dispose();
    await drawings.close();
    await stageSets.close();
    await stories.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  }

  /// [story] made playable as the app makes it (its screens resolved), with the pictures port
  /// the app's theater gets for it (`story_play.dart`).
  Future<({StoryScript script, TheaterImages images})> playable(
      Story story) async {
    final playable = await container.read(playableStoriesProvider).of(story);
    // The story's stage set, as the app reads it from the brief; a story of the clean-inputs
    // runs names none there (its request named the stage set), so its screens name it.
    final sets = {
      ...?story.brief?.stageSets,
      if (story.content case ScriptedStory(:final script))
        for (final screen in screenRefsOf(script))
          if (screenOfRef(ScreenRef(screen)) case final named?) named.set,
    };
    final set = sets.length == 1
        ? await container.read(stageSetCatalogProvider).stageSet(sets.single)
        : null;
    final setting = set?.setting;
    return (
      script: playable.script,
      images: StageTheaterImages(container.read(figureCatalogProvider),
          container.read(stageSetCatalogProvider),
          palettes: playable.palettes,
          setting: [if (setting != null && setting.trim().isNotEmpty) setting]),
    );
  }
}

/// A made-up drawing installed for one scan language: the drawing's id in the library, and the
/// story figure references (`<photo>/<finding>`) by library figure id.
typedef InstalledDrawing = ({
  String photo,
  String language,
  DrawingId drawing,
  Map<String, String> aliases,
});

/// The recorded scan answer of [photo] in [language] (the clean-inputs runs read the answer in
/// the story's language).
DrawingAnalysis scanOf(String photo, String language) {
  final json = jsonDecode(
          File('${scanAnswersDirOf(language)}/$photo.json').readAsStringSync())
      as Map<String, Object?>;
  return parseScan(json['raw']! as Map<String, Object?>,
      model: (json['answeredBy'] ?? json['model'])! as String,
      language: language);
}

/// Serves the cut-out model's recorded masks (recorded on the German answer's boxes) for the
/// boxes of another answer of the same sheet: each box gets the mask of the German finding it
/// overlaps most (box IoU at least 0.5); none otherwise.
final class _NearestRecordedModel implements FigureModel {
  _NearestRecordedModel(this.photo, this.recorded);

  final String photo;
  final List<FigureFinding> recorded;

  @override
  Future<bool> available() async =>
      Directory('$modelMasksDir/$photo').existsSync();

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) async {
    NormBox norm(NormRect r) => (x0: r.x0, y0: r.y0, x1: r.x1, y1: r.y1);
    return [
      for (final box in boxes)
        () {
          var best = -1;
          var bestIou = 0.5;
          for (final (i, f) in recorded.indexed) {
            final b = f.box;
            if (b == null) continue;
            final iou = boxIou(norm(b), norm(box));
            if (iou >= bestIou) {
              best = i;
              bestIou = iou;
            }
          }
          final file = File('$modelMasksDir/$photo/$best.png');
          if (best < 0 || !file.existsSync()) return null;
          final mask = readMaskSync(file.readAsBytesSync());
          if (mask.width != image.width || mask.height != image.height) {
            return null;
          }
          return mask.isEmpty ? null : mask;
        }(),
    ];
  }
}

/// The plate id of a drawing that paints out [removed] of its cut-outs [all] (the sample pack's
/// naming).
String _plateId(String drawing, Set<int> removed, Set<int> all) =>
    removed.containsAll(all)
        ? '$drawing-plate'
        : '$drawing-plate-${(removed.toList()..sort()).join('-')}';

/// Installs the made-up drawing [photo] for scan [language] into [libs] and saves the clean-inputs
/// stage set over it (screen `s1`: the photo with its cut-outs taken out and placed where they
/// were drawn, the fixed ones fixed), as the app would hold them after a scan and "make a stage
/// set".
Future<InstalledDrawing> installMadeUp(
    BundleLibraries libs, String photo, String language,
    {void Function(String)? say}) async {
  final truth = loadTruth().firstWhere((t) => t.name == photo);
  final run = SheetRun.of(truth);
  final analysis = scanOf(photo, language);
  final drawingId = 'web-$photo-$language';
  String figureOf(int finding) => '$drawingId-$finding';
  final model = language == 'de'
      ? _NearestRecordedModel(photo, analysis.figures)
      : _NearestRecordedModel(photo, scanOf(photo, 'de').figures);
  final assisted = [
    for (final f in await run.assisted(analysis, model: model))
      if (f.ai != null) f,
  ]..sort((a, b) => a.ai!.finding.compareTo(b.ai!.finding));
  final cuts = cutOutSync(run.drawing, [for (final f in assisted) f.mask]);
  // The recorded parts answers (mouths) of the German scan's findings (the sample photos only).
  final partsFile = File('$photosDir/parts-answers/$photo.json');
  final parts = language == 'de' && partsFile.existsSync()
      ? (jsonDecode(partsFile.readAsStringSync()) as Map)['figures'] as Map
      : const {};
  final cutOuts = <SampleCutOut>[];
  for (final (i, figure) in assisted.indexed) {
    final cut = cuts[i];
    if (cut == null) continue;
    final finding = figure.ai!.finding;
    final recorded = parts['$finding'];
    cutOuts.add((
      id: FigureId(figureOf(finding)),
      draft: draftOf(figure, cut),
      finding: finding,
      parts: recorded == null
          ? null
          : (
              result: decodeFigureParts(jsonEncode(recorded)),
              analysedAt: DateTime.utc(2026, 12, 30),
            ),
    ));
  }
  final cutFindings = {for (final c in cutOuts) c.finding!};
  // The plate the clean-inputs screen stands on: every cut-out painted out. The screen places
  // every cut-out (the live ones and, as the harness shows them to the writer, the fixed ones
  // where they were drawn), and the app's screen rule takes a placed figure as gone from its
  // plate: the flat image paints a fixed one back, and a light or a cloud plays as a layer of
  // its own. On a plate that still showed them, a sun stood twice, once painted and lit as a
  // plate light and once as the layer (the owner's check of story C).
  SamplePlate plateOf(Set<int> removed) => (
        id: FigureId(_plateId(drawingId, removed, cutFindings)),
        jpeg: removeActorsSync(run.drawing, [
          for (final c in cutOuts)
            if (removed.contains(c.finding))
              (box: c.draft.box, maskPng: c.draft.maskPng),
        ]),
        removed: {
          for (final c in cutOuts)
            if (removed.contains(c.finding)) c.id
        },
        measured: null,
      );
  final plates = <SamplePlate>[
    if (cutFindings.isNotEmpty) plateOf(cutFindings),
  ];
  final whole =
      PixelBox(x: 0, y: 0, width: run.drawingWidth, height: run.drawingHeight);
  final measured = measureStoredSync((
    jpeg: run.drawing,
    drawing: true,
    sprites: [for (final p in plates) (whole, p.jpeg)],
  ));
  final sample = SampleDrawing(
    id: DrawingId(drawingId),
    jpeg: run.drawing,
    measured: measured.drawing,
    analysis: analysis,
    analysedAt: DateTime.utc(2026, 12, 30),
    cutOuts: cutOuts,
    plates: [
      for (final (i, p) in plates.indexed)
        (
          id: p.id,
          jpeg: p.jpeg,
          removed: p.removed,
          measured: measured.figures[i]
        ),
    ],
  );
  final encoded = encodeSampleDrawing(sample);
  final files = {
    '$drawingId.json': utf8.encode(jsonEncode(encoded.json)),
    ...encoded.files,
  };
  await PackSampleDrawings(libs.drawings,
          BackgroundPlates(libs.drawings, const OpenCvActorRemover()))
      .install((path) async => Uint8List.fromList(files[path]!), [drawingId]);

  // The clean-inputs harness's stage set for this drawing, with the library's figures.
  final input = setMInputs([photo], language: language).single;
  final harness = inputMaterial(input).stageSets.single;
  final basePlate = FigureId(cutFindings.isEmpty
      ? drawingId
      : _plateId(drawingId, cutFindings, cutFindings));
  String mapped(FigureRef ref) {
    final finding = int.parse(ref.id.substring(photo.length + 1));
    return figureOf(finding);
  }

  final cut = {for (final c in cutOuts) c.id.value};
  final set = StageSet(
    id: harness.id,
    title: harness.title,
    setting: harness.setting,
    screens: [
      for (final screen in harness.screens)
        StageScreen(
          id: screen.id,
          base: PlateScreenBase(FigureRef(basePlate.value)),
          figures: [
            for (final f in screen.figures)
              if (cut.contains(mapped(f.figure)))
                PlacedFigure.placed(
                  id: f.id,
                  figure: FigureRef(mapped(f.figure)),
                  x: f.x,
                  y: f.y,
                  scale: f.scale,
                  facing: f.facing,
                  role: f.role,
                  makesSounds: f.makesSounds,
                  name: f.name,
                ),
          ],
          way: screen.way,
        ),
    ],
    createdAt: harness.createdAt,
    updatedAt: harness.updatedAt,
  );
  await libs.stageSets.save(set);
  say?.call('$photo ($language): ${cutOuts.length} cut-outs of '
      '${analysis.figures.length} findings, ${plates.length} plates');
  return (
    photo: photo,
    language: language,
    drawing: DrawingId(drawingId),
    aliases: {
      for (final c in cutOuts) '$photo/${c.finding}': c.id.value,
    },
  );
}

/// A story to bundle: its published id, where it stands on the ratings page, the pack its
/// pictures go into, and the story itself.
typedef BundleStory = ({
  String id,
  String input,
  String? letter,
  String? group,
  String? writer,
  String pack,
  Story story,
});

/// Collects packs and writes the bundle (Decision 9): `index.json`, `stories/<id>.json` (each
/// story as the stage plays it: its screens resolved), `packs/<name>.json`.
final class BundleWriter {
  BundleWriter(this.mode);

  /// `publish` or `local`.
  final String mode;

  final _figures = <String, Map<String, FigureImage>>{};
  final _aliases = <String, Map<String, String>>{};
  final _drawings = <String, Map<String, PackedDrawing>>{};
  final _stories = <Map<String, Object?>>[];
  final _files = <String, Story>{};

  /// What is missing: a figure or drawing a story names that its pack has no picture for.
  final missing = <String, List<String>>{};

  /// Adds [story], played on [libs]; its figures' answers come from the drawings' library
  /// figures ([installed]'s aliases).
  Future<void> add(BundleStory story, BundleLibraries libs,
      {Map<String, String> aliases = const {}}) async {
    final playable = await libs.playable(story.story);
    final images = playable.images;
    final figures = _figures[story.pack] ??= {};
    final packAliases = _aliases[story.pack] ??= {};
    final drawings = _drawings[story.pack] ??= {};
    packAliases.addAll(aliases);
    final asked = <String>{
      for (final ref in figureRefsOf(playable.script)) aliases[ref] ?? ref,
      // Every cut-out of the drawing: a pack serves every story of its drawing.
      ...aliases.values,
    };
    final shown = drawingRefsOf(playable.script);
    for (final ref in shown) {
      if (drawings.containsKey(ref)) continue;
      final answers = await PackedDrawing.ask(images, DrawingRef(ref));
      if (answers == null) {
        (missing[story.id] ??= []).add('drawing $ref');
        continue;
      }
      drawings[ref] = answers;
      for (final light in answers.lights) {
        if (light case LayerLight(:final figure)) asked.add(figure.id);
      }
      for (final cloud in answers.clouds) {
        if (cloud case LayerCloud(:final figure)) asked.add(figure.id);
      }
    }
    for (final key in asked) {
      if (figures.containsKey(key)) continue;
      final image = await images.figure(FigureRef(key));
      if (image == null) {
        (missing[story.id] ??= []).add('figure $key');
        continue;
      }
      figures[key] = image;
    }
    final played = story.story.withContent(ScriptedStory(playable.script));
    final file = 'stories/${story.id}.json';
    _files[file] = Story(
      id: StoryId(story.id),
      title: played.title,
      language: played.language,
      audience: played.audience,
      createdAt: played.createdAt,
      updatedAt: played.updatedAt,
      content: played.content,
    );
    _stories.add({
      'id': story.id,
      'input': story.input,
      if (story.letter != null) 'letter': story.letter,
      'title': played.title,
      'language': played.language,
      'audience': played.audience.id,
      'file': file,
      'packs': ['packs/${story.pack}.json'],
      if (story.group != null) 'group': story.group,
      if (story.writer != null) 'writer': story.writer,
    });
  }

  /// Writes the bundle into [dir] (emptied first).
  void write(Directory dir) {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    void put(String path, Object json) => File('${dir.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(json));
    put('index.json', {
      'format': stageIndexFormat,
      'version': stageIndexVersion,
      'mode': mode,
      'stories': _stories,
    });
    for (final MapEntry(key: path, value: story) in _files.entries) {
      put(path, encodeStory(story));
    }
    for (final name in _figures.keys) {
      put(
          'packs/$name.json',
          StagePack(
                  name: name,
                  figures: _figures[name]!,
                  aliases: _aliases[name]!,
                  drawings: _drawings[name]!)
              .toJson());
    }
  }

  /// The stories added so far, as `index.json` lists them.
  List<Map<String, Object?>> get stories => List.unmodifiable(_stories);
}
