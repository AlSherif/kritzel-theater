// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../anthropic_provider.dart' show anthropicBatchShare, anthropicPrices;
import 'claude_direct_test.dart' show hardCaps, setSpent, spentSoFar;
import 'clean_inputs.dart';
import 'eval_inputs_test.dart' show Written, runs, usedDrawings, writtenOf;
import 'five_judges.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'rubric.dart';
import 'story_text.dart';

/// Claude Fable 5.2 ranks five writers on the trio page's 24 inputs (plan claude-judges,
/// 2026-12-29). The paid part is one Message Batches job, sent by hand with the token in the
/// command only (never written anywhere):
///
///     FIVE_TRIO_KEY=<trio-inputs.key.json> FIVE_OUT=<dir> [FIVE_SHUFFLES=1,2] \
///         [FIVE_INPUTS=<id,id>] flutter test test/eval/story_quality/five_judges_test.dart \
///         --plain-name "by hand: the judges' batch"
///     curl -s https://api.anthropic.com/v1/messages/batches \
///         -H "Authorization: Bearer $(ant auth print-credentials --access-token)" \
///         -H "anthropic-version: 2026-10-21" -H "content-type: application/json" \
///         -d @<dir>/batch-<shuffles>.json
///     (poll …/batches/<id> until `processing_status` is `ended`, then fetch its
///     `results_url` into <dir>/results-<shuffles>.jsonl)
///     FIVE_NUMBERS=1 FIVE_TRIO_KEY=<trio-inputs.key.json> FIVE_OUT=<dir> flutter test … \
///         --plain-name "by hand: the judges' numbers"
///
/// The batch builder checks the batch's worst case (every reading at [judgeMaxTokens]) against
/// what plan claude-judges' hard cap has left (`spent.json`: the writer runs and the judge), and
/// "the judges' numbers" sets the judge's spend there from the answers.
///
/// The batch, its key and the answers hold story texts and stay local (below `build/` or the
/// owner's evaldata folder); only numbers are committed. The five-way page:
/// `FIVE_TRIO_KEY=… FIVE_OUT=… flutter test … --plain-name "by hand: the five-way page"`.

/// The five writers, as eval-inputs' runs name them.
const fiveWriters = [
  'writers-A',
  'writers-G',
  'writers-C',
  'writers-S',
  'writers-H2'
];

/// The writers in plain words, as the five-way page unveils them.
const fiveNames = {
  'writers-A': 'DeepSeek V4 Pro (OpenRouter)',
  'writers-G': 'Gemini 3.8 Flash (OpenRouter)',
  'writers-C': 'Sonnet 5.6 + Haiku 5.5 (Anthropic)',
  'writers-S': 'Sonnet 5.5 + Haiku 5.5 (Anthropic)',
  'writers-H2': 'Haiku 5.5, high effort, raised token cap (Anthropic)',
};

/// The writers in a sentence each, for the key (never on a page or in a request).
const fiveAbout = {
  'writers-A': 'DeepSeek V4 Pro writes (effort none, the cards fitted to it), '
      'the shipped stager (OpenRouter)',
  'writers-G':
      'the shipped writer: Gemini 3.8 Flash writes, the shipped stager '
          'stages, the shipped cards (OpenRouter)',
  'writers-C':
      'the Anthropic API: Claude Sonnet 5.6 writes (effort low), Claude '
          'Haiku 5.5 stages (effort low), the shipped cards',
  'writers-S':
      'the Anthropic API: Claude Sonnet 5.5 writes (effort low), Claude '
          'Haiku 5.5 stages (effort low), the shipped cards',
  'writers-H2': 'the Anthropic API: Claude Haiku 5.5 writes and stages (effort '
      'high, max_tokens raised to 32,000: at the app\'s limits its thinking '
      'filled them, writers-H), the shipped cards',
};

JudgedText _fake(String writer, String input, int k) => JudgedText(
      id: '$writer.s1~$input',
      group: TextGroup.story,
      language: k.isEven ? 'en' : 'de',
      title: 'Title $k',
      text: 'Title $k\nNarrator: a line.',
      stageText:
          'Title $k\n\nScene 1 (clear, day)\nNarrator: a line.\n[Fox waves]',
      audience: 'child',
    );

