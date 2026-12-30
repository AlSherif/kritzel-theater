// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show DrawingRef, FigureRef;
import '../../stage_sets/stage_sets_model.dart' show StageSet, StageSetId;
import 'story_request.dart' show FigureFacts;

/// The local pre-selection of "more from the library" (plan story-types-b-c, Decision 2): the
/// app scores the family's figures and stage sets by their text metadata against the prompt and
/// offers the best as optional candidates; the AI chooses among them. Pure: no AI, no image,
/// nothing read here (the caller passes the library's entries).

/// A library figure the pre-selection may offer: its text [facts] (what the request sends), the
/// drawing it was cut out of (for variety and the story's sources), how often stories and stage
/// sets use it and when it was made (ties: fewer uses, then newer first).
final class FigureCandidate {
  const FigureCandidate({
    required this.ref,
    required this.drawing,
    required this.facts,
    required this.createdAt,
    this.drawingSummary,
    this.uses = 0,
  });

  final FigureRef ref;
  final DrawingRef drawing;
  final FigureFacts facts;
  final DateTime createdAt;

  /// The drawing's summary (scored, not sent).
  final String? drawingSummary;
  final int uses;
}

/// A stage set the pre-selection may offer: the stage set with its stored description's
/// [summary] and [descriptionTags] (`category:word`), the names of the figures on its screens,
/// and how often stories use it.
final class StageSetCandidate {
  const StageSetCandidate({
    required this.stageSet,
    this.summary,
    this.descriptionTags = const [],
    this.figureNames = const [],
    this.uses = 0,
  });

  final StageSet stageSet;
  final String? summary;
  final List<String> descriptionTags;
  final List<String> figureNames;
  final int uses;
}

/// What the pre-selection offers, best first.
final class LibraryChoice {
  const LibraryChoice({this.figures = const [], this.stageSets = const []});

  static const none = LibraryChoice();

  final List<FigureCandidate> figures;
  final List<StageSetCandidate> stageSets;

  bool get isEmpty => figures.isEmpty && stageSets.isEmpty;
}

/// At most this many candidate figures and stage sets (Decision 4), and figures per drawing (a
/// varied choice).
const maxCandidateFigures = 24;
const maxCandidateStageSets = 3;
const maxCandidatesPerDrawing = 4;

/// The candidates for [prompt] (may be empty) from the library's [figures] and [stageSets],
/// leaving out the way's own ([ownFigures], [ownStageSets] and every figure placed on them) and
/// background plates. A figure scores by its name, what it is, its summary, its tags (each
/// fixed tag word also by its label in the story's language, [tagLabels]: id → label, so a
/// German prompt finds English tag ids; Decision 3), its drawing's title, summary, style and
/// technique words; a stage set by its title, setting, summary, tags and the names on its
/// screens. Prompt words are lower-cased, diacritics folded and lightly stemmed; a word matches
/// a metadata word that equals it, shares a stem of four letters or more ("dunkle", "dunkel"),
/// or is part of it as a compound ("Rittergeschichte" holds "Ritter"). The scored ones come first (higher score, then
/// fewer uses, then newer); the rest follow by the same tie rule, so a story without a matching
/// word still gets a varied choice; at most [maxCandidatesPerDrawing] figures of one drawing.
LibraryChoice libraryCandidates({
  required String prompt,
  required List<FigureCandidate> figures,
  required List<StageSetCandidate> stageSets,
  Iterable<FigureRef> ownFigures = const [],
  Iterable<StageSetId> ownStageSets = const [],
  Map<String, String> tagLabels = const {},
  int maxFigures = maxCandidateFigures,
  int maxStageSets = maxCandidateStageSets,
  int maxPerDrawing = maxCandidatesPerDrawing,
}) {
  final words = promptWords(prompt);
  final ownSets = {...ownStageSets};
  final taken = <FigureRef>{
    ...ownFigures,
    for (final c in stageSets)
      if (ownSets.contains(c.stageSet.id))
        for (final screen in c.stageSet.screens)
          for (final placed in screen.figures) placed.figure,
  };

  final scoredFigures = [
    for (final c in figures)
      if (!c.facts.plate && !taken.contains(c.ref))
        (candidate: c, score: _score(words, _figureFields(c, tagLabels))),
  ]..sort((a, b) => _order(a.score, b.score, a.candidate.uses, b.candidate.uses,
      a.candidate.createdAt, b.candidate.createdAt));
  final perDrawing = <DrawingRef, int>{};
  final chosenFigures = <FigureCandidate>[];
  for (final (:candidate, score: _) in scoredFigures) {
    if (chosenFigures.length >= maxFigures) break;
    final count = perDrawing[candidate.drawing] ?? 0;
    if (count >= maxPerDrawing) continue;
    perDrawing[candidate.drawing] = count + 1;
    chosenFigures.add(candidate);
  }

  final scoredSets = [
    for (final c in stageSets)
      if (!ownSets.contains(c.stageSet.id))
        (candidate: c, score: _score(words, _stageSetFields(c, tagLabels))),
  ]..sort((a, b) => _order(a.score, b.score, a.candidate.uses, b.candidate.uses,
      a.candidate.stageSet.updatedAt, b.candidate.stageSet.updatedAt));
  return LibraryChoice(
    figures: chosenFigures,
    stageSets: [
      for (final s in scoredSets.take(maxStageSets)) s.candidate,
    ],
  );
}

