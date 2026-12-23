// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/test_photos.dart';
import 'ai_scan_eval.dart';

/// The evaluation's dry run (plan ai-scan-contract, Decision 7): the whole harness on two test
/// photos against a fake OpenRouter (two scan answers, one malformed; one parts answer, one
/// broken; a free model refused for the data policy), checking the metrics, the report, the raw
/// answers and the overlays. Runs in every `flutter test`; nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

/// A fake OpenRouter: the model list, and per schema a sequence of answers.
MockClient _fakeOpenRouter(TruthPhoto dog) {
  var scans = 0, parts = 0;
  return MockClient((request) async {
    expect(request.headers['Authorization'],
        request.url.path.endsWith('/models') ? isNull : 'Bearer $_fakeKey');
    if (request.url.path.endsWith('/models')) {
      Map<String, Object?> model(String id, String price) => {
            'id': id,
            'name': id,
            'architecture': {
              'input_modalities': ['text', 'image']
            },
            'supported_parameters': ['response_format', 'structured_outputs'],
            'pricing': {'prompt': price, 'completion': price},
          };
      return _json({
        'data': [
          model('test/paid', '0.000001'),
          model('test/broken', '0.000001'),
          model('test/free:free', '0'),
        ]
      });
    }
    final body = jsonDecode(request.body) as Map<String, Object?>;
    if ((body['model']! as String).endsWith(':free')) {
      return _json({
        'error': {
          'code': 404,
          'message':
              'No endpoints found matching your data policy (Free model training).'
        }
      }, 404);
    }
    if (body['model'] == 'test/broken') {
      return _json({
        'error': {
          'code': 400,
          'message': 'Provider returned error',
          'metadata': {
            'raw':
                '{"error":{"message":"maxLength is not supported ($_fakeKey)"}}',
            'provider_name': 'Anthropic',
          },
        }
      }, 400);
    }
    final schema =
        ((body['response_format']! as Map)['json_schema']! as Map)['name'];
    String content;
    if (schema == 'drawing_analysis') {
      scans++;
      final dogBox = dog.actors.single.box;
      final ball = dog.items.firstWhere((i) => i.name == 'ball').box;
      content = scans == 1
          ? jsonEncode({
              'figures': [
                {
                  'what': 'dog',
                  'box': [dogBox.x0, dogBox.y0, dogBox.x1, dogBox.y1],
                  'name': 'Bello',
                  'role': 'actor',
                  'view': 'side_left',
                  'sizeClass': 'small',
                  'tags': {
                    'kind': ['animal'],
                    'mood': ['calm'],
                  },
                },
                {
                  'what': 'ball',
                  'box': [ball.x0, ball.y0, ball.x1, ball.y1],
                  'role': 'movable',
                },
                {
                  'what': 'cloud',
                  'box': [2, 2, 3, 3],
                  'role': 'fixed',
                },
                {
                  'what': 'speck',
                  'box': [0.9, 0.9, 0.99, 0.99],
                  'role': 'fixed',
                },
              ],
              'drawing': {
                'title': 'A dog with a ball',
                'tags': {
                  'theme': ['animals'],
                  'technique': ['pencil'],
                },
              },
            })
          : 'Sorry, here is a dog: {';
    } else {
      parts++;
      content = parts == 1
          ? jsonEncode({
              'parts': [
                {
                  'label': 'tail',
                  'box': [0.7, 0.4, 1.0, 0.7],
                  'attach': [0.7, 0.5],
                  'attachedTo': null,
                  'link': 'joint',
                },
                {
                  'label': 'head',
                  'box': [0.0, 0.0, 0.4, 0.4],
                  'attach': [1.3, 0.4],
                  'attachedTo': 7,
                  'link': 'joint',
                },
              ],
            })
          : jsonEncode({'pieces': []});
    }
    return _json({
      'model': 'test/paid-2026',
      'choices': [
        {
          'finish_reason': 'stop',
          'message': {'content': content},
        }
      ],
      'usage': {'prompt_tokens': 1000, 'completion_tokens': 200, 'cost': 0.002},
    });
  });
}