List<FiveShowing> _fakeShowings(int inputs, Set<int> shuffles) => [
      for (var i = 0; i < inputs; i++)
        for (final s in shuffles)
          FiveShowing(
            input: 'input-$i',
            shuffle: s,
            audience: ['little', 'child', 'teen', 'adult'][i % 4],
            language: i.isEven ? 'en' : 'de',
            order: [
              ('Drawing', 'fox-in-the-wood'),
              ('Written for', 'children.'),
            ],
            texts: [
              for (final w in placesOf(i, s, 5))
                _fake(fiveWriters[w], 'input-$i', w),
            ],
          ),
    ];

/// A fake judge: ranks the stories by the writer's place in [taste] (best first), and answers
/// as a batch's result line does.
Map<String, Object?> _fakeAnswer(FiveShowing showing, List<String> taste,
    {String stop = 'end_turn'}) {
  final ids = [for (final t in showing.texts) t.id];
  final ranked = [...ids]..sort((a, b) =>
      taste.indexOf(writerOfId(a)).compareTo(taste.indexOf(writerOfId(b))));
  return {
    'custom_id': showing.customId,
    'result': {
      'type': 'succeeded',
      'message': {
        'model': judgeModel,
        'stop_reason': stop,
        'usage': {'input_tokens': 10000, 'output_tokens': 3000},
        'content': [
          {'type': 'thinking', 'thinking': ''},
          {
            'type': 'text',
            'text': jsonEncode({
              'ranking': [for (final id in ranked) ids.indexOf(id) + 1],
              'why': 'Story one has a turn.',
              'stories': [
                for (var k = 1; k <= ids.length; k++)
                  {
                    'story': k,
                    'reason': 'A reason.',
                    'scores': {for (final c in criteria) c.id: 3},
                    'hearAgain': k == 1,
                    'known': false,
                  },
              ],
            }),
          },
        ],
      },
    },
  };
}

