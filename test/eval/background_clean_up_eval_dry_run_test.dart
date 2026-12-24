// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'background_clean_up_eval.dart';

// The background clean-up spike's harness without network (plan background-clean-up-spike):
// the image request keeps the app's privacy fields, the answer's image is read, an answer is
// pasted only into the hole.

Uint8List _png(Uint8List bgr, int width, int height) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC3);
  mat.data.setAll(0, bgr);
  try {
    return cv.imencode('.png', mat).$2;
  } finally {
    mat.dispose();
  }
}

void main() {
  final synthetic = syntheticCases();

  test('the image request is the app\'s body with data_collection deny', () {
    final client = OpenAiCompatibleProvider(http: http.Client());
    addTearDown(client.close);
    final c = synthetic.first;
    final body = imageRequestBody(client, 'some/image-model',
        Uint8List.fromList([1, 2, 3]), instructionFor(c));
    expect(body['provider'],
        {'data_collection': 'deny', 'require_parameters': true});
    expect(body['modalities'], ['image', 'text']);
    expect(body.containsKey('response_format'), isFalse);
    expect(body.containsKey('max_tokens'), isFalse);
    final user = (body['messages']! as List)[1] as Map;
    final parts = user['content'] as List;
    expect((parts[0] as Map)['text'], contains('the red disc in the middle'));
    expect(((parts[1] as Map)['image_url'] as Map)['url'],
        startsWith('data:image/jpeg;base64,'));
  });

  test(
      'an image-only model gets the images endpoint\'s body, data_collection deny',
      () {
    final client = OpenAiCompatibleProvider(http: http.Client());
    addTearDown(client.close);
    expect(usesImagesApi('a/b@images'), isTrue);
    expect(modelIdOf('a/b@images'), 'a/b');
    final body = imagesApiBody(client, 'a/b', Uint8List.fromList([1, 2, 3]),
        instructionFor(synthetic.first));
    expect(body['provider'], {'data_collection': 'deny'});
    expect(body['prompt'], contains('red disc'));
    expect(body['input_references'], [
      {
        'type': 'image_url',
        'image_url': {'url': 'data:image/jpeg;base64,AQID'}
      }
    ]);
    final png = _png(Uint8List(3 * 4), 2, 2);
    expect(
        imageOfAnswer({
          'data': [
            {'b64_json': base64Encode(png)}
          ]
        }),
        png);
  });

  test('the instruction names what goes and asks to invent nothing', () {
    final c = CleanUpCase(
      name: 'x',
      group: 'figures',
      width: 1,
      height: 1,
      bgr: Uint8List(3),
      hole: Uint8List(1),
      remove: const ['cat', 'dog', 'owl'],
      maskSource: const [],
    );
    final text = instructionFor(c);
    expect(text, contains('every figure'));
    expect(text, contains('cat, dog and owl'));
    expect(text, contains('Invent nothing'));
  });

  test('the refined instruction names only what goes and lists what stays', () {
    final c = CleanUpCase(
      name: 'x',
      group: 'figures',
      width: 1,
      height: 1,
      bgr: Uint8List(3),
      hole: Uint8List(1),
      remove: const ['bunny', 'frog'],
      keep: const ['box', 'house', 'sun'],
      maskSource: const [],
    );
    final text = instructionFor(c, version: 2);
    expect(text, startsWith('Remove only these'));
    expect(text, contains('bunny and frog'));
    expect(text, contains('in particular: box, house and sun.'));
    expect(text, isNot(contains('every figure')));
  });

  test('the first image of an image answer is read; anything else is null', () {
    final png = _png(Uint8List(3 * 4), 2, 2);
    final body = {
      'choices': [
        {
          'message': {
            'content': '',
            'images': [
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:image/png;base64,${base64Encode(png)}'
                }
              }
            ]
          }
        }
      ]
    };
    expect(imageOfAnswer(body), png);
    expect(imageOfAnswer({'choices': []}), isNull);
    expect(
        imageOfAnswer({
          'choices': [
            {
              'message': {'content': 'no image'}
            }
          ]
        }),
        isNull);
  });

  test('an answer is pasted only inside the hole', () {
    final c = synthetic.last; // plain paper
    final hole = c.dilatedHole();
    final white = Uint8List(c.bgr.length)..fillRange(0, c.bgr.length, 255);
    final fill = fitted(_png(white, c.width, c.height), c.width, c.height);
    final pasted = pasteInHole(c.bgr, fill, hole, c.width, c.height);
    expect(
        changedOutside(pasted, c.bgr, hole, c.width, c.height, 0), equals(0));
    // The middle of the hole is the answer; its rim blends.
    final middle = 3 * (c.height ~/ 2 * c.width + c.width ~/ 2);
    expect(pasted.sublist(middle, middle + 3), [255, 255, 255]);
  });

  test('the ink in a box marks drawn strokes, not paper', () {
    final c = synthetic[1]; // hatching on paper
    final ink = inkInBox(
        c.truth!, c.width, c.height, (x0: 0.0, y0: 0.0, x1: 0.2, y1: 0.2));
    // A stripe pixel (x % 12 < 4) is ink, also at the drawing's border; paper outside the box
    // is not.
    expect(ink[10 * c.width + 1], 255);
    expect(ink[10 * c.width + 25], 255);
    expect(ink[10 * c.width + 300], 0);
  });

  group('the paid run (a fake transport)', () {
    late Directory dir;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('background-clean-up');
      for (final c in synthetic) {
        Directory('${dir.path}/${c.name}').createSync();
      }
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('an answer it can\'t read is recorded and the run goes on', () async {
      var calls = 0;
      final runs = await runAi(
        apiKey: 'test',
        models: const ['some/image-model'],
        cases: synthetic,
        budgetUsd: 1,
        estimateUsd: const {'some/image-model': 0.1},
        dir: dir.path,
        httpClient: MockClient((request) async {
          calls++;
          return http.Response(
              jsonEncode({
                'provider': {'name': 'not a string'},
                'usage': {'cost': 0.01},
                'choices': [
                  {
                    'message': {
                      'images': [
                        {
                          'image_url': {'url': 'data:image/png;base64,AAAA'}
                        }
                      ]
                    }
                  }
                ],
              }),
              200);
        }),
      );
      expect(calls, synthetic.length);
      expect(runs.every((r) => r.error != null), isTrue);
      expect(runs.fold(0.0, (a, r) => a + r.costUsd), closeTo(0.03, 1e-9));
    });

    test('a request without a known cost counts its estimate against the cap',
        () async {
      File('${dir.path}/ai-runs.json').writeAsStringSync(jsonEncode([
        {'model': 'earlier', 'case': 'x', 'costUsd': 0.5}
      ]));
      var calls = 0;
      final runs = await runAi(
        apiKey: 'test',
        models: const ['some/image-model'],
        cases: synthetic,
        budgetUsd: 0.75,
        estimateUsd: const {'some/image-model': 0.2},
        dir: dir.path,
        httpClient: MockClient((request) async {
          calls++;
          return http.Response('{}', 200); // no usage, no image
        }),
      );
      // 0.5 earlier + 0.2 estimated for the first request; the second could pass 0.75.
      expect(calls, 1);
      expect(runs.single.costEstimated, isTrue);
      final saved =
          jsonDecode(File('${dir.path}/ai-runs.json').readAsStringSync())
              as List;
      expect(saved, hasLength(2));
    });

    test('an instruction v2 run writes its own files and needs a keep list',
        () async {
      for (final c in synthetic) {
        writeInputs(c, dir: dir.path);
      }
      final withKeep = [
        for (final c in synthetic) readCase(c.name, dir: dir.path)
      ];
      final requests = <String>[];
      final runs = await runAi(
        apiKey: 'test',
        models: const ['some/image-model'],
        cases: withKeep.take(1).toList(),
        budgetUsd: 1,
        estimateUsd: const {'some/image-model': 0.1},
        dir: dir.path,
        instruction: 2,
        httpClient: MockClient((request) async {
          requests.add(request.body);
          return http.Response('{}', 200);
        }),
      );
      expect(runs.single.model, 'some/image-model#v2');
      expect(requests.single, contains('Remove only this'));

      // Inputs written before the keep list: the v2 run refuses to spend.
      final info = File('${dir.path}/${synthetic.first.name}/case.json');
      final json = jsonDecode(info.readAsStringSync()) as Map<String, Object?>
        ..remove('keep');
      info.writeAsStringSync(jsonEncode(json));
      expect(
          () => runAi(
                apiKey: 'test',
                models: const ['some/image-model'],
                cases: [readCase(synthetic.first.name, dir: dir.path)],
                budgetUsd: 1,
                estimateUsd: const {'some/image-model': 0.1},
                dir: dir.path,
                instruction: 2,
                httpClient: MockClient((request) async => fail('no request')),
              ),
          throwsStateError);
    });
  });

  test('a name to remove is never also kept', () {
    expect(keptWithout(['star', 'owl', 'star', 'branch'], ['star']),
        ['owl', 'branch']);
  });
}
