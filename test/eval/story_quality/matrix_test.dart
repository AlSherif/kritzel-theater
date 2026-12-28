// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../support/test_photos.dart';
import 'matrix.dart';

// The matrix and its drawings (plan quality-harness, T4): every tone, genre and idea is
// covered as the plan states, the subset of round 1 is 24 of the 60 cells, set M has a recorded
// scan answer for every drawing, and set R is read only from a folder outside the repository.

void main() {
  final matrix = Matrix.load();
  Iterable<MatrixCell> of(CellKind kind) =>
      matrix.cells.where((c) => c.kind == kind);

  test('the matrix has 60 cells: 9 + 7 + 14 + 12 + 8 + 4 + 6', () {
    expect(matrix.cells, hasLength(60));
    expect({for (final c in matrix.cells) c.id}, hasLength(60));
    expect({
      for (final kind in CellKind.values) kind: of(kind).length,
    }, {
      CellKind.tone: 9,
      CellKind.genre: 7,
      CellKind.pair: 14,
      CellKind.idea: 12,
      CellKind.prompt: 8,
      CellKind.ownLines: 4,
      CellKind.audience: 6,
    });
  });

  test('the tones, genres and ideas are the app\'s, plus what the batch adds',
      () {
    // "sarcastic" is the app's since plan new-cards; its genre "narrated" has no cell yet
    // (plan final-round gives it cells).
    expect(matrix.notInAppYet, isEmpty);
    expect(matrix.tones.toSet(), {...appToneIds(), ...matrix.notInAppYet});
    expect(matrix.genres.toSet(), appGenreIds().difference({'narrated'}));
    expect(matrix.ideas.toSet(), appIdeaIds());
    expect(matrix.ideas, hasLength(25));
    for (final cell in matrix.cells) {
      if (cell.tone case final tone?) {
        expect(matrix.tones, contains(tone), reason: cell.id);
      }
      if (cell.genre case final genre?) {
        expect(matrix.genres, contains(genre), reason: cell.id);
      }
    }
  });

  test('every tone and every genre stands alone once', () {
    expect([for (final c in of(CellKind.tone)) c.tone], matrix.tones);
    expect([for (final c in of(CellKind.genre)) c.genre], matrix.genres);
    expect(of(CellKind.tone).every((c) => c.genre == null), isTrue);
    expect(of(CellKind.genre).every((c) => c.tone == null), isTrue);
  });

  test(
      'the pairs cover every genre twice and every tone, twice with its own cell',
      () {
    final pairs = of(CellKind.pair).toList();
    expect({for (final c in pairs) (c.tone, c.genre)}, hasLength(14));
    for (final genre in matrix.genres) {
      expect(pairs.where((c) => c.genre == genre), hasLength(2), reason: genre);
    }
    for (final tone in matrix.tones) {
      final inPairs = pairs.where((c) => c.tone == tone).length;
      expect(inPairs, inInclusiveRange(1, 2), reason: tone);
      final covered =
          matrix.cells.where((c) => c.tone == tone && c.audience == 'child');
      expect(covered.length, greaterThanOrEqualTo(2), reason: tone);
    }
  });

  test('the idea cells step through all 25 ideas over three drawings', () {
    final cells = of(CellKind.idea).toList();
    expect(
        [for (final c in cells) c.ideaSlot], [for (var i = 0; i < 12; i++) i]);
    for (final cell in cells) {
      final job = matrix.jobOf(cell, 0);
      expect(job.prompt, isEmpty);
      expect(job.tone, isNull);
      expect(job.genre, isNull);
      expect(job.ordered, isNull);
    }
    Set<String?> ideasOver(int drawings) =>
        {for (final job in matrix.jobs(drawings, cells: cells)) job.idea};
    expect(ideasOver(1), hasLength(12));
    expect(ideasOver(2), hasLength(24));
    expect(ideasOver(3), matrix.ideas.toSet());
    // On one drawing no idea is written twice.
    for (var k = 0; k < 6; k++) {
      expect({for (final c in cells) matrix.ideaOf(c.ideaSlot!, k)},
          hasLength(12));
    }
  });

  test('prompt-only and own-lines cells carry their text in both languages',
      () {
    for (final cell in of(CellKind.prompt)) {
      expect(cell.prompt!.keys, unorderedEquals(['de', 'en']), reason: cell.id);
      expect(matrix.jobOf(cell, 0).prompt, isNotEmpty);
      expect(matrix.jobOf(cell, 0).prompt, isNot(matrix.jobOf(cell, 1).prompt));
      expect(cell.tone ?? cell.genre ?? cell.ideaSlot, isNull);
    }
    expect(
        {for (final c in of(CellKind.prompt)) c.prompt!['en']}, hasLength(8));
    for (final cell in of(CellKind.ownLines)) {
      expect(cell.ownLines.keys, unorderedEquals(['de', 'en']),
          reason: cell.id);
      expect(cell.ownLines['de'], hasLength(cell.ownLines['en']!.length));
      expect(matrix.jobOf(cell, 0).ownLines.length, inInclusiveRange(2, 3));
    }
  });

  test(
      'the audience cells: sarcastic for all three, three more tones for teens or adults',
      () {
    final cells = of(CellKind.audience).toList();
    expect(
        {for (final c in cells.where((c) => c.tone == 'sarcastic')) c.audience},
        {'child', 'teen', 'adult'});
    final more = cells.where((c) => c.tone != 'sarcastic').toList();
    expect({for (final c in more) c.tone}, hasLength(3));
    expect(more.every((c) => c.audience == 'teen' || c.audience == 'adult'),
        isTrue);
    expect({for (final c in more) c.audience}, {'teen', 'adult'});
    // Every other cell is written for a child.
    expect(
        matrix.cells
            .where((c) => c.kind != CellKind.audience)
            .every((c) => c.audience == 'child'),
        isTrue);
  });

  test('the languages alternate by cell and swap across drawings', () {
    for (final cell in matrix.cells) {
      expect(matrix.languageOf(cell, 0), isNot(matrix.languageOf(cell, 1)));
      expect(matrix.languageOf(cell, 0), matrix.languageOf(cell, 2));
    }
    for (var k = 0; k < 4; k++) {
      final german =
          matrix.jobs(4).where((j) => j.drawing == k && j.language == 'de');
      expect(german, hasLength(30));
    }
    // Over two drawings every cell is written in both languages.
    for (final cell in matrix.cells) {
      expect({for (var k = 0; k < 2; k++) matrix.jobOf(cell, k).language},
          {'de', 'en'});
    }
  });

  test('a judge reads what was ordered in the app\'s words', () {
    final byId = {for (final c in matrix.cells) c.id: c};
    expect(matrix.jobOf(byId['pair-serious-fable']!, 0).ordered,
        'Tone: Serious. Kind of story: Fable with a lesson.');
    expect(
        matrix.jobOf(byId['tone-sarcastic']!, 0).ordered, 'Tone: Sarcastic.');
    expect(matrix.jobOf(byId['prompt-01']!, 0).ordered, isNull);
  });

  test('round 1 runs 24 of the cells and covers every tone and genre', () {
    expect(matrix.round1, hasLength(24));
    expect(matrix.round1.toSet(), hasLength(24));
    expect({for (final c in matrix.round1) c.tone}..remove(null),
        matrix.tones.toSet());
    expect({for (final c in matrix.round1) c.genre}..remove(null),
        matrix.genres.toSet());
    expect({for (final c in matrix.round1) c.kind}, CellKind.values.toSet());
    expect(matrix.jobs(3, cells: matrix.round1), hasLength(72));
    expect(matrix.jobs(3), hasLength(180));
  });

  test('set M is every made-up drawing with a recorded scan answer', () {
    final recorded = Directory(scanAnswersDir)
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .map((f) => f.uri.pathSegments.last.replaceFirst('.json', ''))
        .toSet();
    expect(matrix.setM.toSet(), recorded);
    expect(matrix.setM, hasLength(17));
    expect(matrix.setMDefault.length, inInclusiveRange(3, 6));
    expect(matrix.setM, containsAll(matrix.setMDefault));
    final inputs = setMInputs(matrix.setMDefault);
    expect([for (final i in inputs) i.id], matrix.setMDefault);
    for (final input in inputs) {
      expect(input.figures, isNotEmpty, reason: input.id);
    }
  }, skip: onCommittedPhotos ? null : 'runs on the committed photos only');

  group('set R', () {
    Map<String, Object?> record(List<String> roles) => {
          'model': 'meta/muse-ember-1.1',
          'raw': {
            'drawing': {'setting': 'a place'},
            'figures': [
              for (final (i, role) in roles.indexed)
                {
                  'name': 'figure $i',
                  'what': 'thing',
                  'role': role,
                  'box': [100 + 80 * i, 300, 160 + 80 * i, 500],
                },
            ],
          },
        };

    test('is skipped without a folder', () {
      if (Platform.environment[realScanRecordsVar] == null) {
        expect(loadRealSet(), isNull);
      }
      expect(realSetOut, startsWith('../kritzel-theater-evaldata/'));
    });

    test('takes three pictures by rule and gives them neutral names', () {
      final dir = Directory.systemTemp.createTempSync('set-r');
      addTearDown(() => dir.deleteSync(recursive: true));
      void write(String name, Object json) =>
          File('${dir.path}/$name.json').writeAsStringSync(jsonEncode(json));
      write('a-secret-name',
          record(['actor', 'actor', 'actor', 'movable', 'fixed']));
      write('b-secret-name', record(['actor', 'movable']));
      write('c-secret-name',
          record(['actor', 'fixed', 'fixed', 'fixed', 'fixed', 'fixed']));
      write('d-secret-name', record(['actor', 'actor', 'fixed']));
      write('e-no-answer', {'model': 'm', 'photo': 'x', 'actors': 3});
      // Nobody to cast: never chosen, though it has the fewest figures.
      write('f-empty', record([]));
      write('g-only-things', record(['fixed']));

      final set = loadRealSet(folder: dir.path)!;
      expect(set.records, 6);
      expect(set.withoutPlayers, 2);
      expect([
        for (final p in set.pictures) (p.name, p.rule, p.figures, p.live)
      ], [
        ('real-1', 'few figures', 2, 2),
        ('real-2', 'many figures', 5, 4),
        ('real-3', 'a place with things', 6, 1),
      ]);
      final inputs = set.inputs;
      expect([for (final i in inputs) i.id], ['real-1', 'real-2', 'real-3']);
      for (final input in inputs) {
        for (final figure in input.figures) {
          expect(figure.id, startsWith('real-'));
          expect(figure.id, isNot(contains('secret')));
        }
      }
    });

    test('reads the owner\'s records when the folder is set (locally only)',
        () {
      final set = loadRealSet()!;
      // Numbers only: nothing of a record is printed.
      // ignore: avoid_print
      print('set R: ${set.records} records with a scan answer, '
          '${set.pictures.length} pictures chosen: '
          '${[
        for (final p in set.pictures)
          '${p.rule}: ${p.figures} figures, ${p.live} live'
      ].join('; ')}');
      expect(set.pictures, hasLength(3));
      for (final picture in set.pictures) {
        expect(picture.figures, greaterThan(0));
      }
    },
        skip: Platform.environment[realScanRecordsVar] == null
            ? '$realScanRecordsVar is not set'
            : null);
  });
}