void main() {
  final env = Platform.environment;

  group('dry run with a fake judge', () {
    test('the places: every writer at every place equally often in 25 inputs',
        () {
      for (final s in [1, 2, 3]) {
        final places = [for (var i = 0; i < 25; i++) placesOf(i, s, 5)];
        for (var place = 0; place < 5; place++) {
          for (var w = 0; w < 5; w++) {
            expect(places.where((p) => p[place] == w), hasLength(5));
          }
        }
      }
      for (var i = 0; i < 24; i++) {
        expect(placesOf(i, 2, 5), placesOf(i, 1, 5).reversed.toList());
        final firsts = {
          for (final s in [1, 2, 3]) placesOf(i, s, 5).first
        };
        expect(firsts, hasLength(3), reason: 'reading 3 has its own first');
      }
    });

    test('the request: the brief, the order, five numbered stories, no writer',
        () {
      final showing = _fakeShowings(1, {1}).single;
      final body = judgeBody(showing);
      expect(body['model'], 'claude-fable-5-2');
      expect(body.containsKey('thinking'), isFalse);
      for (final k in ['temperature', 'top_p', 'top_k']) {
        expect(body.containsKey(k), isFalse);
      }
      final config = body['output_config']! as Map;
      expect(config['effort'], 'high');
      expect((config['format']! as Map)['type'], 'json_schema');
      final system = body['system']! as String;
      expect(system, contains('five short stories'));
      expect(system, contains('`ranking`'));
      expect(system, contains(rubricText()));
      expect(system, isNot(contains('{{')));
      final content =
          ((body['messages']! as List).single as Map)['content']! as List;
      expect(content, hasLength(6));
      final all = jsonEncode(content);
      for (final w in fiveWriters) {
        expect(all, isNot(contains(w)));
      }
      expect(
          (content.first as Map)['text'],
          'All 5 stories were written to this order:\n'
          'Drawing: fox-in-the-wood\nWritten for: children.');
      expect((content[1] as Map)['text'], startsWith('Story 1:\n\nTitle '));
      final batch = judgeBatch([showing]);
      expect(
          batch.key[showing.customId], [for (final t in showing.texts) t.id]);
      expect(
          RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(showing.customId), isTrue);
    });

    test('the answers read back, mapped to the writers, and the numbers', () {
      final showings = _fakeShowings(24, {1, 2});
      final key = judgeBatch(showings).key;
      // The fake judge always prefers C, then S, G, A, H2.
      const taste = [
        'writers-C',
        'writers-S',
        'writers-G',
        'writers-A',
        'writers-H2'
      ];
      final verdicts = [
        for (final s in showings) parseVerdict(_fakeAnswer(s, taste), key),
      ];
      expect(verdicts.every((v) => v.ok), isTrue);
      final numbers = FiveNumbers(verdicts, fiveWriters,
          audienceOf: {for (final s in showings) s.input: s.audience},
          languageOf: {for (final s in showings) s.input: s.language});
      final mean = numbers.meanRank();
      for (final (i, w) in taste.indexed) {
        expect(mean[w], i + 1.0);
      }
      expect(numbers.meanRank(where: (i) => numbers.audienceOf[i] == 'teen'),
          mean);
      expect(numbers.firstPlaces()['writers-C'], 48);
      expect(numbers.winRate('writers-C', 'writers-H2'), 1.0);
      expect(numbers.winRate('writers-H2', 'writers-C'), 0.0);
      final agree = numbers.agreement();
      expect(agree.inputs, 24);
      expect(agree.sameFirst, 24);
      expect(agree.sameRanking, 24);
      expect(agree.meanPlaceShift, 0);
      expect(numbers.firstPlaceSplits(), isEmpty);
      // At batch prices: 10,000 in at 8 and 3,000 out at 40 per million, halved.
      expect(verdicts.first.costUsd, closeTo(0.10, 1e-9));
      expect(numbers.costUsd, closeTo(4.8, 1e-9));
      final c = verdicts.first.ranked.first;
      expect(writerOfId(c), 'writers-C');
      expect(verdicts.first.reasons[c], 'A reason.');
      expect(verdicts.first.scores[c], hasLength(criteria.length));
    });

    test('a position-biased judge shows in the first places and the agreement',
        () {
      final showings = _fakeShowings(24, {1, 2});
      final key = judgeBatch(showings).key;
      // This judge always picks story 1 first, the rest in the order shown.
      final verdicts = [
        for (final s in showings)
          parseVerdict({
            ...(_fakeAnswer(s, [for (final t in s.texts) writerOfId(t.id)])),
          }, key),
      ];
      final numbers = FiveNumbers(verdicts, fiveWriters,
          audienceOf: {for (final s in showings) s.input: s.audience},
          languageOf: {for (final s in showings) s.input: s.language});
      expect(numbers.firstShownAt(1, key), 1.0);
      expect(numbers.agreement().sameFirst, 0);
      expect(numbers.firstPlaceSplits(), hasLength(24));
      for (final w in fiveWriters) {
        expect(numbers.meanRank()[w], closeTo(3, 0.5));
      }
    });

    test('a writer without a story: four are read, it stands last', () {
      final showing = _fakeShowings(1, {1}).single;
      final four = FiveShowing(
        input: showing.input,
        shuffle: 1,
        audience: showing.audience,
        language: showing.language,
        order: showing.order,
        texts: [
          for (final t in showing.texts)
            if (writerOfId(t.id) != 'writers-H2') t,
        ],
      );
      final body = judgeBody(four);
      final system = body['system']! as String;
      expect(system, contains('You read four short stories, numbered 1 to 4,'));
      expect(system, contains('Rank all four,'));
      expect(system, isNot(contains('five short')));
      final key = judgeBatch([four]).key;
      final verdict = parseVerdict(_fakeAnswer(four, [...fiveWriters]), key);
      expect(verdict.ok, isTrue);
      final numbers = FiveNumbers([verdict], fiveWriters,
          audienceOf: {four.input: four.audience},
          languageOf: {four.input: four.language});
      expect(numbers.meanRank(), {
        'writers-A': 1.0,
        'writers-G': 2.0,
        'writers-C': 3.0,
        'writers-S': 4.0,
        'writers-H2': 5.0,
      });
    });

    test('a refusal, a cut-off answer and a broken ranking are failures', () {
      final showing = _fakeShowings(1, {1}).single;
      final key = judgeBatch([showing]).key;
      final taste = [...fiveWriters];
      final refusal = _fakeAnswer(showing, taste, stop: 'refusal');
      ((refusal['result']! as Map)['message']! as Map)['stop_details'] = {
        'type': 'refusal',
        'category': 'cyber'
      };
      final cut = _fakeAnswer(showing, taste, stop: 'max_tokens');
      final broken = _fakeAnswer(showing, taste);
      final content =
          (((broken['result']! as Map)['message']! as Map)['content'] as List);
      content[1] = {
        'type': 'text',
        'text': jsonEncode({
          'ranking': [1, 1, 2, 3, 4],
          'why': '',
          'stories': [],
        }),
      };
      final errored = {
        'custom_id': showing.customId,
        'result': {'type': 'errored'},
      };
      for (final (line, why) in [
        (refusal, 'refusal (cyber)'),
        (cut, 'cut off at max_tokens'),
        (broken, 'the ranking is not every story once'),
        (errored, 'request errored'),
      ]) {
        final v = parseVerdict(line, key);
        expect(v.ok, isFalse);
        expect(v.failure, startsWith(why));
        expect(v.ranked, isEmpty);
      }
      // The cost of a refused or cut-off answer still counts.
      expect(parseVerdict(cut, key).costUsd, greaterThan(0));
    });

    test('the trio page\'s input rows read back as the page shows them', () {
      final texts = [
        for (final w in fiveWriters.take(3)) _fake(w, 'input-0', 0),
      ];
      final page = trioPage(
        round: 'inputs3',
        trios: [(input: 'input-0', texts: texts)],
        inputs: [
          PairInput([
            ('Drawing', 'knights'),
            ('The picture', '"Die Ritter" <Burg> & Sonne; told: a: b'),
          ]),
        ],
        differs: 'the writer',
      );
      expect(trioRows(page.html, 0), [
        ('Drawing', 'knights'),
        ('The picture', '"Die Ritter" <Burg> & Sonne; told: a: b'),
      ]);
      expect(trioRows(page.html, 1), isEmpty);
    });

    test('words around the JSON are read past', () {
      final showing = _fakeShowings(1, {1}).single;
      final key = judgeBatch([showing]).key;
      final line = _fakeAnswer(showing, [...fiveWriters]);
      final content =
          (((line['result']! as Map)['message']! as Map)['content'] as List);
      final text = (content[1] as Map)['text'] as String;
      content[1] = {'type': 'text', 'text': 'Here it is:\n```json\n$text\n```'};
      expect(parseVerdict(line, key).ok, isTrue);
    });
  });

  test('by hand: the judges\' batch on the trio page\'s 24 inputs', () {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final out = Directory(env['FIVE_OUT']!)..createSync(recursive: true);
    final shuffles = {
      for (final s in (env['FIVE_SHUFFLES'] ?? '1,2').split(','))
        int.parse(s.trim()),
    };
    final only = {
      for (final id in (env['FIVE_INPUTS'] ?? '').split(','))
        if (id.trim().isNotEmpty) id.trim(),
    };
    final showings = fiveShowings(env['FIVE_TRIO_KEY']!, shuffles,
        trioHtml: env['FIVE_TRIO_HTML']);
    final chosen = [
      for (final s in showings)
        if (only.isEmpty || only.contains(s.input)) s,
    ];
    final batch = judgeBatch(chosen);
    // Worst case at batch prices: the request's characters as tokens (3 a token, high) and
    // every reading at its full output limit.
    final price = anthropicPrices[judgeModel]!;
    final worst = [
      for (final r in batch.batch['requests']! as List)
        (jsonEncode((r as Map)['params']).length / 3 * price.input +
                judgeMaxTokens * price.output) /
            1e6 *
            anthropicBatchShare,
    ].fold<double>(0, (a, b) => a + b);
    final left = hardCaps['claude-judges']! - spentSoFar('claude-judges');
    stdout.writeln('Worst case ${worst.toStringAsFixed(2)} USD; the hard cap '
        'has ${left.toStringAsFixed(2)} USD left');
    if (worst > left) {
      fail('the batch could cost ${worst.toStringAsFixed(2)} USD, the hard cap '
          'has ${left.toStringAsFixed(2)} left: send fewer readings');
    }
    // A subset of the inputs gets its own files: a retry never overwrites the full batch's key.
    final sorted = only.toList()..sort();
    final name = only.isEmpty
        ? shuffles.join()
        : '${shuffles.join()}-only${only.length}-${sorted.first}';
    File('${out.path}/batch-$name.json')
        .writeAsStringSync(jsonEncode(batch.batch));
    File('${out.path}/batch-$name.key.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'writers': fiveAbout,
      'audience': {for (final s in chosen) s.input: s.audience},
      'language': {for (final s in chosen) s.input: s.language},
      'shown': batch.key,
    }));
    stdout.writeln('${out.path}/batch-$name.json: ${chosen.length} requests');
  },
      skip: env['FIVE_TRIO_KEY'] == null
          ? 'needs FIVE_TRIO_KEY and FIVE_OUT'
          : false);

  test('by hand: the judges\' numbers', () {
    final dir = env['FIVE_OUT']!;
    final trioKey = env['FIVE_TRIO_KEY'] ??
        (throw ArgumentError('FIVE_TRIO_KEY: the samples of A and G shown'));
    final read = readVerdicts(dir);
    final numbers = FiveNumbers(read.verdicts, fiveWriters,
        audienceOf: read.audienceOf, languageOf: read.languageOf);
    setSpent('claude-judges', 'judges', numbers.costUsd);
    final costs = storyCosts(trioKey);
    final json = fiveNumbersJson(numbers, read.key, costs);
    File('$dir/numbers.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(json));
    stdout.writeln(const JsonEncoder.withIndent(' ').convert(json));
  },
      skip: env['FIVE_OUT'] == null || env['FIVE_NUMBERS'] == null
          ? 'needs FIVE_OUT and FIVE_NUMBERS'
          : false);

  test('by hand: the five-way page, with the writers and the judge to unveil',
      () {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final out = Directory(env['FIVE_OUT']!)..createSync(recursive: true);
    final showings = fiveShowings(env['FIVE_TRIO_KEY']!, {1},
        trioHtml: env['FIVE_TRIO_HTML'], pageOrder: true);
    final results = env['FIVE_RESULTS'];
    final read = results == null ? null : readVerdicts(results);
    final costs = storyCosts(env['FIVE_TRIO_KEY']);
    final costOf = <String, double>{
      for (final w in fiveWriters)
        for (final x in costs[w]!.byStory.entries) x.key: x.value,
    };
    FiveReveal? reveal;
    if (read != null) {
      final numbers = FiveNumbers(read.verdicts, fiveWriters,
          audienceOf: read.audienceOf, languageOf: read.languageOf);
      reveal = FiveReveal(
        writers: [
          for (final s in showings)
            [
              for (final t in s.texts)
                (
                  name: fiveNames[writerOfId(t.id)]!,
                  cost: costOf[t.id] == null
                      ? 'no story'
                      : '${costOf[t.id]!.toStringAsFixed(4)} USD',
                ),
            ],
        ],
        readings: [
          for (final s in showings)
            [
              for (final v
                  in numbers.ok.where((v) => v.input == s.input).toList()
                    ..sort((a, b) => a.shuffle.compareTo(b.shuffle)))
                (
                  shuffle: v.shuffle,
                  ranking: [
                    for (final id in v.ranked)
                      fiveLetters[s.texts.indexWhere((t) => t.id == id)],
                  ],
                  reasons: {
                    for (final MapEntry(:key, :value) in v.reasons.entries)
                      fiveLetters[s.texts.indexWhere((t) => t.id == key)]:
                          value,
                  },
                ),
            ],
        ],
        overall: overallRows(numbers, costs),
        overallNote: overallNote(numbers),
      );
    }
    final page = fivePage(
      round: 'inputs5',
      sets: [
        for (final s in showings) (input: s.input, texts: s.texts),
      ],
      inputs: [for (final s in showings) PairInput(s.order)],
      differs:
          'only the writer: five writers (each a model or a pair of models '
          'with its own settings; one of them with the craft cards fitted to '
          'its model) wrote for the same order. The drawing and its scan '
          'answer in the story\'s language, the cell, the audience, the '
          'language, the length and the order are the same for all five.',
      reveal: reveal,
    );
    final keyText = const JsonEncoder.withIndent('  ').convert({
      ...page.key.toJson(),
      'code': '$fiveCodePrefix-${page.key.round}-<picks>-<check>',
      'writers': fiveAbout,
    });
    // A key already handed out is never written over with other stories (a code the owner
    // sent would be read against the wrong ones), unless FIVE_REPLACE says it never was.
    final keyFile = File('${out.path}/five-inputs.key.json');
    if (keyFile.existsSync() &&
        keyFile.readAsStringSync() != keyText &&
        env['FIVE_REPLACE'] == null) {
      fail('${keyFile.path} holds another page\'s key: write to another '
          'folder, or set FIVE_REPLACE if that page was never handed out');
    }
    File('${out.path}/five-inputs.html').writeAsStringSync(page.html);
    keyFile.writeAsStringSync(keyText);
    stdout.writeln('${out.path}/five-inputs.html (${showings.length} inputs)');
  },
      skip: env['FIVE_TRIO_KEY'] == null || env['FIVE_PAGE'] == null
          ? 'needs FIVE_TRIO_KEY, FIVE_OUT and FIVE_PAGE'
          : false);
}

