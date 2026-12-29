// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'fact_card.dart';
import 'play_commission.dart' show CommissionFigure;

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// [text] as the match compares it: its words in lower case, without hyphens and other
/// signs ("Hot-air balloon" is `hot air balloon`).
List<String> _wordsOf(String text) => [
      for (final word in text.toLowerCase().split(_notWord))
        if (word.isNotEmpty) word,
    ];

/// The most facts a story is dealt (plan fact-cards, Decision 4).
const mostFacts = 2;

/// The facts a story with [figures] in [language] (`de`, `en`) is dealt from [deck]: at most
/// [most] (two), none without a match (plan fact-cards; the app never asks a model for a
/// fact).
///
/// A fact matches when one of its subjects is named by a figure: by a whole word (or a run
/// of words, "polar bear") of its name or of what it is, in the story's language, as the
/// synonym table lists it, or by one of its tags (a tag the table names, the word of its
/// `kind:` tag, read in English in every story, or a tag of the family's own). Words are compared whole and the longest run
/// first: "Starfish" and "sea star" are the starfish, never also the star. The figures the
/// family chose are read; the library's candidates ([CommissionFigure.optional]) only when
/// there are no others.
///
/// Only facts that suit [audience] are dealt. Among the matching ones a fact whose
/// [FactCard.fits] names one of [fits] (the story's tone and genre ids) comes first; where
/// several are equal, [random] picks (seeded in tests). Never two facts on the same subject,
/// and never two that share a matched word or tag (the German "Eis" is ice and ice cream).
List<FactCard> matchFacts(
  Iterable<CommissionFigure> figures, {
  required String language,
  required FactDeck deck,
  required Random random,
  String audience = 'child',
  Iterable<String> fits = const [],
  int most = mostFacts,
}) {
  if (most <= 0 || deck.facts.isEmpty) return const [];
  final own = figures.where((f) => !f.optional).toList();
  final cast = own.isEmpty ? figures.toList() : own;
  // The subjects the cast names, each with what named it (a run of words, or a tag).
  final named = <String, Set<String>>{};
  void found(String subject, String by) =>
      named.putIfAbsent(subject, () => {}).add(by);

  final byTag = <String, List<String>>{};
  // The subjects by their words in the story's language, and in English (the tags' own).
  final byWords = <String, List<String>>{};
  final byTagWords = <String, List<String>>{};
  var longest = 1;
  for (final subject in deck.subjects.values) {
    for (final tag in subject.tags) {
      byTag.putIfAbsent(tag.toLowerCase(), () => []).add(subject.id);
    }
    for (final (table, code) in [(byWords, language), (byTagWords, 'en')]) {
      for (final word in subject.words[code] ?? const <String>[]) {
        final words = _wordsOf(word);
        if (words.isEmpty) continue;
        if (words.length > longest) longest = words.length;
        table.putIfAbsent(words.join(' '), () => []).add(subject.id);
      }
    }
  }
  void read(String? text, [Map<String, List<String>>? table]) {
    if (text == null) return;
    final words = _wordsOf(text);
    var at = 0;
    while (at < words.length) {
      var taken = 1;
      for (var n = min(longest, words.length - at); n >= 1; n--) {
        final run = words.sublist(at, at + n).join(' ');
        final subjects = (table ?? byWords)[run];
        if (subjects == null) continue;
        for (final subject in subjects) {
          found(subject, run);
        }
        taken = n;
        break;
      }
      at += taken;
    }
  }

  for (final figure in cast) {
    read(figure.name);
    read(figure.kind);
    for (final tag in figure.tags) {
      final id = tag.trim().toLowerCase();
      for (final subject in byTag[id] ?? const <String>[]) {
        found(subject, id);
      }
      final colon = id.indexOf(':');
      // A category's word is a word of the figure only for what it is (`kind:`): a colour,
      // a style or a setting names no subject ("orange" is no fruit there). A tag's word is
      // English in every story (`kind:wand` is no German "Wand", a wall).
      if (colon < 0) {
        read(id);
      } else if (id.startsWith('kind:')) {
        read(id.substring(colon + 1), byTagWords);
      }
    }
  }
  if (named.isEmpty) return const [];

  final wanted = fits.toSet();
  // Each matching fact with what named it.
  final matching = <(FactCard, Set<String>)>[
    for (final fact in deck.facts)
      if (fact.suits(audience))
        if ({
          for (final subject in fact.subjects) ...?named[subject],
        }
            case final by when by.isNotEmpty)
          (fact, by),
  ];
  final dealt = <(FactCard, Set<String>)>[];
  while (dealt.length < most) {
    final free = [
      for (final (fact, by) in matching)
        if (dealt.every((d) =>
            !identical(d.$1, fact) &&
            !d.$1.subjects.any(fact.subjects.contains) &&
            by.intersection(d.$2).isEmpty))
          (fact, by),
    ];
    if (free.isEmpty) break;
    final fitting = [
      for (final match in free)
        if (match.$1.fits.any(wanted.contains)) match,
    ];
    final from = fitting.isEmpty ? free : fitting;
    dealt.add(from[random.nextInt(from.length)]);
  }
  return [for (final (fact, _) in dealt) fact];
}
