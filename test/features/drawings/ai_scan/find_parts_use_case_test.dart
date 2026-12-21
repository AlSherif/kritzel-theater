// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/drawing_parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/drawing_parts_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/find_parts_use_case.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart';

import 'fake_analyzer.dart';

// Finding the parts and mouths of a drawing's actors (plan mouths, T3): the use case with a fake
// analyzer and library, per figure (every actor asked in order, a failure goes on, a stop, the
// budget) and per drawing (one request, each answer stored per figure), and the per-drawing
// request and parser (boxes mapped from the picture into each figure).

final _drawing = Drawing(
    id: DrawingId('d1'),
    createdAt: DateTime.utc(2026, 12, 21),
    widthPx: 1000,
    heightPx: 800);

Figure _figure(String id, DefaultRole role,
        {int x = 0, int y = 0, int w = 300, int h = 400}) =>
    Figure(
        id: FigureId(id),
        drawing: _drawing.id,
        name: id,
        defaultRole: role,
        box: PixelBox(x: x, y: y, width: w, height: h),
        createdAt: DateTime.utc(2026, 12, 21));

class _Library implements DrawingLibrary {
  _Library(List<Figure> figures) : stored = {for (final f in figures) f.id: f};

  final Map<FigureId, Figure> stored;
  final applied = <FigureId, FigureParts>{};
  final notStorable = <FigureId>{};
  final noSprite = <FigureId>{};

  @override
  Future<Figure?> figure(FigureId id) async => stored[id];

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      noSprite.contains(id) ? null : Uint8List(1);

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async => Uint8List(1);

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async => null;

  @override
  Future<bool> canStoreParts(FigureId id) async => !notStorable.contains(id);

  @override
  Future<StoredParts> applyParts(FigureId id, FigureParts parts,
      {DateTime? analysedAt}) async {
    applied[id] = parts;
    return StoredParts(result: parts, analysedAt: DateTime.utc(2026, 12, 21));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final knight = _figure('knight', DefaultRole.actor);
  final ball = _figure('ball', DefaultRole.movable, x: 400);
  final tree = _figure('tree', DefaultRole.fixed, x: 700);
  final bird = _figure('bird', DefaultRole.actor, w: 80, h: 60);

  group('per figure', () {
    test('asks every actor in order; fixed and too small ones are not asked',
        () async {
      final library = _Library([knight, ball, tree, bird]);
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm'],
            mouth: NormRect(0.4, 0.2, 0.6, 0.3), costUsd: 0.0003),
      ]);
      final parts = FindParts(analyzer: analyzer, library: library);
      final actors = await parts.actorsOf([knight, ball, tree, bird]);
      expect(actors.map((f) => f.name), ['knight', 'ball']);
      final result = await parts.forActors(_drawing, actors,
          language: 'de', asking: PartsAsking.perFigure);
      expect(analyzer.partsSent.map((i) => i.name), ['knight', 'ball']);
      expect(result.found, 2);
      expect(result.spentUsd, closeTo(0.0006, 1e-12));
      expect(library.applied[knight.id]!.mouth, NormRect(0.4, 0.2, 0.6, 0.3));
    });

    test('uses the roles as stored after the scan applied its own', () async {
      final library = _Library([_figure('knight', DefaultRole.fixed)]);
      final parts =
          FindParts(analyzer: FakeAnalyzer(const []), library: library);
      expect(await parts.actorsOf([knight]), isEmpty,
          reason: 'the scan made it scenery after the save');
    });