/// The batches' keys and answers in [dir] (`batch-*.key.json`, `results-*.jsonl`).
({
  Map<String, List<String>> key,
  Map<String, String> audienceOf,
  Map<String, String> languageOf,
  List<FiveVerdict> verdicts,
}) readVerdicts(String dir) {
  final key = <String, List<String>>{};
  final audienceOf = <String, String>{}, languageOf = <String, String>{};
  final verdicts = <FiveVerdict>[];
  final files = Directory(dir).listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    if (!name.startsWith('batch-') || !name.endsWith('.key.json')) continue;
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    (json['shown']! as Map)
        .forEach((k, v) => key['$k'] = [for (final id in v as List) '$id']);
    (json['audience']! as Map).forEach((k, v) => audienceOf['$k'] = '$v');
    (json['language']! as Map).forEach((k, v) => languageOf['$k'] = '$v');
  }
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    if (!name.startsWith('results-') || !name.endsWith('.jsonl')) continue;
    for (final line in file.readAsLinesSync()) {
      if (line.trim().isEmpty) continue;
      verdicts.add(parseVerdict(jsonDecode(line) as Map<String, Object?>, key));
    }
  }
  return (
    key: key,
    audienceOf: audienceOf,
    languageOf: languageOf,
    verdicts: verdicts
  );
}

