// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/playwright/data/craft_deck_codec.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

import '../references.dart';

// Round 1's draft craft cards (plan round-1-variants, T1): `cards.json` in the card file format
// of plan craft-cards, read by the app's own reader, with the kinds the app keeps and does not
// deal yet (core, audience, spice, language, step); the device notes in `devices/` (our own
// words on Douglas Adams's and Terry Pratchett's devices, nothing quoted); the exemplars in
// `exemplars/exemplars.json`, each a passage of a verbatim public-domain reference text. The
// eval's only: the app's writer reads `assets/stories/playwright/cards.json` until plan
// new-cards moves what round 1 keeps.

const draftCardsDir = 'test/eval/story_quality/cards';

/// The study's deck (plan new-cards): the craft study's rewrite of round 1's deck with pass 1.
const studyDeckFile = 'cards-2.json';

/// The draft card kinds beside the app's tone, genre and idea.
abstract final class DraftKinds {
  static const core = 'core';
  static const audience = 'audience';
  static const spice = 'spice';
  static const language = 'language';
  static const step = 'step';
}

/// A passage of a verbatim reference text, dealt for the voice only.
final class Exemplar {
  Exemplar(this.id, this.reference, this.language, this.text, this.types,
      this.names);

  final String id;

  /// The reference text it is a passage of (`references/sources.json`).
  final String reference;
  final String language;

  /// The passage, word for word.
  final String text;

  /// The tones and genres it is dealt to.
  final List<String> types;

  /// Its proper names: a story that uses one took more than the voice.
  final List<String> names;

  int get lines => const LineSplitter()
      .convert(text)
      .where((l) => l.trim().isNotEmpty)
      .length;
  int get words => RegExp(r'\S+').allMatches(text).length;
}

/// The longest an exemplar may be: six lines of verse, or a prose passage of this many words.
const exemplarMaxLines = 6;
const exemplarMaxWords = 90;

/// The draft cards.
final class DraftCards {
  DraftCards._(this.deck, this.exemplars, this._devices, this._beats);

  /// The file of pass [n] on the weakest cards (plan round-1-variants, T4): a card file that
  /// holds only the cards the pass rewrote.
  static String passFile(int n, {String dir = draftCardsDir}) =>
      '$dir/passes/pass-$n.json';

  /// The ids (`kind/id`) of the cards pass [n] rewrote; empty when there is no such pass.
  static Set<String> passCards(int n, {String dir = draftCardsDir}) {
    final file = File(passFile(n, dir: dir));
    if (!file.existsSync()) return const {};
    return {
      for (final card in decodeCraftDeck(file.readAsStringSync()).cards)
        '${card.kind}/${card.id}',
    };
  }

  /// These cards with the cards of passes 1 to [n] in place of their earlier texts.
  DraftCards withPasses(int n, {String dir = draftCardsDir}) {
    var cards = [...deck.cards];
    for (var pass = 1; pass <= n; pass++) {
      final file = File(passFile(pass, dir: dir));
      if (!file.existsSync()) throw StateError('no ${file.path}');
      for (final changed in decodeCraftDeck(file.readAsStringSync()).cards) {
        final at = cards
            .indexWhere((c) => c.kind == changed.kind && c.id == changed.id);
        if (at < 0) {
          throw StateError('pass $pass rewrites a card the deck does not '
              'have: ${changed.kind}/${changed.id}');
        }
        cards[at] = changed;
      }
    }
    return DraftCards._(
        CraftDeck(cards, version: deck.version), exemplars, _devices, _beats);
  }

  /// The study's deck (plan new-cards, T1): `cards-2.json`, with four audiences, no spice and
  /// no exemplar.
  factory DraftCards.study({String dir = draftCardsDir}) =>
      DraftCards.load(dir: dir, file: studyDeckFile);

  factory DraftCards.load(
      {String dir = draftCardsDir, String file = 'cards.json'}) {
    final deck = decodeCraftDeck(File('$dir/$file').readAsStringSync());
    final sources = {for (final s in referenceSources()) s.id: s};
    final list =
        (jsonDecode(File('$dir/exemplars/exemplars.json').readAsStringSync())
            as Map<String, Object?>)['exemplars']! as List;
    final exemplars = <Exemplar>[];
    for (final entry in list.cast<Map<String, Object?>>()) {
      final id = entry['id']! as String;
      final source = sources[entry['reference']];
      if (source == null) {
        throw FormatException('exemplar $id: no reference text '
            '"${entry['reference']}"');
      }
      final whole = source.file.readAsStringSync();
      final String text;
      if (entry['lines'] case [final int from, final int to]) {
        final lines = const LineSplitter().convert(whole);
        if (from < 1 || to < from || to > lines.length) {
          throw FormatException('exemplar $id: no lines $from..$to');
        }
        text = lines.sublist(from - 1, to).join('\n').trim();
      } else {
        final from = whole.indexOf(entry['from']! as String);
        final end = entry['to']! as String;
        final to = from < 0 ? -1 : whole.indexOf(end, from);
        if (from < 0 || to < 0) {
          throw FormatException('exemplar $id: its passage is not in '
              '${source.id}');
        }
        text = whole.substring(from, to + end.length).trim();
      }
      exemplars.add(Exemplar(
          id,
          source.id,
          source.language,
          text,
          [...entry['for']! as List].cast<String>(),
          [...entry['names'] as List? ?? const []].cast<String>()));
    }
    final devices = <String, String>{};
    for (final file in Directory('$dir/devices')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.md'))) {
      final id = file.uri.pathSegments.last.replaceFirst(RegExp(r'\.md$'), '');
      final body = file.readAsStringSync();
      final at = body.indexOf('Device:');
      if (at < 0) throw FormatException('device note $id: no "Device:"');
      devices[id] = body.substring(at + 'Device:'.length).trim();
    }
    return DraftCards._(deck, exemplars, devices, beatSummaries(set: 1));
  }