    test('a failed request leaves that figure without parts and goes on',
        () async {
      final library = _Library([knight, ball]);
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        const AnalysisProviderUnavailable(),
        partsAnswer(['arm']),
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight, ball],
              language: 'en', asking: PartsAsking.perFigure);
      expect(result.outcomes[knight.id], isA<PartsFailed>());
      expect(result.outcomes[ball.id], isA<PartsStored>());
      expect((result.found, result.failed), (1, 1));
    });

    test('a figure that can\'t be prepared fails alone, within a budget',
        () async {
      final library = _Library([knight, ball])..noSprite.add(knight.id);
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm'])
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight, ball],
              language: 'en', asking: PartsAsking.perFigure, budgetUsd: 1);
      expect(result.outcomes[knight.id], isA<PartsFailed>());
      expect(result.outcomes[ball.id], isA<PartsStored>());
      expect(result.skipped, 0);
    });

    test('a record a newer version wrote is not paid for', () async {
      final library = _Library([knight])..notStorable.add(knight.id);
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm'])
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight],
              language: 'en', asking: PartsAsking.perFigure);
      expect(analyzer.partsSent, isEmpty);
      expect((result.outcomes[knight.id]! as PartsFailed).failure,
          isA<AnalysisNotStored>());
    });

    test('a stop ends it after the running request', () async {
      final library = _Library([knight, ball]);
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm'])
      ])
        ..gate = Completer<void>();
      var stop = false;
      final done = FindParts(analyzer: analyzer, library: library).forActors(
          _drawing, [knight, ball],
          language: 'en', asking: PartsAsking.perFigure, cancelled: () => stop);
      await Future<void>.delayed(Duration.zero);
      stop = true;
      analyzer.gate!.complete();
      final result = await done;
      expect(result.stopped, isTrue);
      expect(analyzer.partsSent, hasLength(1));
      expect(library.applied.keys, [knight.id], reason: 'its answer is kept');
    });

    test('within the budget: actors past it are left without parts', () async {
      final library =
          _Library([knight, ball, _figure('cat', DefaultRole.actor)]);
      // Each request may cost 0.002 at most; answers cost 0.0003 each.
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm'], costUsd: 0.0003)
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [...library.stored.values],
              language: 'en', asking: PartsAsking.perFigure, budgetUsd: 0.0025);
      // 0 + 0.002 ≤ 0.0025, 0.0003 + 0.002 ≤ 0.0025, 0.0006 + 0.002 > 0.0025.
      expect(analyzer.partsSent, hasLength(2));
      expect(result.skipped, 1);
      expect(result.spentUsd, closeTo(0.0006, 1e-12));
    });

    test('the bound: twelve figures per figure, eight per drawing request',
        () async {
      final analyzer = FakeAnalyzer(const []);
      final parts = FindParts(analyzer: analyzer, library: _Library(const []));
      expect(
          await parts.boundUsd(language: 'de', asking: PartsAsking.perFigure),
          closeTo(0.002 * partsBoundActors, 1e-12));
      // 12 actors: two per-drawing requests of up to eight (the one-tap default).
      expect(await parts.boundUsd(language: 'de'), closeTo(0.004, 1e-12));
      analyzer.partsBound = null;
      expect(await parts.boundUsd(language: 'de'), isNull);
    });
  });

  group('per drawing', () {
    test('one request; each answer stored per figure; one left out fails',
        () async {
      final library = _Library([knight, ball]);
      final analyzer = FakeAnalyzer(const [], drawingPartsAnswers: [
        [
          partsAnswer(['arm'], mouth: NormRect(0.4, 0.2, 0.6, 0.3)),
          null,
        ]
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight, ball],
              language: 'de', asking: PartsAsking.perDrawing);
      expect(analyzer.drawingPartsSent, hasLength(1));
      final input = analyzer.drawingPartsSent.single;
      expect(input.actors.first.box, NormRect(0, 0, 0.3, 0.5));
      expect(input.actors.last.box, NormRect(0.4, 0, 0.7, 0.5));
      expect(result.outcomes[knight.id], isA<PartsStored>());
      expect(result.outcomes[ball.id], isA<PartsFailed>());
      expect(analyzer.partsSent, isEmpty);
    });

    test('more than eight actors go in further requests; a stop between them',
        () async {
      final many = [
        for (var i = 0; i < 10; i++)
          _figure('a$i', DefaultRole.actor, x: i * 90)
      ];
      final library = _Library(many);
      final analyzer = FakeAnalyzer(const [], drawingPartsAnswers: [
        [
          for (var i = 0; i < 8; i++) partsAnswer(['arm'], costUsd: 0.0001)
        ],
        [
          for (var i = 0; i < 2; i++) partsAnswer(['arm'], costUsd: 0.0001)
        ],
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, many, language: 'de');
      expect(analyzer.drawingPartsSent.map((i) => i.actors.length), [8, 2]);
      expect(result.found, 10);
      expect(result.spentUsd, closeTo(0.001, 1e-12));

      var stop = false;
      final again = FakeAnalyzer(const [], drawingPartsAnswers: [
        [
          for (var i = 0; i < 8; i++) partsAnswer(['arm'])
        ],
      ])
        ..gate = Completer<void>();
      final done = FindParts(analyzer: again, library: library)
          .forActors(_drawing, many, language: 'de', cancelled: () => stop);
      await Future<void>.delayed(Duration.zero);
      stop = true;
      again.gate!.complete();
      final stopped = await done;
      expect(stopped.stopped, isTrue);
      expect(again.drawingPartsSent, hasLength(1));
      expect(stopped.found, 8, reason: 'the running request is kept');
    });

    test('within the budget: a request that could pass it is not sent',
        () async {
      final library = _Library([knight, ball]);
      final analyzer = FakeAnalyzer(const [], drawingPartsAnswers: [
        [
          partsAnswer(['arm']),
          partsAnswer(['arm'])
        ]
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight, ball],
              language: 'de', budgetUsd: 0.001);
      expect(analyzer.drawingPartsSent, isEmpty);
      expect(result.skipped, 2);
    });

    test('an answer without a reported cost counts at its maximum', () async {
      final library = _Library([knight, ball]);
      final analyzer = FakeAnalyzer(const [], drawingPartsAnswers: [
        [null, null]
      ]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight, ball], language: 'de', budgetUsd: 1);
      expect(result.failed, 2);
      expect(result.spentUsd, greaterThan(0),
          reason: 'the request was paid for though no entry matched');
    });

    test('a failed request leaves every actor without parts', () async {
      final library = _Library([knight, ball]);
      final analyzer = FakeAnalyzer(const [],
          drawingPartsAnswers: [const AnalysisRateLimited()]);
      final result = await FindParts(analyzer: analyzer, library: library)
          .forActors(_drawing, [knight, ball],
              language: 'de', asking: PartsAsking.perDrawing);
      expect(result.failed, 2);
      expect(library.applied, isEmpty);
    });
  });

  group('the per-drawing request and parser', () {
    final actors = [
      PartsActor(box: NormRect(0.2, 0.2, 0.6, 0.6), name: 'Mimi', what: 'cat'),
      PartsActor(box: NormRect(0.6, 0.0, 1.0, 1.0)),
    ];

    test('the picture, then the actors as text', () {
      final request =
          drawingPartsRequest(Uint8List.fromList([1, 2]), 'de', actors);
      expect(request.schemaName, drawingPartsSchemaName);
      expect(request.maxOutputTokens, drawingPartsMaxOutputTokens);
      expect(
          drawingPartsActorsText(actors),
          'The figures (number: the box around it as fractions of the picture, '
          '[x0, y0, x1, y1]):\n'
          '1: box [0.200, 0.200, 0.600, 0.600], called "Mimi", it is: cat\n'
          '2: box [0.600, 0.000, 1.000, 1.000]');
      expect(drawingPartsInstructions('de'), contains('in German'));
      expect(
          drawingPartsInstructions('en'), contains('mouth: [x0, y0, x1, y1]'));
    });

    test('maps boxes from the picture into each figure; keeps what is odd', () {
      final answers = parseDrawingParts({
        'figures': [
          {
            'figure': 2,
            'parts': <Object?>[],
            'mouth': <Object?>[],
          },
          {
            'figure': 1,
            'parts': [
              {
                'label': 'head',
                'summary': '',
                // Reaches past the figure's box on the left.
                'box': [0.1, 0.2, 0.4, 0.4],
                'attach': [0.3, 0.4],
                'attachedTo': -1,
                'link': 'joint',
              },
            ],
            'mouth': [0.3, 0.3, 0.4, 0.35],
          },
          {'figure': 7, 'parts': <Object?>[], 'mouth': <Object?>[]},
        ],
        'note': 'n',
      }, model: 'm', costUsd: 0.002, language: 'en', actors: actors);
      expect(answers, hasLength(2));
      final cat = answers[0]!;
      expect(cat.mouth!.x0, closeTo(0.25, 1e-9));
      expect(cat.mouth!.y1, closeTo(0.375, 1e-9));
      final head = cat.parts.single;
      expect(head.box!.x0, 0, reason: 'clamped to the figure');
      expect(head.box!.x1, closeTo(0.5, 1e-9));
      expect(head.extras['box'], [0.1, 0.2, 0.4, 0.4],
          reason: 'the picture\'s value is kept');
      expect(head.attach!.x, closeTo(0.25, 1e-9));
      expect(cat.costUsd, closeTo(0.001, 1e-12), reason: 'shared by two');
      expect(cat.extras['drawingAnswer'], {
        'note': 'n',
        'figures': [
          {'figure': 7, 'parts': <Object?>[], 'mouth': <Object?>[]},
        ],
      });
      expect(answers[1]!.mouth, isNull);
      expect(answers[1]!.parts, isEmpty);

      // A thin mouth on a small figure: under the picture's smallest box, kept in the figure.
      final small = [PartsActor(box: NormRect(0.1, 0.1, 0.25, 0.3))];
      final thin = parseDrawingParts({
        'figures': [
          {
            'figure': 1,
            'parts': <Object?>[],
            'mouth': [0.15, 0.2, 0.2, 0.206],
          },
        ],
      }, model: 'm', language: 'en', actors: small);
      expect(thin.single!.mouth, isNotNull);
      expect(thin.single!.mouth!.height, closeTo(0.03, 1e-9));
      expect(
          () => parseDrawingParts(const {},
              model: 'm', language: 'en', actors: actors),
          throwsA(isA<AnalysisInvalidOutput>()));
    });
  });
}