/// The quality score of a mean rank: 1 for always first, 0 for always last of five.
double qualityOf(double meanRank) => (5 - meanRank) / 4;

/// The overall result's rows, best mean rank first: mean rank, first places (readings 1 and
/// 2), cost per story and quality per dollar ([qualityOf] per USD of a story).
List<FiveOverallRow> overallRows(
    FiveNumbers numbers, Map<String, StoryCosts> costs) {
  final mean = numbers.meanRank();
  final firsts = numbers.firstPlaces();
  final readings = numbers.ok.where((v) => v.shuffle <= 2).length;
  final order = [...fiveWriters]..sort((a, b) => mean[a]!.compareTo(mean[b]!));
  return [
    for (final w in order)
      (
        writer: fiveNames[w]!,
        meanRank: mean[w]!.toStringAsFixed(2),
        firstPlaces: '${firsts[w]} of $readings',
        usdPerStory: costs[w]!.mean.toStringAsFixed(4),
        qualityPerUsd:
            (qualityOf(mean[w]!) / costs[w]!.mean).toStringAsFixed(0),
      ),
  ];
}

/// What the overall table's columns mean, in a few sentences.
String overallNote(FiveNumbers numbers) {
  final a = numbers.agreement();
  final third = numbers.ok.where((v) => v.shuffle == 3).length;
  final missing = <String>[
    for (final v in numbers.ok)
      if (v.shuffle == 1 && v.ranked.length < numbers.writers.length) v.input,
  ];
  return 'Claude Fable 5.2 (effort high) ranked the stories of each of the '
      '${numbers.audienceOf.length} inputs, blind, in two orders (the second '
      'reversed); the two readings put the same writer first in ${a.sameFirst} '
      'of ${a.inputs} inputs${third == 0 ? '' : ', and where they did not, a '
          'third order was read ($third inputs)'}. Mean rank: per input the mean '
      'of its readings, then over the inputs. First places: of readings 1 and '
      '2.${missing.isEmpty ? '' : ' A writer who gave no story for an input '
          '(${missing.length}) stands last there.'} Quality per dollar: '
      '(5 − mean rank) / 4 (1 = always first, 0 = always last) divided by the '
      'mean USD of a story. The OpenRouter writers\' costs are OpenRouter\'s, the '
      'others the Anthropic API\'s list prices.';
}

