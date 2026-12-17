// SPDX-License-Identifier: AGPL-3.0-or-later

// The stage set analysis's adapter (plan stage-set-drafts, T3): one image (the contact sheet)
// and text without image data; the answer kept whole; failures one to one.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/stories/data/ai/contact_sheet.dart';
import 'package:kritzel_theater/features/stories/data/ai/openrouter_stage_set_analyzer.dart';
import 'package:kritzel_theater/features/stories/data/ai/stage_set_request.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set_analysis.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

final class _FakeGateway implements AiGateway {
  final requests = <AiRequest>[];
  final estimates = <AiRequest>[];
  Map<String, Object?> json = const {};
  AiFailure? failure;

  @override
  Future<AiResult> complete(AiRequest request) async {
    requests.add(request);
    if (failure case final failure?) throw failure;
    return AiResult(
        json: json,
        model: 'meta/answering-model',
        usage: const AiUsage(inputTokens: 10, outputTokens: 5, costUsd: 0.001));
  }

  @override
  Future<CostEstimate?> estimate(AiRequest request) async {
    estimates.add(request);
    return const CostEstimate(minUsd: 0.001, maxUsd: 0.003);
  }
}

/// A 16:9 JPEG of one colour.
Uint8List _scene(int blue, {int width = 2048, int height = 1152}) {
  final mat = cv.Mat.fromScalar(
      height, width, cv.MatType.CV_8UC3, cv.Scalar(blue.toDouble(), 120, 60));
  final (ok, jpeg) = cv.imencode('.jpg', mat);
  mat.dispose();
  expect(ok, isTrue);
  return jpeg;
}

(int, int) _size(Uint8List jpeg) {
  final mat = cv.imdecode(jpeg, cv.IMREAD_COLOR);
  final size = (mat.cols, mat.rows);
  mat.dispose();
  return size;
}

StageSetAnalysisInput _input(
        {int scenes = 2, List<SceneFigureText>? figures}) =>
    StageSetAnalysisInput(
      scenes: [for (var i = 0; i < scenes; i++) _scene(40 * i)],
      ways: [for (var i = 1; i < scenes; i++) ScreenDirection.right],
      figures: figures ??
          const [
            SceneFigureText(
                scene: 0,
                name: 'Hoppel',
                role: StageRole.actor,
                what: 'rabbit',
                summary: 'A white rabbit.',
                tags: ['kind:animal', 'mood:cheerful']),
            SceneFigureText(scene: 1, role: StageRole.fixed, what: 'tree'),
          ],
      language: 'de',
    );