int _order(int scoreA, int scoreB, int usesA, int usesB, DateTime newA,
    DateTime newB) {
  if (scoreA != scoreB) return scoreB.compareTo(scoreA);
  if (usesA != usesB) return usesA.compareTo(usesB);
  return newB.compareTo(newA);
}

/// How much a field's match counts.
const _strong = 5, _medium = 3, _weak = 1;

List<(int, String?)> _figureFields(
        FigureCandidate c, Map<String, String> labels) =>
    [
      (_strong, c.facts.name),
      (_strong, c.facts.what),
      for (final tag in c.facts.tags) ...[
        for (final text in _tagTexts(tag, labels))
          (tag.startsWith('kind:') ? _strong : _medium, text),
      ],
      (_weak, c.facts.summary),
      (_weak, c.facts.drawingTitle),
      (_weak, c.drawingSummary),
      for (final word in [...c.facts.drawingStyle, ...c.facts.drawingTechnique])
        for (final text in _tagTexts(word, labels)) (_medium, text),
    ];

List<(int, String?)> _stageSetFields(
        StageSetCandidate c, Map<String, String> labels) =>
    [
      (_strong, c.stageSet.title),
      (_strong, c.stageSet.setting),
      for (final tag in [...c.stageSet.tags, ...c.descriptionTags])
        for (final text in _tagTexts(tag, labels)) (_medium, text),
      (_weak, c.summary),
      for (final name in c.figureNames) (_weak, name),
    ];

/// A tag's word (without its `category:`) and, for a fixed word, its label.
List<String> _tagTexts(String tag, Map<String, String> labels) {
  final colon = tag.indexOf(':');
  final word = colon < 0 ? tag : tag.substring(colon + 1);
  final id = word.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  return [word.replaceAll('_', ' '), if (labels[id] case final label?) label];
}

/// Each prompt word counts once, with its best field.
int _score(List<String> words, List<(int, String?)> fields) {
  if (words.isEmpty) return 0;
  final texts = [
    for (final (weight, text) in fields)
      if (text != null && text.trim().isNotEmpty) (weight, promptWords(text)),
  ];
  var score = 0;
  for (final word in words) {
    var best = 0;
    for (final (weight, fieldWords) in texts) {
      if (weight <= best) continue;
      if (fieldWords.any((w) => wordsMatch(word, w))) best = weight;
    }
    score += best;
  }
  return score;
}

/// The words of [text] for matching: lower-cased, diacritics folded, split at anything that
/// isn't a letter or digit, stemmed lightly; words under three letters and common filler words
/// (German and English: articles, "story", "Geschichte", …) left out.
List<String> promptWords(String text) {
  final folded = _fold(text.toLowerCase());
  return [
    for (final raw in folded.split(RegExp(r'[^a-z0-9]+')))
      if (raw.length >= 3 && !_fillers.contains(raw)) _stem(raw),
  ];
}

/// Whether the prompt word [p] matches the metadata word [m] (both from [promptWords]).
bool wordsMatch(String p, String m) {
  if (p == m) return true;
  // The same stem: a shared start of four letters or more that leaves at most one letter of
  // the shorter word ("dunkel" and "dunkl", "knight" and "knights").
  var common = 0;
  while (common < p.length && common < m.length && p[common] == m[common]) {
    common++;
  }
  final shorter = p.length < m.length ? p.length : m.length;
  if (common >= 4 && common >= shorter - 1) return true;
  // A compound: "rittergeschicht" holds "ritt", "drachenburg" holds "drach".
  return m.length >= 4 && p.length > m.length + 2 && p.contains(m);
}

const _suffixes = [
  'ungen', 'heit', 'keit', 'ing', 'ern', 'en', 'er', 'es', 'el', 'e', 's', //
  'n',
];

String _stem(String word) {
  for (final suffix in _suffixes) {
    if (word.endsWith(suffix) && word.length - suffix.length >= 4) {
      return word.substring(0, word.length - suffix.length);
    }
  }
  return word;
}

String _fold(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    final c = String.fromCharCode(rune);
    out.write(_folds[c] ?? c);
  }
  return out.toString();
}

const _folds = {
  'ä': 'a', 'ö': 'o', 'ü': 'u', 'ß': 'ss', 'à': 'a', 'á': 'a', 'â': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', 'î': 'i',
  'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ú': 'u', 'ù': 'u', 'û': 'u',
  'ç': 'c', 'ñ': 'n',
};

const _fillers = {
  // English
  'the', 'and', 'with', 'for', 'from', 'about', 'story', 'stories', 'tale',
  'who', 'that', 'this', 'into', 'some', 'one', 'two', 'are', 'was', 'his',
  'her', 'their', 'they', 'them', 'has', 'have', 'there', 'where', 'when',
  'make', 'please', 'want', 'like', 'very', 'little', 'big',
  // German
  'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem',
  'einer', 'eines', 'und', 'oder', 'mit', 'von', 'vom', 'zum', 'zur', 'fur',
  'uber', 'auf', 'aus', 'bei', 'nach', 'sich', 'sie', 'ihr', 'ihre', 'sein',
  'seine', 'ist', 'sind', 'war', 'wie', 'wer', 'dass', 'geschichte',
  'geschichten', 'bitte', 'mach', 'mache', 'machen', 'sehr', 'kleine',
  'kleiner', 'kleinen', 'grosse', 'grosser', 'grossen',
};