/// The readings [shuffles] of the trio page's 24 inputs: per input the order as the trio page
/// shows it, A's and G's story of the sample the trio page shows ([trioKey]), C's, S's and H's
/// one sample, each placed by [placesOf]. With [trioHtml], every order's rows are read from the
/// trio page itself (the same inputs as the owner reads). With [pageOrder] the stories
/// stand in a seeded order of their own (the five-way page, not a judge's reading).
List<FiveShowing> fiveShowings(String trioKey, Set<int> shuffles,
    {String? trioHtml, bool pageOrder = false}) {
  final matrix = Matrix.load();
  final inputs = CleanInputs.load(usedDrawings(matrix));
  final spec = runs(matrix, inputs)['writers-G']!;
  final key =
      jsonDecode(File(trioKey).readAsStringSync()) as Map<String, Object?>;
  final shown = <String, Map<String, String>>{};
  for (final trio in key['trios']! as List) {
    for (final id in (trio as Map)['stories']! as List) {
      (shown[trio['input']! as String] ??= {})[writerOfId('$id')] = '$id';
    }
  }
  final written = {
    for (final w in fiveWriters)
      w: {
        for (final x in writtenOf(w, spec))
          if (x.story != null) x.story!.id: x,
      },
  };
  final html = trioHtml == null ? null : File(trioHtml).readAsStringSync();
  final jobs = [
    for (final trio in key['trios']! as List)
      spec.jobs.firstWhere((j) => j.id == (trio as Map)['input']),
  ];
  final out = <FiveShowing>[];
  for (final (i, job) in jobs.indexed) {
    // The order exactly as the trio page shows it (the page was built on the run's code,
    // whose order wording differs from later code's): its rows, read from the page.
    final order = orderOf(job, inputs.castOfJob(job));
    final rows = html == null
        ? PairInput.ofOrder(job.input, order).rows
        : trioRows(html, i);
    // The page's rows, their number checked against the order's (a row the reader missed
    // would leave the judge without it).
    if (rows.isEmpty ||
        rows.first != ('Drawing', job.input) ||
        rows.length != PairInput.ofOrder(job.input, order).rows.length) {
      throw StateError(
          '${job.id}: the trio page\'s input $i is not this job\'s');
    }
    Written? of(String writer) {
      final id = shown[job.id]?[writer] ?? '$writer.s1~${job.id}';
      return written[writer]![id];
    }

    // A writer who gave no valid story for the input: the judge reads the others (it stands
    // last in the numbers, [FiveNumbers.placeOf]); the page shows that it gave none.
    final texts = {
      for (final w in fiveWriters)
        if (of(w) case final x?)
          w: JudgedText.ofStory(x.story!,
              writer: w, cell: job.id, audience: job.audience, order: order)
        else if (pageOrder)
          w: JudgedText(
            id: '$w.none~${job.id}',
            group: TextGroup.story,
            language: job.language,
            title: noStoryTitle,
            text: noStoryTitle,
            stageText: '$noStoryTitle\n\n$noStoryText',
            writer: w,
            cell: job.id,
            audience: job.audience,
          ),
    };
    for (final s in shuffles) {
      final places = pageOrder
          ? placesOf(i, 1, fiveWriters.length, seed: 20261230)
          : placesOf(i, s, fiveWriters.length);
      out.add(FiveShowing(
        input: job.id,
        shuffle: s,
        audience: job.audience,
        language: job.language,
        order: rows,
        texts: [
          for (final w in places)
            if (texts[fiveWriters[w]] case final t?) t,
        ],
      ));
    }
  }
  return out;
}

