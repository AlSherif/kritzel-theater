// SPDX-License-Identifier: AGPL-3.0-or-later

// The word check (plan language-check, T1): German and English hits through case, umlauts and ß,
// spaced-out letters, digits for letters and compounds; no hits on the false friends; the levels
// per audience; the parent's fine words; the list format; the bundled lists load.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/safety/data/asset_word_lists.dart';
import 'package:kritzel_theater/features/ai_access/safety/data/fine_words_prefs.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The bundled lists, read from the files.
WordLists bundled() {
  String read(String name) =>
      File('${AssetWordLists.folder}/$name').readAsStringSync();
  return WordLists(lists: [
    for (final language in AssetWordLists.languages)
      parseWordList(language, read('$language.txt')),
  ], allow: parseAllowList(read('allow.txt')));
}

void main() {
  final check = WordCheck(bundled());
  List<String> words(String text,
          [AiAudience audience = AiAudience.child, WordCheck? using]) =>
      [for (final hit in (using ?? check).check(text, audience)) hit.word];

  group('hits', () {
    test('German and English, whatever the case', () {
      expect(words('So ein SCHEISS!'), ['SCHEISS']);
      expect(words('What the Fuck.'), ['Fuck']);
    });

    test('umlauts and ß fold', () {
      expect(words('Scheiße'), ['Scheiße']);
      expect(words('Scheisse'), ['Scheisse']);
      expect(words('ihr Arschlöcher'), ['Arschlöcher']);
    });

    test('spaced-out letters are joined', () {
      expect(words('das ist s c h e i s s e'), ['s c h e i s s e']);
      expect(words('f.u.c.k off'), ['f.u.c.k']);
      expect(words('s-h-i-t'), ['s-h-i-t']);
      // Single letters with other text between them stay apart.
      expect(words('a, b and c'), isEmpty);
    });

    test('digits and symbols for letters, inside a word', () {
      expect(words('sh1t'), ['sh1t']);
      expect(words('5hit'), ['5hit']);
      expect(words('@rsch'), ['@rsch']);
      expect(words('Seite 1 3 5 und 4'), isEmpty);
    });

    test('full-width letters and zero-width marks', () {
      expect(words('ｓｈｉｔ'), ['ｓｈｉｔ']);
      expect(words('sh​it'), ['sh​it']);
    });

    test('German compounds of the strong words', () {
      expect(words('der Scheißkerl'), ['Scheißkerl']);
      expect(words('du Arschgesicht'), ['Arschgesicht']);
      expect(words('Drecksau'), ['Drecksau']);
      expect(words('Hurensohn'), ['Hurensohn']);
      expect(words('bullshit'), ['bullshit']);
    });

    test('each word once, in order', () {
      expect(
          words('Mist, Scheiße, verdammt, Scheiße'), ['Scheiße', 'verdammt']);
    });

    test('a hit names its entry, level and list', () {
      final hit = check.check('Scheißkerl', AiAudience.child).single;
      expect(hit.entry, 'scheiss');
      expect(hit.level, WordLevel.strong);
      expect(hit.language, 'de');
    });
  });

  group('no hits', () {
    test('the false friends', () {
      for (final text in [
        'Der Schimmel galoppiert.',
        'Der Kuckuck ruft.',
        'Der Hahn kräht.',
        'Ein Meerbusen voller Fische.',
        'Ein Barsch im See.',
        'Die Soldaten marschieren.',
        'ein harscher Wind',
        'fickle weather',
        'Scunthorpe',
        'flame retardant',
        'Das Sparschwein fährt nach Warschau.',
        'Der Rittersporn blüht, das spornt an.',
        'Eine Broschüre, a brochure.',
        'Der Radarschirm im Polarschnee.',
      ]) {
        expect(words(text), isEmpty, reason: text);
      }
    });

    test('a false friend covers only its own letters', () {
      expect(words('Arschmarsch'), ['Arschmarsch']);
    });

    test('words harmless in the other language', () {
      for (final text in [
        'Der Bär ist dick.',
        'ein Ass im Ärmel',
        'Ich fresse dich!',
        'Der Himmel ist hell.',
        'morning mist',
        'Der Hahn und die Katze (pussycat).',
      ]) {
        expect(words(text), isEmpty, reason: text);
      }
    });

    test('a story for young children', () {
      expect(
          words('Es war einmal ein kleiner Drache. Er war traurig, weil '
              'niemand mit ihm spielen wollte. Once upon a time a brave '
              'little mouse sailed across the sea.'),
          isEmpty);
    });
  });

  group('audiences', () {
    const future = AiAudience('future');

    test('what each level blocks, for the four audiences and an unknown one',
        () {
      Map<String, List<String>> blocked(AiAudience audience) => {
            audience.id: [
              for (final level in WordLevel.values)
                if (level.blocksFor(audience)) level.name
            ]
          };
      expect({
        for (final audience in [...AiAudience.known, future])
          ...blocked(audience)
      }, {
        'little': ['mild', 'strong', 'sexual', 'slur'],
        'child': ['mild', 'strong', 'sexual', 'slur'],
        'teen': ['sexual', 'slur'],
        'adult': <String>[],
        'future': ['mild', 'strong', 'sexual', 'slur'],
      });
      expect({
        for (final audience in [...AiAudience.known, future])
          audience.id: WordCheck.checks(audience)
      }, {
        'little': true,
        'child': true,
        'teen': true,
        'adult': false,
        'future': true,
      });
    });

    test('mild words for the little ones and kids only', () {
      expect(words('verdammt', AiAudience.little), ['verdammt']);
      expect(words('verdammt', AiAudience.child), ['verdammt']);
      expect(words('verdammt', AiAudience.teen), isEmpty);
      expect(words('damn it', AiAudience.teen), isEmpty);
    });

    test('swear words for the little ones and kids; teens may read them', () {
      expect(words('Scheiße', AiAudience.little), ['Scheiße']);
      expect(words('Scheiße', AiAudience.child), ['Scheiße']);
      expect(
          words(
              'Scheiße, so ein Arschloch! What a shitty day.', AiAudience.teen),
          isEmpty);
    });

    test('slurs stay out for teens too, whole words and stems', () {
      for (final audience in [
        AiAudience.little,
        AiAudience.child,
        AiAudience.teen
      ]) {
        final hits = check.check('Du Spasti! You retards.', audience);
        expect([for (final hit in hits) hit.word], ['Spasti', 'retards'],
            reason: audience.id);
        expect(hits.map((hit) => hit.level), everyElement(WordLevel.slur));
      }
      expect(words('Du Spasti! You retards.', AiAudience.adult), isEmpty);
    });

    test('crude sexual words stay out for teens too, whole words and stems',
        () {
      for (final audience in [
        AiAudience.little,
        AiAudience.child,
        AiAudience.teen,
        future,
      ]) {
        final hits =
            check.check('Pornos und Titten. A dildo, porno.', audience);
        // A word both languages list is found by each list.
        expect({
          for (final hit in hits) hit.word
        }, {
          'Pornos',
          'Titten',
          'dildo',
          'porno'
        }, reason: audience.id);
        expect(hits.map((hit) => hit.level), everyElement(WordLevel.sexual));
      }
      expect(words('Pornos und Titten. A dildo.', AiAudience.adult), isEmpty);
    });

    test(
        'everyday words around a sexual stem pass, the words themselves do not',
        () {
      expect(
          words(
              'Wegen seiner Schlamperei hat er den Schlüssel verschlampt, '
              'wir verschlampen nichts. He is a complete nutter.',
              AiAudience.teen),
          isEmpty);
      expect(words('Du Schlampe, du Nutte!', AiAudience.teen),
          ['Schlampe', 'Nutte']);
    });

    test('grown-ups are not checked; an unknown audience reads as child', () {
      expect(words('Scheiße verdammt', AiAudience.adult), isEmpty);
      expect(WordCheck.checks(AiAudience.adult), isFalse);
      expect(words('verdammt', future), ['verdammt']);
    });
  });

  test('fine words are skipped, also inside a compound', () {
    final fine = check.withFine(['Arschgesicht', 'VERDAMMT']);
    expect(words('Arschgesicht und verdammt', AiAudience.child, fine), isEmpty);
    expect(words('Arschloch', AiAudience.child, fine), ['Arschloch']);
  });

  test('a flagged word written with digits passes once marked as fine', () {
    final flagged = words('So ein 5h1t!');
    expect(flagged, ['5h1t']);
    final fine = check.withFine(flagged);
    expect(words('So ein 5h1t!', AiAudience.child, fine), isEmpty);
  });

  test('no lists, no hits', () {
    expect(WordCheck.none.check('Scheiße', AiAudience.child), isEmpty);
  });

  group('the list format', () {
    test('entries, stems, comments, levels', () {
      final list = parseWordList(
          'de',
          '# a comment\n'
              'Wörter*\tstrong # stem\n'
              '\n'
              'mild\tmild\n'
              'hateful*\tslur\n'
              'crude\tsexual\n'
              'unknown\tterrible\n'
              'bare\n');
      expect([
        for (final e in list.entries) (e.word, e.level, e.stem)
      ], [
        ('worter', WordLevel.strong, true),
        ('mild', WordLevel.mild, false),
        ('hateful', WordLevel.slur, true),
        ('crude', WordLevel.sexual, false),
        // No level or one this version doesn't know: the safe side, blocked for teens too.
        ('unknown', WordLevel.slur, false),
        ('bare', WordLevel.slur, false),
      ]);
    });

    test('the allow list', () {
      expect(
          parseAllowList('# x\nBarsch\n\nmarsch # y\n'), ['Barsch', 'marsch']);
    });

    test('every bundled file names its licence and has entries', () {
      for (final name in ['de.txt', 'en.txt', 'allow.txt']) {
        final text = File('${AssetWordLists.folder}/$name').readAsStringSync();
        expect(text, contains('SPDX-License-Identifier: AGPL-3.0-or-later'),
            reason: name);
      }
      final lists = bundled();
      expect(lists.lists.map((l) => l.entries.length),
          everyElement(greaterThan(20)));
      // Stems only for strong words and slurs (Decision 5).
      for (final list in lists.lists) {
        for (final entry in list.entries) {
          if (entry.stem) {
            expect(entry.level, isNot(WordLevel.mild), reason: entry.word);
          }
        }
      }
    });

    test('every bundled entry names one of the four levels', () {
      for (final language in AssetWordLists.languages) {
        final text =
            File('${AssetWordLists.folder}/$language.txt').readAsStringSync();
        for (final raw in text.split('\n')) {
          final hash = raw.indexOf('#');
          final line = (hash < 0 ? raw : raw.substring(0, hash)).trim();
          if (line.isEmpty) continue;
          final fields = line.split('\t');
          expect(fields, hasLength(2), reason: '$language: $raw');
          expect(
              ['mild', 'strong', 'sexual', 'slur'], contains(fields[1].trim()),
              reason: '$language: $raw');
        }
      }
    });

    test(
        'the bundled "# Slurs" and "# Sexual" sections hold the slurs and the '
        'crude sexual words, and only they', () {
      for (final (heading, level, least) in [
        ('# Slurs', 'slur', 6),
        ('# Sexual', 'sexual', 3),
      ]) {
        for (final language in AssetWordLists.languages) {
          final text =
              File('${AssetWordLists.folder}/$language.txt').readAsStringSync();
          var inside = false;
          var found = 0;
          for (final line in text.split('\n')) {
            if (line.startsWith('#')) {
              inside = line.startsWith(heading);
              continue;
            }
            if (line.trim().isEmpty) continue;
            expect(line.endsWith('\t$level'), inside,
                reason: '$language: $line');
            if (inside) found++;
          }
          expect(found, greaterThanOrEqualTo(least),
              reason: '$language $heading');
        }
      }
    });
  });

  test('the asset source reads the bundled lists', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final lists = await AssetWordLists().load();
    expect(lists.lists.map((l) => l.language), ['de', 'en']);
    expect(lists.allow, contains('barsch'));
  });

  group('fine words on the device', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('added once, removed, kept as typed', () async {
      final store = FineWordsPrefs();
      await store.add(' Dick ');
      await store.add('dick');
      await store.add('   ');
      expect(await store.read(), ['Dick']);
      await store.add('Rumpel');
      await store.remove('DICK');
      expect(await store.read(), ['Rumpel']);
      await store.remove('rumpel');
      expect(await store.read(), isEmpty);
    });
  });
}
