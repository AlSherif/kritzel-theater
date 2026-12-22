// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/domain/request_limits.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';

import '../support/real_photos.dart';
import 'free_models_eval.dart';

/// The free-model spike's dry run (plan free-scan-model-spike, T1): the JSON-mode body keeps
/// `data_collection: deny` and carries the schema, the transport refuses what may not be sent,
/// backs off on 429s without sleeping, stops on a cost; the schema check on recorded answers;
/// the repair round; and one photo's whole run against a fake OpenRouter. Runs in every
/// `flutter test`; nothing leaves the machine.
const _key = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body,
        [int status = 200, Map<String, String>? headers]) =>
    http.Response(jsonEncode(body), status, headers: {
      'content-type': 'application/json; charset=utf-8',
      ...?headers,
    });

http.Response _answer(Object content, {double? cost, String finish = 'stop'}) =>
    _json({
      'model': 'google/gemma-4-31b-it:free',
      'provider': 'Google AI Studio',
      'choices': [
        {
          'finish_reason': finish,
          'message': {
            'content': content is String ? content : jsonEncode(content)
          },
        }
      ],
      'usage': {
        'prompt_tokens': 10,
        'completion_tokens': 5,
        if (cost != null) 'cost': cost,
      },
    });

/// A valid scan answer with one figure in [box].
Map<String, Object?> _scan(NormBox box, {String name = 'Minka'}) => {
      'figures': [
        {
          'what': 'cat',
          'box': [box.x0, box.y0, box.x1, box.y1],
          'name': name,
          'role': 'actor',
          'makesSounds': true,
          'view': 'side_left',
          'heading': 0,
          'sizeClass': 'small',
          'colours': ['grey'],
          'summary': 'A grey cat.',
          'tags': {
            'kind': ['animal', 'cat'],
            'form': <String>[],
            'mood': <String>[],
            'character': <String>[],
            'pose': <String>[],
            'light': <String>[],
            'glow': <String>[],
          },
        }
      ],
      'drawing': {
        'title': 'Katze',
        'summary': 'Eine Katze.',
        'tags': {
          'theme': ['animals'],
          'setting': ['meadow'],
          'style': <String>[],
          'mood': <String>[],
          'technique': <String>[],
        },
        'stageSetTitle': 'Die Katze',
        'setting': 'eine Wiese',
      },
    };

Map<String, Object?> get _parts => {
      'parts': [
        {
          'label': 'Kopf',
          'summary': 'Der Kopf.',
          'box': [0.2, 0.0, 0.8, 0.4],
          'attach': [0.5, 0.4],
          'attachedTo': -1,
          'link': 'neck',
        }
      ],
    };

