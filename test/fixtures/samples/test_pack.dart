// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/sample_drawing_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/sample_drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart'
    show sampleStoryFile;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

// A small sample pack of synthetic drawings for the install tests (plan sample-stories, T1):
// one 240 × 160 drawing (a red fox, a yellow sun) with its scan record, one plate, one stage
// set and one or two stories, written with the pack's own codecs. Files by their path in the
// pack (`manifest.json`, `drawings/…`, `stories/…`).

const testDrawing = 'sample-test-meadow';
const testFox = 'sample-test-fox';
const testSun = 'sample-test-sun';
const testPlate = 'sample-test-meadow-plate';
const testStageSet = 'sample-test-set';
const testScreen = 'sample-test-screen';
const testStory = 'sample-test-story-de';
const testSecondStory = 'sample-test-story-en';

Uint8List _encode(String ext, cv.Mat mat) {
  try {
    final (ok, bytes) = cv.imencode(ext, mat);
    if (!ok) throw StateError('could not encode $ext');
    return bytes;
  } finally {
    mat.dispose();
  }
}

/// A [w] × [h] image of one colour (BGR) as JPEG.
Uint8List _jpeg(int w, int h, (double, double, double) bgr) => _encode(
    '.jpg',
    cv.Mat.fromScalar(
        h, w, cv.MatType.CV_8UC3, cv.Scalar(bgr.$1, bgr.$2, bgr.$3)));

/// A [w] × [h] sprite (opaque, one colour) and its mask (all set).
(Uint8List, Uint8List) _cut(int w, int h, (double, double, double) bgr) => (
      _encode(
          '.png',
          cv.Mat.fromScalar(h, w, cv.MatType.CV_8UC4,
              cv.Scalar(bgr.$1, bgr.$2, bgr.$3, 255))),
      _encode('.png',
          cv.Mat.fromScalar(h, w, cv.MatType.CV_8UC1, cv.Scalar.all(255))),
    );

/// The red fox's measured look (as its cut measured it).
final testFoxLook = MeasuredLook(colours: [
  ColourShare(argb: 0xFFDC0000, share: 1, word: ColourWord.red),
], brightness: 47.5, areaShare: 0.125, heightShare: 0.5);

/// The plate's measured look.
final testPlateLook = MeasuredLook(colours: [
  ColourShare(argb: 0xFFC8F0C8, share: 1, word: ColourWord.green),
], brightness: 91.25, areaShare: 1, heightShare: 1);

/// The fox's parts answer: a tail and a drawn mouth.
final testFoxParts = FigureParts(
  formatVersion: 2,
  model: 'test/model',
  costUsd: 0.0003,
  language: 'de',
  parts: [
    PartFinding(
        label: 'der Schwanz',
        box: NormRect(0.7, 0.5, 1, 0.8),
        link: PartLink.joint),
  ],
  mouth: NormRect(0.1, 0.2, 0.3, 0.3),
);

/// When the fox's parts answer came.
final testFoxPartsAt = DateTime.utc(2026, 12, 20, 10);

/// The drawing's measurement.
final testDrawingLook = MeasuredDrawing(colours: [
  ColourShare(argb: 0xFFDC0000, share: 0.75, word: ColourWord.red),
  ColourShare(argb: 0xFFFFDC00, share: 0.25, word: ColourWord.yellow),
], brightness: 90.5, paperArgb: 0xFFF0F0F0, inkShare: 0.1);

/// The test pack's sample drawing; with [automaticPlate] its plate paints out every cut-out;
/// with [measured] the drawing, the fox and the plate bring their measured looks (the sun none).
SampleDrawing testSampleDrawing(
    {bool automaticPlate = false, bool measured = true}) {
  final (foxSprite, foxMask) = _cut(60, 80, (0, 0, 220));
  final (sunSprite, sunMask) = _cut(40, 40, (0, 220, 255));
  return SampleDrawing(
    id: const DrawingId(testDrawing),
    jpeg: _jpeg(240, 160, (240, 240, 240)),
    measured: measured ? testDrawingLook : null,
    analysis: DrawingAnalysis(
      formatVersion: 2,
      model: 'test/model',
      costUsd: 0.0006,
      language: 'de',
      drawing: DrawingFindings(
          title: 'Die Wiese',
          summary: 'Ein Fuchs und die Sonne.',
          stageSetTitle: 'Auf der Wiese',
          setting: 'eine grüne Wiese'),
      figures: [
        FigureFinding(
            box: NormRect(20 / 240, 40 / 160, 80 / 240, 120 / 160),
            name: 'der Fuchs',
            role: DefaultRole.actor,
            makesSounds: true,
            orientation: FigureOrientation.sideLeft,
            what: 'ein roter Fuchs'),
        FigureFinding(
            box: NormRect(170 / 240, 10 / 160, 210 / 240, 50 / 160),
            name: 'die Sonne',
            role: DefaultRole.fixed,
            makesSounds: false,
            orientation: FigureOrientation.none,
            what: 'eine gelbe Sonne'),
        // A finding no cut-out shows (left open in the record).
        FigureFinding(
            box: NormRect(0.4, 0.8, 0.6, 0.95),
            name: 'der Stein',
            role: DefaultRole.fixed),
      ],
    ),
    analysedAt: DateTime.utc(2026, 12, 20, 9),
    cutOuts: [
      (
        id: const FigureId(testFox),
        draft: FigureDraft(
            spritePng: foxSprite,
            maskPng: foxMask,
            box: PixelBox(x: 20, y: 40, width: 60, height: 80),
            defaultRole: DefaultRole.movable,
            foundByAi: true,
            measured: measured ? testFoxLook : null),
        finding: 0,
        parts: (result: testFoxParts, analysedAt: testFoxPartsAt),
      ),
      (
        id: const FigureId(testSun),
        draft: FigureDraft(
            spritePng: sunSprite,
            maskPng: sunMask,
            box: PixelBox(x: 170, y: 10, width: 40, height: 40),
            defaultRole: DefaultRole.movable),
        finding: 1,
        parts: null,
      ),
    ],
    plates: [
      (
        id: const FigureId(testPlate),
        jpeg: _jpeg(240, 160, (200, 240, 200)),
        removed: {
          const FigureId(testFox),
          if (automaticPlate) const FigureId(testSun),
        },
        measured: measured ? testPlateLook : null,
      ),
    ],
  );
}

