// SPDX-License-Identifier: AGPL-3.0-or-later

import 'audience_rules.dart';

/// How rough a listed word is (plan language-check, Decision 1; plan story-audiences): [mild]
/// and [strong] words (rude words and swear words) are blocked for the little ones and for kids;
/// a [sexual] word (a crude word for sex or the body) and a [slur] (a hateful word against a
/// group of people) are blocked for them and for big kids and teens, who may read swear words
/// (the owner, 2026-12-27); grown-ups are not checked.
enum WordLevel {
  mild,
  strong,
  sexual,
  slur;

  /// Whether a word of this level is blocked for [audience] (an unknown audience reads as
  /// child).
  bool blocksFor(AiAudience audience) => switch (audience.effective) {
        AiAudience.adult => false,
        AiAudience.teen => this == sexual || this == slur,
        _ => true,
      };
}

/// One entry of a word list: a [word] (folded like the text it is compared with) that matches a
/// whole word, or, as a [stem], also inside a longer word (a German compound).
final class WordEntry {
  const WordEntry(this.word, this.level, {this.stem = false});

  final String word;
  final WordLevel level;
  final bool stem;
}

/// One language's list ([language]: `de`, `en`), as read from its file.
final class WordList {
  WordList(this.language, List<WordEntry> entries)
      : entries = List.unmodifiable(entries);

  final String language;
  final List<WordEntry> entries;
}

/// The project's lists and its false friends ([allow]: words that never match, also inside a
/// longer word, e.g. "Barsch" around "arsch").
final class WordLists {
  WordLists(
      {List<WordList> lists = const [], Iterable<String> allow = const []})
      : lists = List.unmodifiable(lists),
        allow = List.unmodifiable({
          for (final a in allow)
            if (foldWord(a) case final f when f.isNotEmpty) f
        });

  /// No lists: nothing is ever found (a gateway built without the lists).
  static final empty = WordLists();

  final List<WordList> lists;
  final List<String> allow;
}

/// Reads a list file (plan language-check, "Repository and architecture"): one entry per line,
/// `<word or stem><TAB><level>`; a trailing `*` marks a stem; `#` starts a comment; blank lines
/// are skipped; the levels are `mild`, `strong`, `sexual` and `slur`. A line without a level, or with a
/// level this version doesn't know, counts as [WordLevel.slur]: the safe side, blocked for every
/// checked audience (ADR-0026: kept, never dropped). A version before the levels `sexual` and
/// `slur` read such a line, and those two, as `strong`, which it blocked for its teens too.
WordList parseWordList(String language, String text) {
  final entries = <WordEntry>[];
  for (final raw in text.split('\n')) {
    final line = _uncommented(raw);
    if (line.isEmpty) continue;
    final fields = line.split('\t');
    var word = fields.first.trim();
    final level = switch (fields.length > 1 ? fields[1].trim() : '') {
      'mild' => WordLevel.mild,
      'strong' => WordLevel.strong,
      'sexual' => WordLevel.sexual,
      _ => WordLevel.slur,
    };
    final stem = word.endsWith('*');
    if (stem) word = word.substring(0, word.length - 1);
    final folded = foldWord(word);
    if (folded.isEmpty) continue;
    entries.add(WordEntry(folded, level, stem: stem));
  }
  return WordList(language, entries);
}

/// Reads the false friends' file: one word per line, `#` comments.
List<String> parseAllowList(String text) => [
      for (final raw in text.split('\n'))
        if (_uncommented(raw) case final line when line.isNotEmpty) line,
    ];

String _uncommented(String line) {
  final hash = line.indexOf('#');
  return (hash < 0 ? line : line.substring(0, hash)).trim();
}

/// One word found: [word] as it is written in the text, the list's [entry] it matched, its
/// [level] and the [language] of its list.
final class WordHit {
  const WordHit(this.word, this.entry, this.level, this.language);

  final String word;
  final String entry;
  final WordLevel level;
  final String language;

  @override
  bool operator ==(Object other) =>
      other is WordHit &&
      other.word == word &&
      other.entry == entry &&
      other.level == level &&
      other.language == language;

  @override
  int get hashCode => Object.hash(word, entry, level, language);

  @override
  String toString() => 'WordHit($word ~ $entry, ${level.name}, $language)';
}