void main() {
  final truth = loadTruth();
  final dog = truth.firstWhere((p) => p.name == 'dog-on-a-rug-sideways');
  final elephant =
      truth.firstWhere((p) => p.name == 'painted-elephant-with-balloons');

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ai_scan_eval_'));
  tearDown(() => dir.deleteSync(recursive: true));

  EvalConfig config({double budgetUsd = 2.0}) => EvalConfig(
        apiKey: _fakeKey,
        models: ['test/paid', 'test/free:free', 'test/broken'],
        photos: [dog, elephant],
        budgetUsd: budgetUsd,
        language: 'en',
        minValidForParts: 1,
        reportPath: '${dir.path}/docs/ai-scan.md',
        rawDir: '${dir.path}/docs/ai-scan',
        overlayDir: '${dir.path}/build/ai-scan-parts',
      );

  test('the dry run measures, reports and draws', () async {
    final clients = <RecordingClient>[];
    final runs = await runEvaluation(config(), http: () {
      final client = RecordingClient(_fakeOpenRouter(dog), _fakeKey);
      clients.add(client);
      return client;
    });

    expect(clients.every((c) => c.privacyViolations == 0), isTrue,
        reason: 'every chat request carries data_collection: deny');

    final free = runs.firstWhere((r) => r.model == 'test/free:free');
    expect(free.qualifies, isFalse);
    expect(free.scans, hasLength(1), reason: 'skipped after the refusal');
    expect(free.parts, isEmpty);

    final paid = runs.firstWhere((r) => r.model == 'test/paid');
    expect(paid.scans.map((c) => c.failure), [null, 'AiInvalidOutput']);
    expect(paid.scans.first.scan!.model, 'test/paid-2026');
    expect(paid.scans.first.costUsd, 0.002);
    expect(paid.parts.map((c) => c.failure), [null, 'AnalysisInvalidOutput']);
    expect(
        paid.parts.first.parts!.parts.map((p) => p.attachedTo), [null, null]);
    expect(partsDefects(paid.parts.first),
        (brokenLinks: 1, attachOutside: 1, withoutBox: 0));
    expect(paid.costUsd, closeTo(0.008, 1e-9));

    final score = PhotoScore(dog, paid.scans.first.scan);
    expect((score.actors05, score.actors03, score.actors), (1, 1, 1));
    expect((score.items05, score.items03), (1, 1));
    expect(score.unmatched, 2, reason: 'the speck and the cloud without box');
    expect(score.withoutBox, 1);
    expect((score.roleAgreements, score.roleChecks), (2, 2));
    expect(PhotoScore(elephant, null).actors03, 0);

    final report = File('${dir.path}/docs/ai-scan.md').readAsStringSync();
    expect(report, startsWith('---\ntype: Evaluation\n'));
    expect(report, contains('## Summary: the scan'));
    expect(report, contains('| `test/paid` |'));
    expect(report, contains('1/2 (50 %)'), reason: 'actor recall over both');
    expect(report, contains('refused: No endpoints found'));
    expect(report, contains('## Summary: the parts'));
    expect(report, contains('tail (joint → body)'));
    expect(report, contains('### dog-on-a-rug-sideways'));
    expect(report, contains('dog · Bello · actor · small · side'));
    expect(report, contains('theme:animals'));
    expect(report, contains('2/4 (1 without box)'));
    expect(report, contains('cloud · – · fixed · – · – · no box'));
    expect(report, contains('extras: `{"box":[2,2,3,3]}`'));
    expect(report, contains('## Errors'));
    expect(
        report,
        contains('`test/broken` (2×): AiProviderUnavailable · HTTP 400 · '
            'Provider returned error · provider Anthropic · provider says: '));
    expect(report, contains('maxLength is not supported (<key>)'));
    final broken = runs.firstWhere((r) => r.model == 'test/broken');
    expect(broken.scans.first.record.provider, 'Anthropic');
    expect(report, isNot(contains(_fakeKey)));

    final raw =
        File('${dir.path}/docs/ai-scan/test-paid/dog-on-a-rug-sideways.json');
    final rawJson = jsonDecode(raw.readAsStringSync()) as Map<String, Object?>;
    expect((rawJson['parsed']! as Map)['figures'], hasLength(4));
    expect(rawJson['finishReason'], 'stop');
    expect(
        File('${dir.path}/docs/ai-scan/test-paid/painted-elephant-with-balloons.json')
            .readAsStringSync(),
        contains('AiInvalidOutput'));
    expect(
        File('${dir.path}/docs/ai-scan/test-paid/dog-on-a-rug-sideways-parts.json')
            .existsSync(),
        isTrue);
    for (final file
        in Directory('${dir.path}/docs').listSync(recursive: true)) {
      if (file is File) {
        expect(file.readAsStringSync(), isNot(contains(_fakeKey)));
      }
    }

    expect(
        File('${dir.path}/build/ai-scan-parts/test-paid/dog-on-a-rug-sideways-0.png')
            .existsSync(),
        isTrue);
    expect(
        File('${dir.path}/build/ai-scan-boxes/test-paid/dog-on-a-rug-sideways.png')
            .existsSync(),
        isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
      'parts on the cut-outs (plan figure-parts): no scans, each actor cut out '
      'and sent on white, sizes reported', () async {
    final base = config();
    final runs = await runEvaluation(
        EvalConfig(
          apiKey: _fakeKey,
          models: ['test/paid'],
          photos: [dog, elephant],
          language: 'de',
          partsOnCutouts: true,
          reportPath: '${dir.path}/build/ai-scan-parts-cutout.md',
          rawDir: '${dir.path}/build/ai-scan',
          overlayDir: base.overlayDir,
        ),
        http: () => RecordingClient(_fakeOpenRouter(dog), _fakeKey));
    final paid = runs.single;
    expect(paid.scans, isEmpty);
    expect(paid.parts.map((c) => c.failure), [null, 'AnalysisInvalidOutput']);
    for (final call in paid.parts) {
      expect(call.sent, isNotNull);
      expect(call.longSide, greaterThan(AnalysisLimits.minPartsLongSide));
      expect(call.cutFrom, isNotNull);
    }
    final sent = cv.imdecode(paid.parts.first.sent!, cv.IMREAD_COLOR);
    expect(math.max(sent.cols, sent.rows), lessThanOrEqualTo(768));
    // Laid on white: the corners of a cut-out are paper-white, not black.
    final corner = sent.at<cv.Vec3b>(0, 0);
    expect([corner.val1, corner.val2, corner.val3], everyElement(255));
    sent.dispose();
    final report =
        File('${dir.path}/build/ai-scan-parts-cutout.md').readAsStringSync();
    expect(report, contains('### By size'));
    expect(report, contains('tail (joint → body)'));
    expect(report, isNot(contains(_fakeKey)));
    final raw = jsonDecode(File(
            '${dir.path}/build/ai-scan/test-paid/dog-on-a-rug-sideways-parts.json')
        .readAsStringSync()) as Map<String, Object?>;
    expect((raw['actors']! as List).single,
        containsPair('cutFrom', isA<String>()));
    expect(
        File('${dir.path}/build/ai-scan-parts/test-paid/dog-on-a-rug-sideways-0.png')
            .existsSync(),
        isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the budget guard stops new requests', () async {
    final runs = await runEvaluation(config(budgetUsd: 0.001),
        http: () => RecordingClient(_fakeOpenRouter(dog), _fakeKey));
    final paid = runs.firstWhere((r) => r.model == 'test/paid');
    expect(paid.scans.map((c) => c.failure), [null, 'skipped: budget']);
    expect(paid.parts.every((c) => c.failure == 'skipped: budget'), isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  group('metrics', () {
    NormBox box(double x0, double y0, double x1, double y1) =>
        (x0: x0, y0: y0, x1: x1, y1: y1);

    test('greedy matching is one-to-one, best pairs first', () {
      final truth = [box(0, 0, 0.5, 0.5), box(0.4, 0, 0.9, 0.5)];
      final answers = [box(0.05, 0, 0.55, 0.5), box(0, 0, 0.9, 0.5)];
      final matches = greedyMatch(truth, answers, 0.3);
      expect(matches.map((m) => (m.$1, m.$2)), [(0, 0), (1, 1)]);
      expect(greedyMatch(truth, answers, 0.9), isEmpty);
    });

    test('roles: the README judgement calls count either way', () {
      final tanks = truth.firstWhere((p) => p.name == 'sea-animals-in-tanks');
      final rock = tanks.items.firstWhere((i) => i.name == 'rock');
      final castle = tanks.items.firstWhere((i) => i.name == 'castle');
      final plant = tanks.items.firstWhere((i) => i.name == 'sea plant');
      expect(expectedRoles(tanks.name, rock),
          {DefaultRole.movable, DefaultRole.fixed});
      expect(expectedRoles(tanks.name, castle), {DefaultRole.movable});
      expect(expectedRoles(tanks.name, plant), {DefaultRole.fixed});
      expect(
          expectedRoles(tanks.name, tanks.actors.first), {DefaultRole.actor});
      for (final key in roleJudgementCalls.keys) {
        final [photo, item] = key.split('/');
        expect(
            truth
                .firstWhere((p) => p.name == photo)
                .items
                .any((i) => i.name == item),
            isTrue,
            reason: '$key names an item of expected.json');
      }
    });

    test('models: the list file, an override, slugs and free models', () {
      final models = evalModels();
      expect(models.first, 'anthropic/claude-haiku-5.5@low');
      expect(models, contains('google/gemini-3.8-flash'));
      expect(models, contains('google/gemini-3.8-flash@low'));
      expect(models.where(isFree), hasLength(4));
      expect(models.where((m) => !isFree(m)), hasLength(15));
      expect(evalModels(override: ' a/b , c/d:free,'), ['a/b', 'c/d:free']);
      expect(modelSlug('meta/muse-ember-1.1:free'), 'meta-muse-ember-1.1-free');
      expect(modelSlug('meta/muse-ember-1.1:free@low'),
          'meta-muse-ember-1.1-free-low');
      expect(modelIdOf('meta/muse-ember-1.1:free@low'),
          'meta/muse-ember-1.1:free');
      expect(effortOf('meta/muse-ember-1.1:free@low'), 'low');
      expect(effortOf('meta/muse-ember-1.1:free'), isNull);
      expect(isFree('meta/muse-ember-1.1:free@low'), isTrue);
      expect(evalModels(override: 'a/b@low, c/d'), ['a/b@low', 'c/d']);
      expect(ascii('Prinzessin Löwenherz …'), 'Prinzessin Loewenherz ...');
    });
  });
}