  /// The cards as the app's reader reads them: tones, genres and ideas are dealt by the app's
  /// request builder from this deck.
  final CraftDeck deck;
  final List<Exemplar> exemplars;
  final Map<String, String> _devices;
  final List<BeatSummary> _beats;

  /// The device notes by id.
  Map<String, String> get devices => Map.unmodifiable(_devices);

  CraftCard _card(String kind, String id) {
    final card = deck.card(kind, id);
    if (card == null) throw StateError('no draft card $kind/$id');
    return card;
  }

  /// The craft core's twelve rules.
  String get core => _card(DraftKinds.core, 'craftCore').text;

  /// The audience card of [audience] (`child`, `teen`, `adult`; the study's deck has `little`
  /// too). A deck without a card for `little` writes for it with its `child` card (round 1's
  /// deck in the check of plan new-cards).
  String audience(String audience) =>
      (deck.card(DraftKinds.audience, audience) ??
              _card(DraftKinds.audience, 'child'))
          .text;

  /// The play's length for [audience]: `lengthLittle` for `little` where the deck has it,
  /// else the short or the [full] length.
  String length(String audience, {bool full = false}) =>
      (audience == 'little' ? deck.card(DraftKinds.step, 'lengthLittle') : null)
          ?.text ??
      step(full ? 'lengthFull' : 'lengthShort');

  /// The language card of [language] (`de`, `en`).
  String language(String language) => _card(DraftKinds.language, language).text;

  /// A step prompt or one of its parts (`plan`, `play`, `edit`, `stage` …).
  String step(String id) => _card(DraftKinds.step, id).text;

  /// The spices that can be dealt: every spice but one that needs a card this round has not
  /// (`trueFact` needs a fact card, plan fact-cards).
  List<CraftCard> get spices => [
        for (final card in deck.cards)
          if (card.kind == DraftKinds.spice && card.extras['needs'] == null)
            card,
      ];

  /// The spice of the story with [seed] (a job's own number: the same story is dealt the same
  /// spice in every arm).
  CraftCard spiceOf(int seed) => spices[seed % spices.length];

  /// A tone's or a genre's text for [audience]: its common text, and its text for that
  /// audience where it has one (`sarcastic`; in the study's deck a `little` text on some
  /// cards). An audience the card has no text for gets the common text.
  String toneText(CraftCard tone, String audience) {
    if (_insteadFor(tone, audience) case final own?) return own;
    final by = tone.extras['byAudience'];
    final more = by is Map ? by[audience] : null;
    return more is String ? '${tone.text} $more' : tone.text;
  }

  /// A card's text for [audience] that stands in place of its common text (`insteadFor`): the
  /// little ones' `sarcastic` has no irony in it, so the common text and the device notes,
  /// which ask for irony, are not shown to that writer at all (plan new-cards, Decision 16).
  String? _insteadFor(CraftCard card, String audience) {
    final own = card.extras['insteadFor'];
    return own is Map && own[audience] is String
        ? own[audience] as String
        : null;
  }

  /// The device notes [card] carries, in its order.
  List<String> devicesOf(CraftCard card) => [
        for (final id in card.extras['devices'] as List? ?? const [])
          if (_devices[id] case final note?) note,
      ];

  /// A tone's or a genre's text as a writer of [audience] reads it: the card's text, a tone's
  /// text for that audience, and the device notes the card carries.
  String textFor(CraftCard card, String audience) {
    final text = toneText(card, audience);
    if (_insteadFor(card, audience) != null) return text;
    final notes = devicesOf(card);
    return notes.isEmpty ? text : '$text Devices that fit: ${notes.join(' ')}';
  }

  /// This deck with every tone and genre carrying its text for [audience] (the app's request
  /// builder writes a card's one text).
  CraftDeck deckFor(String audience) => CraftDeck([
        for (final card in deck.cards)
          card.kind == CardKinds.tone || card.kind == CardKinds.genre
              ? _copy(card, textFor(card, audience))
              : card,
      ], version: deck.version);

  /// This deck with the tones' texts replaced by [text] and no genre or idea text: for the
  /// stager, which gets a tone's mood and looks and none of the craft.
  CraftDeck stagerDeck(String text) => CraftDeck([
        for (final card in deck.cards)
          if (card.kind == CardKinds.tone) _copy(card, text),
      ], version: deck.version);

  /// The exemplars dealt to a story of [tone] and [genre] in [language].
  List<Exemplar> exemplarsFor(
          {String? tone, String? genre, required String language}) =>
      [
        for (final e in exemplars)
          if (e.language == language &&
              (e.types.contains(tone) || e.types.contains(genre)))
            e,
      ];

  /// The beat summaries (plan quality-harness's, our own words) that stand for [tone] or
  /// [genre]: the plots first, an author's devices after them.
  List<BeatSummary> beatsFor({String? tone, String? genre}) {
    final fitting = [
      for (final b in _beats)
        if (b.types.contains(tone) || b.types.contains(genre)) b,
    ];
    return [
      ...fitting.where((b) => b.kind == 'plot'),
      ...fitting.where((b) => b.kind != 'plot'),
    ];
  }
}

CraftCard _copy(CraftCard card, String text) => CraftCard(
    kind: card.kind,
    id: card.id,
    labels: card.labels,
    text: text,
    mood: card.mood,
    looks: card.looks,
    extras: card.extras);