/// The on-device check for improper language (plan language-check, Decisions 1 and 5): finds the
/// listed words in a text for an audience. The text is folded first (lower case, accents and
/// umlauts to their base letter, `ß` to `ss`, full-width letters to ASCII, zero-width marks
/// dropped; inside a word with letters the digits `0 1 3 4 5 7` and `@ $` read as `o i e a s t a
/// s`), letters spaced out by single separators ("s c h …", "f.u.c.k") are joined, and then a
/// whole word matches a word entry and a stem entry matches anywhere inside a word, unless a false
/// friend ([WordLists.allow]) or a word the parent marked as fine on this device ([fine]) covers
/// it. Pure: the lists come from the `WordListSource` port.
final class WordCheck {
  WordCheck(this.lists, {Iterable<String> fine = const []})
      : fine = Set.unmodifiable({
          for (final f in fine)
            if (_foldFine(f) case final w when w.isNotEmpty) w
        }) {
    for (final list in lists.lists) {
      for (final entry in list.entries) {
        if (entry.stem) {
          _stems.add((entry, list.language));
        } else {
          _words.putIfAbsent(entry.word, () => (entry, list.language));
        }
      }
    }
  }

  /// A check without lists: finds nothing.
  static final none = WordCheck(WordLists.empty);

  final WordLists lists;

  /// The words the parent marked as fine on this device, folded.
  final Set<String> fine;
  final _words = <String, (WordEntry, String)>{};
  final _stems = <(WordEntry, String)>[];

  /// Whether [audience]'s requests are checked at all (everyone but grown-ups; big kids and
  /// teens only for sexual words and slurs, see [WordLevel.blocksFor]; an unknown audience reads as child).
  static bool checks(AiAudience audience) =>
      audience.effective != AiAudience.adult;

  /// This check with [more] words marked as fine.
  WordCheck withFine(Iterable<String> more) =>
      WordCheck(lists, fine: {...fine, ...more});

  /// The listed words in [text] that are blocked for [audience], each found word once, in the
  /// order they appear.
  List<WordHit> check(String text, AiAudience audience) {
    if (!checks(audience) || (_words.isEmpty && _stems.isEmpty)) {
      return const [];
    }
    final hits = <WordHit>{};
    for (final token in _tokens(text)) {
      final folded = token.folded;
      if (fine.contains(folded)) continue;
      if (_words[folded] case (final entry, final language)?
          when entry.level.blocksFor(audience)) {
        hits.add(WordHit(token.written, entry.word, entry.level, language));
        continue;
      }
      if (_stems.isEmpty) continue;
      List<(int, int)>? covered;
      for (final (entry, language) in _stems) {
        if (!entry.level.blocksFor(audience)) continue;
        var at = folded.indexOf(entry.word);
        while (at >= 0) {
          covered ??= _coveredSpans(folded);
          final end = at + entry.word.length;
          if (!covered.any((c) => c.$1 <= at && end <= c.$2)) {
            hits.add(WordHit(token.written, entry.word, entry.level, language));
            break;
          }
          at = folded.indexOf(entry.word, at + 1);
        }
      }
    }
    return hits.toList();
  }

  /// The spans of [folded] a false friend or a fine word covers.
  List<(int, int)> _coveredSpans(String folded) => [
        for (final word in [...lists.allow, ...fine])
          for (var at = folded.indexOf(word);
              at >= 0;
              at = folded.indexOf(word, at + 1))
            (at, at + word.length),
      ];
}

/// One word of a text: as [written] and [folded].
typedef _Token = ({String written, String folded});

/// What one character of the text is, after folding.
enum _Kind { letter, digit, separator, other }

const _separators = ' \t.-_*·,\'’"/|+~';

