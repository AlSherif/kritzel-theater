// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'references.dart';
import 'signals.dart';
import 'story_text.dart';

// The references' guard (plan quality-harness, T3; the owner's Q7): only what is free may stand
// in the repository word for word, and what is protected stands there only as our own summary.
// Offline; the comparison of each text with its source is `references/verify_sources.py`, run by
// hand (this test pins each text's SHA-256, so a text can't change without that run).

void main() {
  final sources = referenceSources();
  final beats = beatSummaries();
  final controls = controlTexts();

  test(
      'there are about 24 public-domain texts, 12 beat summaries and 8 controls',
      () {
    expect(sources.length, inInclusiveRange(22, 28));
    expect(beats, hasLength(12));
    expect(controls, hasLength(8));
    for (final language in ['de', 'en']) {
      expect(sources.where((s) => s.language == language).length,
          greaterThanOrEqualTo(10),
          reason: language);
      expect(controls.where((c) => c.language == language), hasLength(4));
    }
    expect({for (final s in sources) s.id}, hasLength(sources.length));
  });

  test(
      'every verbatim text is free in the EU, the UK and the US, and says where it is from',
      () {
    for (final source in sources) {
      final reason = source.id;
      expect(source.author, isNotEmpty, reason: reason);
      expect(source.authorDied, lessThanOrEqualTo(latestDeathYear),
          reason: reason);
      expect(source.firstPublished, lessThan(publishedBeforeYear),
          reason: reason);
      // A translation is its translator's work too.
      expect(source.translator == null, source.translatorDied == null,
          reason: reason);
      if (source.translatorDied case final died?) {
        expect(died, lessThanOrEqualTo(latestDeathYear), reason: reason);
      }
      // The edition names a publisher's place and a year; the source an address.
      expect(source.edition, matches(RegExp(r'\b1[5-9]\d\d\b')),
          reason: reason);
      expect(source.edition.length, greaterThan(20), reason: reason);
      expect(source.takenFrom, isNotEmpty, reason: reason);
      expect(Uri.parse(source.url).hasScheme, isTrue, reason: reason);
      expect(['whole', 'excerpt', 'trimmed'], contains(source.treatment),
          reason: reason);
      expect(source.types, isNotEmpty, reason: reason);
    }
  });

  test('every text file has a record, and is the text the record was made of',
      () {
    final files = Directory('$referencesDir/public_domain')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toSet();
    expect(files, {for (final s in sources) '${s.id}.txt'});
    for (final source in sources) {
      final bytes = source.file.readAsBytesSync();
      expect(sha256.convert(bytes).toString(), source.sha256,
          reason: '${source.id}: the text changed; compare it with its source '
              '(references/verify_sources.py) and record the new SHA-256');
      final text = utf8.decode(bytes);
      expect(RegExp(r'\S+').allMatches(text.replaceAll(cutMark, ' ')).length,
          source.words,
          reason: source.id);
      // A cut is marked exactly where the record says the text is trimmed.
      expect(text.contains(cutMark), source.treatment == 'trimmed',
          reason: source.id);
    }
  });

  test('the texts are in the stories\' length band', () {
    // A story is 74 to 179 words long today; a reference may be a short poem or up to about
    // twice a long story, so that a pair within a quarter of each other's length exists.
    for (final source in sources) {
      expect(source.words, inInclusiveRange(30, 400), reason: source.id);
    }
    final mid = sources.where((s) => s.words >= 100 && s.words <= 320).length;
    expect(mid, greaterThanOrEqualTo(sources.length * 2 ~/ 3));
  });

  test('the types the app offers each have a reference', () {
    final covered = {
      for (final source in sources) ...source.types,
      for (final summary in beats) ...summary.types,
    };
    expect(
        covered,
        containsAll([
          // The tones (with `sarcastic`, plan 7 of the batch) …
          'funny', 'exciting', 'calm', 'spooky', 'sadHopeful', 'serious',
          'dreamy', 'unbearablyBoring', 'sarcastic',
          // … and the genres but `musical`'s own (a sung piece: Lear's stands in).
          'fairyTale', 'rhyme', 'slapstick', 'detective', 'fable', 'musical',
          'ballad',
        ]));
    // The owner's wish (Q7): two short Holmes passages for `detective`.
    expect(
        sources.where((s) =>
            s.author == 'Arthur Conan Doyle' && s.types.contains('detective')),
        hasLength(2));
  });

  test('a judge reads neutral names where the record swaps them', () {
    final judged = {for (final t in publicDomainTexts()) t.id: t};
    for (final source in sources) {
      final text = judged[source.id]!;
      expect(text.group, TextGroup.reference);
      expect(text.stageText, isNull);
      expect(text.text, isNot(contains('[')), reason: source.id);
      for (final swap in source.neutralNames) {
        expect(source.verbatim, contains(swap.from), reason: source.id);
        expect(text.text, isNot(contains(swap.from)), reason: source.id);
      }
    }
    final holmes = judged['doyle-silver-blaze']!.text;
    expect(holmes, isNot(contains('Holmes')));
    expect(holmes, contains('remarked Mr. Hale.'));
    expect(
        publicDomainTexts(neutral: false)
            .firstWhere((t) => t.id == 'doyle-silver-blaze')
            .text,
        contains('remarked Sherlock Holmes.'));
  });

  test(
      'a beat summary is ours: it names its work as protected and quotes nothing',
      () {
    for (final summary in beats) {
      final reason = summary.id;
      expect(summary.work, isNotEmpty, reason: reason);
      expect(summary.by, contains('protected'), reason: reason);
      expect(summary.by, contains('nothing quoted'), reason: reason);
      expect(summary.by, matches(RegExp(r'\b(19|20)\d\d\b')), reason: reason);
      expect(['de', 'en'], contains(summary.language), reason: reason);
      expect(['plot', 'devices'], contains(summary.kind), reason: reason);
      expect(summary.types, isNotEmpty, reason: reason);
      // No quotation: no quotation mark of any kind in the summary.
      expect(summary.body, isNot(matches(RegExp('["“”„«»‚‘]'))),
          reason: reason);
      // Our title is not the work's.
      expect(summary.work.toLowerCase(),
          isNot(contains(summary.title.toLowerCase())),
          reason: reason);
      // Five to eight numbered beats.
      final numbered =
          RegExp(r'^\d+\. ', multiLine: true).allMatches(summary.body).length;
      expect(numbered, inInclusiveRange(5, 8), reason: reason);
      // Who wants what, the obstacle, the turn, the last image.
      final lead = summary.language == 'de'
          ? ['Wer will was:', 'Hindernis:', 'Wende:', 'Letztes Bild:']
          : ['Who wants what:', 'Obstacle:', 'Turn:', 'Last image:'];
      for (final part in lead) {
        expect(summary.body, contains(part), reason: reason);
      }
    }
    // The owner's wish (Q7): Douglas Adams and Terry Pratchett, as our analysis of devices.
    final devices = beats.where((b) => b.kind == 'devices').toList();
    expect(devices.map((b) => b.by),
        containsAll([contains('Douglas Adams'), contains('Terry Pratchett')]));
  });

  test('no beat summary shares a run of eight words with a listed excerpt', () {
    // The summaries carry no excerpt of their works, and the repository holds none: what can
    // be checked here is every text the repository does hold word for word.
    final listed = [for (final source in sources) source.verbatim];
    for (final summary in beatTexts()) {
      for (final text in listed) {
        expect(longestSharedRun(summary.text, text), lessThan(8),
            reason: summary.id);
      }
    }
    expect(
        longestSharedRun('one two three four five six seven eight nine',
            'Zero. One, two; three four five six seven eight!'),
        8);
  });

  test('a judge reading a beat summary sees neither the work nor its author',
      () {
    final summaries = {for (final b in beats) b.id: b};
    for (final text in beatTexts()) {
      final summary = summaries[text.id]!;
      expect(text.group, TextGroup.beats);
      expect(text.text, isNot(contains(summary.work)), reason: text.id);
      for (final name in [
        'Donaldson',
        'Klassen',
        'Janosch',
        'Pixar',
        'Lionni',
        'Sendak',
        'Willems',
        'Preußler',
        'Adams',
        'Pratchett'
      ]) {
        expect(text.text, isNot(contains(name)), reason: text.id);
      }
    }
  });

  test('the controls are dull by the code\'s own signals', () {
    var cheers = 0;
    for (final control in controls) {
      expect(control.words, inInclusiveRange(90, 190), reason: control.id);
      final lines = const LineSplitter()
          .convert(control.text)
          .where((l) => l.contains(': '))
          .toList();
      expect(lines.length, greaterThanOrEqualTo(10), reason: control.id);
      if (cheerPattern.hasMatch(lines.sublist(lines.length - 3).join(' '))) {
        cheers++;
      }
    }
    // Half of them end on the cheer or the moral the diagnosis counts; the others are dull
    // without it (nothing is wanted, nothing happens).
    expect(cheers, greaterThanOrEqualTo(4));
  });
}