/// The rows of the input box of input [index] (0-based) of a trio page's [html]: label and
/// value, unescaped.
List<(String, String)> trioRows(String html, int index) {
  final at = html.indexOf('<section class="pair" data-n="$index">');
  if (at < 0) return const [];
  final end = html.indexOf('</dl>', at);
  String unescape(String t) => t
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
  return [
    for (final m in RegExp(r'<dd><b>(.*?):</b> (.*?)</dd>', dotAll: true)
        .allMatches(html.substring(at, end)))
      (unescape(m[1]!), unescape(m[2]!)),
  ];
}

/// What the five-way page shows where a writer gave no story (its play was never written: the
/// answer was cut off at the token limit twice).
const noStoryTitle = '(No story)';
const noStoryText =
    'This writer gave no story for this input: its play was cut off at the token limit, '
    'and once more on the repair.';

/// One writer's cost of the stories judged: per story id, and the mean.
typedef StoryCosts = ({double mean, int n, Map<String, double> byStory});

/// Each writer's cost of the stories judged (the record's `costUsd`, OpenRouter's for A and G,
/// the Anthropic API's for the others): the sample the trio page shows for A and G, the one
/// sample of the others.
Map<String, StoryCosts> storyCosts(String? trioKey) {
  final matrix = Matrix.load();
  final inputs = CleanInputs.load(usedDrawings(matrix));
  final spec = runs(matrix, inputs)['writers-G']!;
  final shown = <String>{};
  if (trioKey != null) {
    final key =
        jsonDecode(File(trioKey).readAsStringSync()) as Map<String, Object?>;
    for (final trio in key['trios']! as List) {
      for (final id in (trio as Map)['stories']! as List) {
        shown.add('$id');
      }
    }
  }
  return {
    for (final w in fiveWriters)
      w: () {
        final byStory = {
          for (final x in writtenOf(w, spec))
            // A story without a recorded cost is left out of the mean, never counted free.
            if (x.story != null &&
                x.record['costUsd'] is num &&
                (w == 'writers-A' || w == 'writers-G'
                    ? shown.contains(x.story!.id)
                    : x.sample == 1))
              x.story!.id: (x.record['costUsd']! as num).toDouble(),
        };
        final costs = byStory.values;
        return (
          mean: costs.isEmpty
              ? double.nan
              : costs.reduce((a, b) => a + b) / costs.length,
          n: costs.length,
          byStory: byStory,
        );
      }(),
  };
}

