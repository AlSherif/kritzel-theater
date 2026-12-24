// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';

import 'language_check_measure.dart';

/// The language check's offline measurement (plan language-check, T5). In every `flutter test`:
/// the committed child-safe corpora (the sample stories and stage sets, the kept test stories,
/// the free models' raw answers, the made-up drawings' expected answers) have no hit for young
/// children: a false hit there would block a sample or a test story. The real run reads the
/// owner's local corpora and writes counts and hits (word, list, place; no text) to
/// `build/language_check/report.json`, and the text around each hit for judging to the local
/// `build/language_check/context.txt` (never committed):
///
/// ```sh
/// KRITZEL_LANGUAGE_CORPORA='evaldata=<dir>;records=<dir>' \
///   flutter test test/eval/language_check_measure_test.dart
/// ```
void main() {
  final check = WordCheck(bundledWordLists());

  const committed = {
    'samples': 'assets/samples',
    'test-stories': 'test/fixtures/test_stories',
    'free-models': 'docs/evaluations/free-models/raw',
    'made-up-drawings': 'test/fixtures/drawings/photos',
  };

  test('the committed corpora have no hit for young children', () {
    for (final MapEntry(key: corpus, value: dir) in committed.entries) {
      final measure = measureCorpus(corpus, corpusTexts(dir), check);
      expect(measure.texts, greaterThan(0), reason: corpus);
      expect([
        for (final h in measure.hits)
          if (h.audience == 'child') '${h.word} (${h.list}) ${h.path}'
      ], isEmpty, reason: corpus);
    }
  });

  test('the report names words and places, no text', () {
    final measure = measureCorpus(
        'made-up',
        [
          (
            file: 0,
            path: 'scenes[0].steps[1].text',
            text: 'So ein verdammter Tag!'
          ),
          (file: 0, path: 'title', text: 'Der Barsch'),
        ],
        check);
    final report = measureReport([measure]);
    final hits = (report['corpora']! as List).single['hits'] as List;
    expect(hits, [
      {
        'audience': 'child',
        'word': 'verdammter',
        'list': 'de',
        'level': 'mild',
        'place': 'made-up:0:scenes[0].steps[1].text',
      },
    ]);
    expect(jsonEncode(report), isNot(contains('So ein')));
  });

  final corpora = Platform.environment['KRITZEL_LANGUAGE_CORPORA'];
  test('the local corpora (real run)', () {
    final measures = <CorpusMeasure>[];
    final context = StringBuffer();
    final all = {
      ...committed,
      for (final pair in corpora!.split(';'))
        if (pair.contains('=')) pair.split('=').first: pair.split('=').last,
    };
    for (final MapEntry(key: corpus, value: dir) in all.entries) {
      final texts = corpusTexts(dir);
      final measure = measureCorpus(corpus, texts, check);
      measures.add(measure);
      for (final h in measure.hits) {
        final text =
            texts.firstWhere((t) => t.file == h.file && t.path == h.path).text;
        context.writeln('${h.audience} ${h.word} ${h.corpus}:${h.file}:'
            '${h.path}\n  $text\n');
      }
    }
    final out = Directory('build/language_check')..createSync(recursive: true);
    File('${out.path}/report.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(measureReport(measures)));
    File('${out.path}/context.txt').writeAsStringSync(context.toString());
  }, skip: corpora == null ? 'set KRITZEL_LANGUAGE_CORPORA' : false);
}