/// The test pack's stage set: the plate with the fox taken out, the sun placed.
StageSet testSampleStageSet() => StageSet(
      id: const StageSetId(testStageSet),
      title: 'Auf der Wiese',
      setting: 'eine grüne Wiese',
      screens: [
        StageScreen(
          id: const ScreenId(testScreen),
          base: const PlateScreenBase(FigureRef(testPlate)),
          figures: [
            PlacedFigure.placed(
                id: const PlacedFigureId('fox'),
                figure: const FigureRef(testFox),
                x: 0.3,
                y: 0.8,
                role: StageRole.actor,
                makesSounds: true,
                name: 'der Fuchs'),
            PlacedFigure.placed(
                id: const PlacedFigureId('sun'),
                figure: const FigureRef(testSun),
                x: 0.8,
                y: 0.3,
                role: StageRole.movable,
                makesSounds: false,
                name: 'die Sonne'),
          ],
        ),
      ],
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
    );

/// A sample story [id] in [language] on the test stage set's screen.
Story testSampleStory(String id, String language,
        {Iterable<SystemMark> marks = const [SystemMark.sample],
        ResourceOrigin origin = ResourceOrigin.demo}) =>
    Story(
      id: StoryId(id),
      title:
          language == 'de' ? 'Der Fuchs und die Sonne' : 'The fox and the sun',
      language: language,
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
      marks: marks,
      origin: origin,
      sources: const [DrawingRef(testDrawing)],
      content: ScriptedStory(StoryScript(
        cast: const [
          CastMember(
              id: RoleId('fox'), name: 'Fuchs', figure: FigureRef(testFox)),
        ],
        scenes: [
          Scene(
            id: 'one',
            backdrop: ScreenBackdrop(screenRefOf(
                const StageSetId(testStageSet), const ScreenId(testScreen))),
            onStage: const [
              Placement(role: RoleId('fox'), at: StagePoint(0.3, 0.8))
            ],
            timeline: [
              SayStep(const RoleSpeaker(RoleId('fox')),
                  language == 'de' ? 'Hallo, Sonne!' : 'Hello, sun!'),
            ],
          ),
        ],
      )),
    );

/// The test pack: its files by path. Pack [pack]; with [secondStory] the English story too;
/// [brokenStory] writes the German story's file damaged; with [automaticPlate] the plate is the
/// drawing's automatic one.
Map<String, Uint8List> testPack(
    {int pack = 1,
    bool secondStory = false,
    bool brokenStory = false,
    bool automaticPlate = false}) {
  Uint8List json(Object? value) => Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent(' ').convert(value)));
  final drawing =
      encodeSampleDrawing(testSampleDrawing(automaticPlate: automaticPlate));
  final stories = [testStory, if (secondStory) testSecondStory];
  return {
    'manifest.json': json({
      'format': 1,
      'pack': pack,
      'drawings': [testDrawing],
      'stageSets': [testStageSet],
      'stories': stories,
      'home': {
        'de': testStory,
        'en': secondStory ? testSecondStory : testStory
      },
      'files': const <Object?>[],
    }),
    'drawings/$testDrawing.json': json(drawing.json),
    for (final MapEntry(:key, :value) in drawing.files.entries)
      'drawings/$key': value,
    'stories/${sampleStageSetFile(testStageSet)}':
        json(encodeSampleStageSet(testSampleStageSet())),
    'stories/${sampleStoryFile(testStory)}': brokenStory
        ? Uint8List.fromList(utf8.encode('{"format": "kritzel-theater.story"'))
        : json(encodeStory(testSampleStory(testStory, 'de'))),
    if (secondStory)
      'stories/${sampleStoryFile(testSecondStory)}':
          json(encodeStory(testSampleStory(testSecondStory, 'en'))),
  };
}