/// The numbers of [numbers] as JSON: the mean ranks overall, per audience and per language,
/// the first places, the head-to-head win rates, the two readings' agreement, the first place
/// by position shown, the cost of the readings and each writer's cost per story.
Map<String, Object?> fiveNumbersJson(FiveNumbers numbers,
    Map<String, List<String>> key, Map<String, StoryCosts> costs) {
  // NaN (no reading to count) is written as null.
  double? r(double v) => v.isFinite ? (v * 1000).round() / 1000 : null;
  Map<String, double?> rounded(Map<String, double> m) =>
      {for (final e in m.entries) e.key: r(e.value)};
  final agree = numbers.agreement();
  return {
    'readings': numbers.verdicts.length,
    'readingsOk': numbers.ok.length,
    'failures': {
      for (final v in numbers.verdicts)
        if (!v.ok) v.customId: v.failure,
    },
    'readingsByShuffle': {
      for (final s in {for (final v in numbers.ok) v.shuffle})
        '$s': numbers.ok.where((v) => v.shuffle == s).length,
    },
    'meanRank': rounded(numbers.meanRank()),
    'meanRankByAudience': {
      for (final a in ['little', 'child', 'teen', 'adult'])
        a: rounded(numbers.meanRank(where: (i) => numbers.audienceOf[i] == a)),
    },
    'meanRankByLanguage': {
      for (final l in ['de', 'en'])
        l: rounded(numbers.meanRank(where: (i) => numbers.languageOf[i] == l)),
    },
    'meanRankByShuffle': {
      for (final s in [1, 2])
        '$s': rounded(FiveNumbers([
          for (final v in numbers.ok)
            if (v.shuffle == s) v
        ], numbers.writers,
                audienceOf: numbers.audienceOf, languageOf: numbers.languageOf)
            .meanRank()),
    },
    'firstPlaces': numbers.firstPlaces(),
    'firstPlacesWithThird': numbers.firstPlaces(shuffles: {1, 2, 3}),
    'winRate': {
      for (final a in numbers.writers)
        a: {
          for (final b in numbers.writers)
            if (a != b) b: r(numbers.winRate(a, b)),
        },
    },
    'agreement': {
      'inputs': agree.inputs,
      'sameFirst': agree.sameFirst,
      'sameRanking': agree.sameRanking,
      'meanPlaceShift': r(agree.meanPlaceShift),
      'firstPlaceSplits': numbers.firstPlaceSplits(),
    },
    'firstShownAt': {
      for (var p = 1; p <= numbers.writers.length; p++)
        '$p': r(numbers.firstShownAt(p, key)),
    },
    'judgeUsd': (numbers.costUsd * 10000).round() / 10000,
    'judgeTokens': {
      'input': numbers.verdicts
          .fold<num>(0, (a, v) => a + (v.usage['input_tokens'] ?? 0)),
      'output': numbers.verdicts
          .fold<num>(0, (a, v) => a + (v.usage['output_tokens'] ?? 0)),
      'cacheRead': numbers.verdicts.fold<num>(
          0, (a, v) => a + (v.usage['cache_read_input_tokens'] ?? 0)),
    },
    'storyUsd': {
      for (final e in costs.entries)
        e.key: {
          'mean': e.value.mean.isFinite
              ? (e.value.mean * 10000).round() / 10000
              : null,
          'n': e.value.n,
        },
    },
    'qualityPerUsd': {
      for (final w in numbers.writers)
        w: r(qualityOf(numbers.meanRank()[w]!) / costs[w]!.mean),
    },
  };
}