void main() {
  group('contact sheet', () {
    test('one, three and six scenes: columns, long side, readable', () {
      expect([1, 2, 3, 4, 5, 6].map(contactSheetColumns), [1, 2, 2, 2, 3, 3]);
      for (final (count, width, rows) in [
        (1, 1536, 1),
        (3, 1536, 2),
        (6, 1536, 2)
      ]) {
        final sheet =
            contactSheetSync([for (var i = 0; i < count; i++) _scene(30 * i)]);
        final (w, h) = _size(sheet);
        expect(w, lessThanOrEqualTo(width), reason: '$count scenes');
        expect(w, greaterThan(width - 10));
        expect(h, lessThan(w));
        final columns = contactSheetColumns(count);
        final cell = (contactSheetLongSide - 8 * (columns - 1)) ~/ columns;
        expect(h, (cell * 9 / 16).round() * rows + 8 * (rows - 1));
      }
    });

    test('an unreadable scene is an error', () {
      expect(
          () => contactSheetSync([
                Uint8List.fromList([1, 2, 3])
              ]),
          throwsA(anything));
      expect(() => contactSheetSync(const []), throwsArgumentError);
    });
  });

  group('request', () {
    test('one image (the sheet), the figures as text without image data',
        () async {
      final gateway = _FakeGateway()
        ..json = const {
          'summary': ' Ein Hase im Wald. ',
          'tags': {
            'theme': ['friendship'],
            'setting': ['forest'],
            'style': ['Colourful'],
            'mood': ['cheerful', 'spooky'],
            'technique': <String>[],
            'colour': ['green'],
          },
          'title': 'Im Wald',
          'setting': '',
          'story': 'not asked for',
        };
      var sheets = 0;
      final analyzer =
          OpenRouterStageSetAnalyzer(gateway, sheet: (scenes) async {
        sheets++;
        expect(scenes, hasLength(2));
        return _scene(0, width: 1536, height: 432);
      });
      final input = _input();
      final cost = await analyzer.estimate(input);
      expect(cost!.maxUsd, 0.003);
      final result = await analyzer.analyze(input);
      expect(sheets, 1, reason: 'the estimate\'s sheet is reused');

      final request = gateway.requests.single;
      expect(request.slot, AiModelSlot.vision);
      expect(request.schemaName, stageSetSchemaName);
      final images = request.parts.whereType<AiImage>().toList();
      expect(images, hasLength(1));
      expect(images.single.mimeType, 'image/jpeg');
      final text = request.parts.whereType<AiText>().single.text;
      expect(text, contains('Scenes: 2.'));
      expect(text, contains('From scene 1 the way goes right to scene 2.'));
      expect(text, contains('"Hoppel" (an actor), rabbit; tags: kind:animal'));
      expect(text, contains('A white rabbit.'));
      expect(
          text, contains('Scene 2: a figure without a name (scenery), tree'));
      expect(text, isNot(contains('base64')));
      expect(request.instructions, contains('German'));
      // The schema: closed, every field required, no length limits.
      final schema = request.jsonSchema;
      expect(schema['additionalProperties'], isFalse);
      expect(schema['required'], ['summary', 'tags', 'title', 'setting']);
      expect('$schema', isNot(contains('maxLength')));
      expect(((schema['properties'] as Map)['tags'] as Map)['required'],
          stageSetTagCategories);

      // Kept whole: trimmed, fixed words mapped, others kept, unknown into extras.
      expect(result.summary, 'Ein Hase im Wald.');
      expect(result.title, 'Im Wald');
      expect(result.setting, isNull);
      expect(result.tags, [
        'style:colourful',
        'mood:cheerful',
        'mood:spooky',
        'theme:friendship',
        'setting:forest',
        'colour:green',
      ]);
      expect(result.extras, {'story': 'not asked for'});
      expect(result.model, 'meta/answering-model');
      expect(result.costUsd, 0.001);
      expect(result.language, 'de');
    });

    test('a long figure list stays under the text limit', () {
      final many = [
        for (var i = 0; i < 144; i++)
          SceneFigureText(
              scene: i % 6,
              name: 'Figure $i ${'n' * 200}',
              role: StageRole.movable,
              summary: 's' * 900),
      ];
      final text = stageSetText(_input(scenes: 6, figures: many));
      expect(text.length, lessThanOrEqualTo(stageSetMaxText));
      // With the instructions under the gateway's 20,000 characters.
      expect(stageSetInstructions('de').length + text.length,
          lessThanOrEqualTo(20000));
      expect(text, contains('more figures.'));
      expect(text, isNot(contains('s' * 900)));
    });

    test('failures map one to one; an unusable sheet sends nothing', () async {
      final gateway = _FakeGateway();
      final analyzer =
          OpenRouterStageSetAnalyzer(gateway, sheet: (_) async => _scene(0));
      final reset = DateTime.utc(2026, 12, 18);
      for (final (failure, problem) in [
        (const AiNotConnected(), StageSetAnalysisProblem.notConnected),
        (const AiNoConsent(), StageSetAnalysisProblem.noConsent),
        (const AiInvalidKey(), StageSetAnalysisProblem.invalidKey),
        (const AiNoCredit(), StageSetAnalysisProblem.noCredit),
        (
          AiRateLimited(dailyLimitResetsAt: reset),
          StageSetAnalysisProblem.rateLimited
        ),
        (const AiOffline(), StageSetAnalysisProblem.offline),
        (
          const AiProviderUnavailable(),
          StageSetAnalysisProblem.providerUnavailable
        ),
        (const AiModelUnsupported(), StageSetAnalysisProblem.modelUnsupported),
        (const AiInvalidOutput(), StageSetAnalysisProblem.invalidOutput),
      ]) {
        gateway.failure = failure;
        await expectLater(
            analyzer.analyze(_input()),
            throwsA(isA<StageSetAnalysisFailure>()
                .having((f) => f.problem, 'problem', problem)));
      }
      expect(
          stageSetFailureOf(AiRateLimited(dailyLimitResetsAt: reset))
              .dailyLimitResetsAt,
          reset);

      final broken = _FakeGateway();
      await expectLater(
          OpenRouterStageSetAnalyzer(broken,
                  sheet: (_) async => throw ArgumentError('unreadable'))
              .analyze(_input()),
          throwsA(isA<StageSetAnalysisFailure>().having((f) => f.problem,
              'problem', StageSetAnalysisProblem.imageUnusable)));
      expect(broken.requests, isEmpty);
    });
  });
}