void main() {
  final appBody = {
    'model': 'google/gemma-4-31b-it:free',
    'messages': [
      {'role': 'system', 'content': 'Be kind. List the figures.'},
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'hi'}
        ]
      },
    ],
    'response_format': {
      'type': 'json_schema',
      'json_schema': {'name': 'x', 'strict': true, 'schema': scanSchema},
    },
    'max_tokens': 100,
    'provider': {'data_collection': 'deny', 'require_parameters': true},
  };

  test('JSON mode: json_object, the schema after the instructions, deny kept',
      () {
    final body = jsonModeBody(appBody);
    expect(body['response_format'], {'type': 'json_object'});
    expect(body['provider'],
        {'data_collection': 'deny', 'require_parameters': true});
    final system = (body['messages']! as List).first as Map;
    expect(system['content'],
        startsWith('Be kind. List the figures.\n\n$schemaSentence {'));
    expect(system['content'], endsWith(jsonEncode(scanSchema)));
    // The app's body is not changed.
    expect((appBody['response_format']! as Map)['type'], 'json_schema');
  });

  group('transport', () {
    Future<http.Response> post(FreeTransport t, Map<String, Object?> body) =>
        t.post(Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
            body: jsonEncode(body));

    test('sends the JSON-mode body and keeps the answer text', () async {
      Map<String, Object?>? seen;
      final t = FreeTransport(MockClient((r) async {
        seen = jsonDecode(r.body) as Map<String, Object?>;
        return _answer('```json\n{"a": 1}\n```');
      }), pacer: Pacer(spacing: Duration.zero));
      await post(t, appBody);
      expect(seen!['response_format'], {'type': 'json_object'});
      expect((seen!['provider']! as Map)['data_collection'], 'deny');
      expect(t.lastContent, contains('"a": 1'));
      expect(contentShape(t.lastContent), 'fenced');
      expect(t.sent, 1);
    });

    test('takes a fence off only when asked, and keeps the shape it came in',
        () async {
      MockClient fenced() =>
          MockClient((r) async => _answer('```json\n{"a": 1}\n```'));
      String content(http.Response r) =>
          (((jsonDecode(r.body) as Map)['choices'] as List).first
              as Map)['message']['content'] as String;
      final off = FreeTransport(fenced(),
          pacer: Pacer(spacing: Duration.zero), unfence: true);
      expect(content(await post(off, appBody)), '{"a": 1}');
      expect(contentShape(off.lastContent), 'fenced');
      expect(off.unfenced, 1);
      final kept =
          FreeTransport(fenced(), pacer: Pacer(spacing: Duration.zero));
      expect(content(await post(kept, appBody)), startsWith('```json'));
      expect(kept.unfenced, 0);
      expect(fencedObject('text before ```json\n{"a": 1}\n```'), isNull);
      expect(fencedObject('```\n[1, 2]\n```'), isNull);
    });

    test('refuses a paid slug and a request without deny, before sending',
        () async {
      var sent = 0;
      final t = FreeTransport(MockClient((r) async {
        sent++;
        return _answer({});
      }), pacer: Pacer(spacing: Duration.zero));
      await expectLater(post(t, {...appBody, 'model': 'google/gemma-4-31b-it'}),
          throwsA(isA<FreeRunStopped>()));
      await expectLater(
          post(t, {
            ...appBody,
            'provider': {'require_parameters': true}
          }),
          throwsA(isA<FreeRunStopped>()));
      expect(sent, 0);
      expect(t.privacyViolations, 1);
    });

    test('backs off on upstream 429s (30 s, 2 min), then answers', () async {
      final waits = <Duration>[];
      var calls = 0;
      final t = FreeTransport(MockClient((r) async {
        calls++;
        if (calls < 3) {
          return _json({
            'error': {
              'code': 429,
              'message':
                  'google/gemma-4-31b-it:free is temporarily rate-limited upstream.',
              'metadata': {'provider_name': 'Google AI Studio'},
            }
          }, 429);
        }
        return _answer({'a': 1});
      }),
          pacer: Pacer(spacing: Duration.zero),
          sleep: (d) async => waits.add(d));
      final response = await post(t, appBody);
      expect(response.statusCode, 200);
      expect(waits, defaultBackoff.take(2).toList());
      expect(t.lastLimits, [LimitKind.upstream, LimitKind.upstream]);
      expect(t.events.first.provider, 'Google AI Studio');
      expect(t.sent, 3);
      expect(t.lastWaitedMs, greaterThanOrEqualTo(150000));
    });

    test('five retries at most; the daily limit is not retried', () async {
      final waits = <Duration>[];
      final t = FreeTransport(
          MockClient((r) async => _json({
                'error': {
                  'code': 429,
                  'message': 'Rate limit exceeded: free-models-per-min.'
                }
              }, 429)),
          pacer: Pacer(spacing: Duration.zero),
          sleep: (d) async => waits.add(d));
      expect((await post(t, appBody)).statusCode, 429);
      expect(waits, defaultBackoff);
      expect(t.lastLimits, everyElement(LimitKind.perMinute));
      waits.clear();
      final daily = FreeTransport(
          MockClient((r) async => _json({
                'error': {
                  'code': 429,
                  'message': 'Rate limit exceeded: free-models-per-day.',
                  'metadata': {
                    'headers': {
                      'X-RateLimit-Limit': '50',
                      'X-RateLimit-Remaining': '0',
                      'X-RateLimit-Reset': '1797811200000',
                    }
                  },
                }
              }, 429)),
          pacer: Pacer(spacing: Duration.zero),
          sleep: (d) async => waits.add(d));
      expect((await post(daily, appBody)).statusCode, 429);
      expect(waits, isEmpty);
      expect(daily.lastHitDailyLimit, isTrue);
      expect(daily.events.single.limit, 50);
      expect(daily.events.single.resetAt, isNotNull);
    });

    test(
        'the daily limit by a far reset as the app tells it; upstream named wins',
        () {
      final now = DateTime.utc(2026, 12, 20, 12);
      Map<String, Object?> body(String message, {String? provider}) => {
            'error': {
              'code': 429,
              'message': message,
              'metadata': {
                if (provider != null) 'provider_name': provider,
                'headers': {
                  'X-RateLimit-Reset':
                      '${now.add(const Duration(hours: 12)).millisecondsSinceEpoch}',
                },
              },
            }
          };
      expect(
          classifyRateLimit(
                  'm:free', const {}, body('Rate limit exceeded'), now)
              .kind,
          LimitKind.daily);
      expect(
          classifyRateLimit('m:free', const {},
                  body('Provider returned error', provider: 'P'), now)
              .kind,
          LimitKind.daily);
      expect(
          classifyRateLimit(
                  'm:free',
                  const {},
                  body('m:free is temporarily rate-limited upstream.',
                      provider: 'P'),
                  now)
              .kind,
          LimitKind.upstream);
      expect(
          classifyRateLimit(
                  'm:free',
                  const {},
                  {
                    'error': {
                      'code': 429,
                      'message': 'Provider returned error',
                      'metadata': {'provider_name': 'P'},
                    }
                  },
                  now)
              .kind,
          LimitKind.upstream);
    });

    test('a provider echoing the key never reaches the 429 log', () async {
      final t = FreeTransport(
          MockClient((r) async => _json({
                'error': {
                  'code': 429,
                  'message': 'upstream: bad $_key',
                  'metadata': {'provider_name': 'P', 'raw': 'auth $_key'},
                }
              }, 429)),
          pacer: Pacer(spacing: Duration.zero),
          backoff: const [],
          sleep: (d) async {});
      await t.post(Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
          headers: {'Authorization': 'Bearer $_key'},
          body: jsonEncode(appBody));
      expect(jsonEncode(t.events.single.toJson()), isNot(contains(_key)));
      expect(t.events.single.raw, 'auth <key>');
    });

    test('each send has its own timeout; the client\'s covers the waits',
        () async {
      final t = FreeTransport(
          MockClient((r) => Completer<http.Response>().future),
          pacer: Pacer(spacing: Duration.zero),
          attemptTimeout: const Duration(milliseconds: 20));
      await expectLater(post(t, appBody), throwsA(isA<TimeoutException>()));
      // The timed-out send counts, with its own time.
      expect(t.sent, 1);
      expect(t.lastAttemptMs, greaterThanOrEqualTo(15));
      final worst = defaultBackoff.fold(Duration.zero, (a, b) => a + b) +
          const Duration(seconds: 120) * (defaultBackoff.length + 1);
      expect(outerCompletionTimeout, greaterThan(worst));
    });

    test('the pacer keeps the spacing between sends', () async {
      final waits = <Duration>[];
      var now = DateTime.utc(2026, 12, 20, 12);
      final pacer = Pacer(
          spacing: const Duration(seconds: 4),
          sleep: (d) async {
            waits.add(d);
            now = now.add(d);
          },
          clock: () => now);
      await pacer.wait();
      now = now.add(const Duration(seconds: 1));
      await pacer.wait();
      expect(waits, [const Duration(seconds: 3)]);
    });

    test('a reported cost or a 402 stops every later send', () async {
      final t = FreeTransport(
          MockClient((r) async => _answer({'a': 1}, cost: 0.0001)),
          pacer: Pacer(spacing: Duration.zero));
      await post(t, appBody);
      expect(t.costUsd, greaterThan(0));
      await expectLater(post(t, appBody), throwsA(isA<FreeRunStopped>()));
      final broke = FreeTransport(
          MockClient((r) async => _json({
                'error': {'code': 402, 'message': 'negative balance'}
              }, 402)),
          pacer: Pacer(spacing: Duration.zero));
      await post(broke, appBody);
      expect(broke.noCredit, isTrue);
      await expectLater(post(broke, appBody), throwsA(isA<FreeRunStopped>()));
    });
  });

  group('schema check', () {
    final cat = loadTruth().firstWhere((t) => t.name == 'cat-by-tree-sideways');

    test('a complete answer matches; problems name the path', () {
      expect(schemaProblems(_scan(cat.actors.single.box), scanSchema), isEmpty);
      final broken = _scan(cat.actors.single.box);
      final figure = (broken['figures']! as List).first as Map<String, Object?>;
      figure
        ..remove('heading')
        ..['role'] = 'hero'
        ..['box'] = '0.1, 0.2'
        ..['extra'] = 1;
      expect(schemaProblems(broken, scanSchema), [
        r'$.figures[0]: "heading" is missing',
        r'$.figures[0]: "extra" is not in the schema',
        r'$.figures[0].box: a list expected, got a text',
        r'$.figures[0].role: "hero" is not one of fixed, movable, actor, unknown',
      ]);
    });

    test(
        'recorded answers of the default model (strict mode, scan format 2) match',
        () {
      final dir =
          Directory('docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal');
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => !f.path.endsWith('-parts.json'))
          .toList();
      expect(files, isNotEmpty);
      for (final file in files) {
        final json =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        final raw = json['raw'];
        if (raw == null) continue;
        // Recorded with scan format 2: the light and glow words weren't asked yet (plan
        // glow-tags), so only their absence is allowed.
        expect(
            schemaProblems(raw, scanSchema).where((p) =>
                !p.endsWith('"light" is missing') &&
                !p.endsWith('"glow" is missing')),
            isEmpty,
            reason: file.path);
      }
    });

    test('answer shapes', () {
      expect(contentShape('{"a": 1}'), 'json');
      expect(contentShape('```json\n{"a": 1}\n```'), 'fenced');
      expect(contentShape('Here it is: {"a": 1} Hope it helps.'), 'with text');
      expect(contentShape('Sorry.'), 'not json');
      expect(contentShape(null), 'empty');
    });

    test('tags as asked', () {
      expect(
          tagsAsAsked({
            'kind': ['animal', 'cat'],
            'form': ['round'],
            'mood': <String>[],
            'character': <String>[],
            'pose': <String>[],
          }),
          isTrue);
      expect(
          tagsAsAsked({
            'kind': ['Katze'],
            'form': <String>[],
            'mood': <String>[],
            'character': <String>[],
            'pose': <String>[],
          }),
          isFalse);
    });
  });

  test(
      'the repair request: the problems and the answer after the parts, within the limits',
      () {
    final request = scanRequest(Uint8List(10), 'de');
    final repair =
        repairRequest(request, 'x' * 50000, [r'$: "figures" is missing']);
    expect(repair.instructions, request.instructions);
    expect(repair.parts, hasLength(request.parts.length + 1));
    expect(repair.jsonSchema, same(request.jsonSchema));
    checkRequestLimits(repair); // throws when beyond the limits
  });

  test('the probe gate: real photos only after an answered probe under deny',
      () {
    final candidates = {
      'candidates': [
        {
          'id': 'a/v:free',
          'probes': {
            'imageProbe': 'answered, valid',
            'textProbe': 'answered, valid'
          }
        },
        {
          'id': 'b/v:free',
          'probes': {'imageProbe': 'rate-limited (upstream)'}
        },
        {
          'id': 'c/v:free',
          'probes': {'imageProbe': 'refused (data policy)'}
        },
      ]
    };
    expect(probeAnswered(candidates, parseModelEntry('a/v:free')), isTrue);
    expect(
        probeAnswered(candidates, parseModelEntry('a/v:free#strict')), isFalse);
    expect(probeAnswered(candidates, parseModelEntry('b/v:free')), isFalse);
    expect(probeAnswered(candidates, parseModelEntry('c/v:free')), isFalse);
    expect(probeAnswered(candidates, parseModelEntry('d/v:free')), isFalse);
    expect(probeUndecided(candidates, 'b/v:free'), isTrue);
    expect(probeUndecided(candidates, 'c/v:free'), isFalse);
    expect(probeUndecided(candidates, 'a/v:free'), isFalse);
  });

  test('outcomes', () {
    Attempt a(
            {String? failure,
            List<String> problems = const [],
            bool json = true}) =>
        Attempt('first')
          ..failure = failure
          ..problems = problems
          ..json = json ? const {} : null;
    expect(outcomeOf([a()]), 'valid first try');
    expect(
        outcomeOf([
          a(problems: ['x']),
          a()
        ]),
        'valid after repair');
    expect(
        outcomeOf([
          a(problems: ['x']),
          a(problems: ['y'])
        ]),
        'invalid');
    expect(outcomeOf([a(failure: 'AiRateLimited', json: false)]),
        'pending: rate-limited');
    expect(outcomeOf([a(failure: 'AiModelUnsupported', json: false)]),
        'failed: AiModelUnsupported');
  });

  test('free listings: zero prices, text out, not the router', () {
    Map<String, Object?> model(String id, Map<String, String> pricing,
            {List<String> out = const ['text']}) =>
        {
          'id': id,
          'architecture': {
            'input_modalities': ['text', 'image'],
            'output_modalities': out,
          },
          'pricing': pricing,
        };
    final found = freeCandidates({
      'data': [
        model('a/vision:free', {'prompt': '0', 'completion': '0'}),
        model('a/paid', {'prompt': '0.000001', 'completion': '0'}),
        model('g/music', {'prompt': '0', 'completion': '0', 'request': '0.08'},
            out: ['text', 'audio']),
        model(freeRouter, {'prompt': '0', 'completion': '0'}),
      ]
    });
    expect([for (final c in found) c.id], ['a/vision:free']);
    expect(found.single.takesImages, isTrue);
  });

  test('one photo\'s run against a fake OpenRouter: repair, resume, tables',
      () async {
    final cat = loadTruth().firstWhere((t) => t.name == 'cat-by-tree-sideways');
    final root = Directory.systemTemp.createTempSync('free-models-dry-run');
    addTearDown(() => root.deleteSync(recursive: true));
    var scans = 0, parts = 0;
    final seen = <Map<String, Object?>>[];
    http.Client fake() => MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer $_key');
          final body = jsonDecode(request.body) as Map<String, Object?>;
          seen.add(body);
          final system =
              ((body['messages']! as List).first as Map)['content'] as String;
          if (system.contains('"figures"')) {
            scans++;
            // The first answer misses a field; the repair is complete.
            final answer = _scan(cat.actors.single.box);
            if (scans == 1) {
              ((answer['figures']! as List).first as Map).remove('heading');
            }
            return _answer(answer);
          }
          parts++;
          return _answer('```json\n${jsonEncode(_parts)}\n```');
        });
    final config = FreeRunConfig(
        apiKey: _key,
        models: [parseModelEntry('google/gemma-4-31b-it:free')],
        photos: [cat],
        run: 1,
        rawRoot: root.path);
    final summary = await runFreeModels(config,
        inner: fake, pacer: Pacer(spacing: Duration.zero));
    expect(summary.privacyViolations, 0);
    expect(summary.costUsd, 0);
    expect(summary.pending, 0);
    for (final body in seen) {
      expect(body['response_format'], {'type': 'json_object'});
      expect((body['provider']! as Map)['data_collection'], 'deny');
    }
    final dir = '${root.path}/google-gemma-4-31b-it-free/run-1';
    final scan =
        jsonDecode(File('$dir/cat-by-tree-sideways.json').readAsStringSync())
            as Map<String, Object?>;
    expect(scan['outcome'], 'valid after repair');
    expect((scan['attempts']! as List), hasLength(2));
    final repairText =
        (((seen[1]['messages']! as List)[1] as Map)['content'] as List).last
            as Map;
    expect(repairText['text'], contains('"heading" is missing'));
    // The parts answer came in a code fence: not one JSON object for the app's client, so the
    // repair ran (and got a fenced answer again).
    final part = jsonDecode(
            File('$dir/cat-by-tree-sideways-parts-0.json').readAsStringSync())
        as Map<String, Object?>;
    expect(part['outcome'], 'invalid');
    expect(((part['attempts']! as List).first as Map)['shape'], 'fenced');
    expect(parts, 2);

    // A second run keeps the finished calls.
    final before = seen.length;
    await runFreeModels(config,
        inner: fake, pacer: Pacer(spacing: Duration.zero));
    expect(seen.length, before);

    final (:tables, :details) = freeTables(root.path, [cat]);
    expect(
        tables,
        contains(
            '| `google/gemma-4-31b-it:free · run 1` | 0/1 | 1/1 | 1/1 (100 %)'));
    expect(tables, contains('fenced 1'));
    expect(details, contains('Minka'));
    expect(partsMaxOutputTokens, greaterThan(0));
  });
}