/// The words of [text]: maximal runs of letters and digits (a run without a letter is a number
/// and skipped), with runs of single letters spaced out by short separators joined into one word.
List<_Token> _tokens(String text) {
  final runes = text.runes.toList();
  final folded = <String>[];
  final kinds = <_Kind>[];
  for (final rune in runes) {
    final f = _foldRune(rune);
    folded.add(f);
    kinds.add(switch (f) {
      '' => _Kind.letter, // a zero-width mark: part of the word around it
      _ when _isLetter(f) => _Kind.letter,
      _ when _leet.containsKey(f) => _Kind.digit,
      _ when _separators.contains(f) => _Kind.separator,
      _ => _Kind.other,
    });
  }
  // The raw words with their rune spans.
  final words = <({int start, int end, String written, String folded})>[];
  var i = 0;
  while (i < runes.length) {
    if (kinds[i] != _Kind.letter && kinds[i] != _Kind.digit) {
      i++;
      continue;
    }
    final start = i;
    var hasLetter = false;
    final buffer = StringBuffer();
    while (i < runes.length &&
        (kinds[i] == _Kind.letter || kinds[i] == _Kind.digit)) {
      if (kinds[i] == _Kind.letter && folded[i].isNotEmpty) hasLetter = true;
      buffer.write(folded[i]);
      i++;
    }
    if (!hasLetter) continue;
    final word = buffer.toString().split('').map((c) => _leet[c] ?? c).join();
    words.add((
      start: start,
      end: i,
      written: String.fromCharCodes(runes.sublist(start, i)),
      folded: word,
    ));
  }
  final out = <_Token>[
    for (final w in words) (written: w.written, folded: w.folded)
  ];
  // Spaced-out letters: at least three one-letter words, each gap one or two separators.
  var run = <int>[];
  void flush() {
    if (run.length >= 3) {
      final first = words[run.first], last = words[run.last];
      out.add((
        written: String.fromCharCodes(runes.sublist(first.start, last.end)),
        folded: [for (final k in run) words[k].folded].join(),
      ));
    }
    run = [];
  }

  for (var k = 0; k < words.length; k++) {
    final w = words[k];
    if (w.folded.length != 1) {
      flush();
      continue;
    }
    if (run.isNotEmpty) {
      final gap = w.start - words[run.last].end;
      final onlySeparators = gap >= 1 &&
          gap <= 2 &&
          [for (var g = words[run.last].end; g < w.start; g++) kinds[g]]
              .every((kind) => kind == _Kind.separator);
      if (!onlySeparators) flush();
    }
    run.add(k);
  }
  flush();
  return out;
}

bool _isLetter(String folded) => _letter.hasMatch(folded);
final _letter = RegExp(r'^\p{L}+$', unicode: true);

/// Digits and symbols that stand for letters inside a word (Decision 5).
const _leet = {
  '0': 'o',
  '1': 'i',
  '3': 'e',
  '4': 'a',
  '5': 's',
  '7': 't',
  '@': 'a',
  r'$': 's',
  '2': '2',
  '6': '6',
  '8': '8',
  '9': '9',
};

/// [word] folded as the check compares it (lower case, accents, umlauts, `ß`, full-width
/// letters; no digit mapping): the form list entries and fine words are kept in.
String foldWord(String word) =>
    word.trim().runes.map(_foldRune).where(_isLetterOrEmpty).join();

/// A fine word folded the way the check folds the word it was flagged as: digits and symbols
/// inside a word read as letters ("5h1t" as the flagged token's "shit"), so marking a flagged word
/// as fine always lets it pass; spaced-out letters give their joined word.
String _foldFine(String word) {
  final tokens = _tokens(word.trim());
  if (tokens.isEmpty) return foldWord(word);
  return tokens
      .map((t) => t.folded)
      .reduce((a, b) => b.length > a.length ? b : a);
}

bool _isLetterOrEmpty(String f) => f.isNotEmpty && _isLetter(f);

/// One character folded: lower case, then the fold table; zero-width and combining marks give
/// the empty string.
String _foldRune(int rune) {
  // Full-width ASCII (U+FF01–U+FF5E) to ASCII.
  if (rune >= 0xFF01 && rune <= 0xFF5E) rune -= 0xFEE0;
  // Combining marks, zero-width characters, the soft hyphen.
  if ((rune >= 0x0300 && rune <= 0x036F) ||
      (rune >= 0x200B && rune <= 0x200D) ||
      rune == 0xFEFF ||
      rune == 0x00AD) {
    return '';
  }
  final lower = String.fromCharCode(rune).toLowerCase();
  return _fold[lower] ?? lower;
}

const _fold = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', //
  'æ': 'ae', 'ç': 'c', 'č': 'c', 'ć': 'c', 'ď': 'd', 'ð': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ě': 'e', 'ę': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i',
  'ł': 'l', 'ñ': 'n', 'ń': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o',
  'œ': 'oe', 'ř': 'r', 'š': 's', 'ś': 's', 'ß': 'ss', 'ẞ': 'ss', 'ť': 't',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u',
  'ý': 'y', 'ÿ': 'y', 'ž': 'z', 'ź': 'z', 'ż': 'z',
};
