// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'references.dart';
import 'signals.dart';
import 'story_text.dart';

// The references' guard (plan quality-harness, T3; the owner's Q7; plan new-cards, T2, Decisions
// 8 and 13): only what is free in the EU on the day the test runs, or openly licensed, may stand
// in the repository word for word; what is protected stands there only as our own summary.
// Offline; the comparison of each text with its source is `references/verify_sources.py`, run by
// hand (this test pins each text's SHA-256, so a text can't change without that run).

void main() {
  final all = referenceSources();
  // The first set (plan quality-harness) and the second (plan new-cards: newer, whole texts).
  final sources = [...all.where((s) => s.set == 1)];
  final newer = [...all.where((s) => s.set == 2)];
  final beats = beatSummaries(set: 1);
  final newerBeats = beatSummaries(set: 2);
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
    expect({for (final s in all) s.id}, hasLength(all.length));
    expect(all, hasLength(sources.length + newer.length));
  });

  test('the second set: about twenty whole texts for pairs, half German', () {
    final pairs = [...newer.where((s) => s.pair)];
    expect(pairs.length, inInclusiveRange(18, 26));
    for (final language in ['de', 'en']) {
      expect(pairs.where((s) => s.language == language).length,
          greaterThanOrEqualTo(8),
          reason: language);
    }
    // A handful of openly licensed ones among them, and longer texts with their summaries.
    expect(
        pairs.where((s) => s.licence != null).length, inInclusiveRange(3, 8));
    expect(newer.where((s) => !s.pair).length, inInclusiveRange(5, 10));
    expect(newerBeats, hasLength(newer.where((s) => !s.pair).length));
    for (final source in newer) {
      expect(source.treatment, 'whole', reason: source.id);
      expect(['little', 'child', 'teen', 'adult'], contains(source.audience),
          reason: source.id);
    }
    // Every audience has a text that may stand in a pair.
    expect({for (final s in pairs) s.audience},
        {'little', 'child', 'teen', 'adult'});
  });

  test('a text in a pair is whole and within the span; another says why not',
      () {
    for (final source in all) {
      final reason = source.id;
      if (source.pair) {
        expect(source.treatment, 'whole', reason: reason);
        expect(source.words, inInclusiveRange(pairWords.min, pairWords.max),
            reason: reason);
        expect(source.screenOnly, isNull, reason: reason);
        // No ancient fable in a pair (the owner's feedback on round 0's pairs).
        expect(source.author, isNot(contains('Aesop')), reason: reason);
      } else {
        expect(source.screenOnly, isNotEmpty, reason: reason);
      }
    }
    // A longer text of the second set is compared through a summary that names it.
    final summarised = {for (final b in newerBeats) b.textId};
    for (final source in newer.where((s) => !s.pair)) {
      expect(source.words, greaterThan(pairWords.max), reason: source.id);
      expect(summarised, contains(source.id), reason: source.id);
    }
    expect(publicDomainTexts(pairsOnly: true).map((t) => t.id),
        [for (final s in all.where((s) => s.pair)) s.id]);
    expect(publicDomainTexts(set: 1), hasLength(sources.length));
  });

  test('the EU term is counted in full years from the day', () {
    expect(latestDeathYear(DateTime(2026, 12, 31)), 1955);
    expect(latestDeathYear(DateTime(2027, 1, 1)), 1956);
    expect(latestDeathYear(DateTime(2027, 12, 31)), 1956);
  });

  test(
      'every verbatim text is free in the EU today or openly licensed, and says where it is from',
      () {
    final latest = latestDeathYear();
    for (final source in all) {
      final reason = source.id;
      expect(source.author, isNotEmpty, reason: reason);
      if (source.licence case final licence?) {
        // Decision 13: CC0, CC BY or CC BY-SA, with the licence's link and the attribution.
        expect(licence, matches(openLicence), reason: reason);
        expect(licence, isNot(matches(RegExp('NC|ND'))), reason: reason);
        expect(source.licenceUrl, startsWith('https://creativecommons.org/'),
            reason: reason);
        expect(source.folder, 'open_licence', reason: reason);
        final attribution = source.attribution ?? '';
        expect(attribution, contains(source.title), reason: reason);
        expect(attribution, contains(source.author), reason: reason);
        expect(attribution, contains(licence), reason: reason);
        expect(attribution, contains(source.licenceUrl!), reason: reason);
      } else {
        expect(source.folder, 'public_domain', reason: reason);
        expect(source.authorDied, isNotNull, reason: reason);
        expect(source.authorDied, lessThanOrEqualTo(latest), reason: reason);
        expect(source.attribution, isNull, reason: reason);
        // The edition names a year of the author's time or a reprint's.
        expect(source.edition, matches(RegExp(r'\b1[5-9]\d\d\b')),
            reason: reason);
      }
      // A translation is its translator's work too.
      expect(source.translator == null, source.translatorDied == null,
          reason: reason);
      if (source.translatorDied case final died?) {
        expect(died, lessThanOrEqualTo(latest), reason: reason);
      }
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
    for (final folder in ['public_domain', 'open_licence']) {
      final files = Directory('$referencesDir/$folder')
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toSet();
      expect(files,
          {for (final s in all.where((s) => s.folder == folder)) '${s.id}.txt'},
          reason: folder);
    }
    for (final source in all) {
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

  test('the first set\'s texts are in the stories\' length band', () {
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
      for (final source in all) ...source.types,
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
    for (final source in all) {
      final text = judged[source.id]!;
      expect(text.group, TextGroup.reference);
      expect(text.stageText, isNull);
      expect(text.text, isNot(contains('[')), reason: source.id);
      for (final swap in source.neutralNames) {
        expect(source.verbatim, contains(swap.from), reason: source.id);
        expect(text.text, isNot(contains(swap.from)), reason: source.id);
      }
    }
    // A title that gives the text away is swapped too.
    final potter = judged['potter-the-story-of-miss-moppet']!;
    expect(potter.title, 'The Story of Miss Tibbet');
    expect(potter.text, isNot(contains('Moppet')));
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
    // A summary of the second set is of a free text the references hold whole: it says so,
    // names the text, and is ours in the same way.
    for (final summary in newerBeats) {
      final reason = summary.id;
      final source = newer.firstWhere((s) => s.id == summary.textId);
      expect(summary.by, contains('free in the EU'), reason: reason);
      expect(summary.by, contains('nothing quoted'), reason: reason);
      expect(summary.language, source.language, reason: reason);
      expect(summary.kind, 'plot', reason: reason);
      expect(summary.types, source.types, reason: reason);
      expect(summary.body, isNot(matches(RegExp('["“”„«»‚‘]'))),
          reason: reason);
      expect(source.title.toLowerCase(),
          isNot(contains(summary.title.toLowerCase())),
          reason: reason);
      final numbered =
          RegExp(r'^\d+\. ', multiLine: true).allMatches(summary.body).length;
      expect(numbered, inInclusiveRange(5, 8), reason: reason);
      final lead = summary.language == 'de'
          ? ['Wer will was:', 'Hindernis:', 'Wende:', 'Letztes Bild:']
          : ['Who wants what:', 'Obstacle:', 'Turn:', 'Last image:'];
      for (final part in lead) {
        expect(summary.body, contains(part), reason: reason);
      }
      expect(
          summary.body.split(RegExp(r'\s+')).length, inInclusiveRange(120, 330),
          reason: reason);
    }
    // The owner's wish (Q7): Douglas Adams and Terry Pratchett, as our analysis of devices.
    final devices = beats.where((b) => b.kind == 'devices').toList();
    expect(devices.map((b) => b.by),
        containsAll([contains('Douglas Adams'), contains('Terry Pratchett')]));
  });

  test('no beat summary shares a run of eight words with a listed excerpt', () {
    // The summaries carry no excerpt of their works, and the repository holds none: what can
    // be checked here is every text the repository does hold word for word.
    final listed = [for (final source in all) source.verbatim];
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
    final summaries = {for (final b in beatSummaries()) b.id: b};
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
        'Pratchett',
        'Saki',
        'Munro',
        'Leacock',
        'Tucholsky',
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
