// SPDX-License-Identifier: AGPL-3.0-or-later

/// A piece of a normalized line: a word or a punctuation mark the voice pauses at.
sealed class TextPiece {
  const TextPiece();
}

final class WordPiece extends TextPiece {
  const WordPiece(this.word);

  final String word;

  @override
  bool operator ==(Object other) => other is WordPiece && other.word == word;

  @override
  int get hashCode => word.hashCode;

  @override
  String toString() => 'word($word)';
}

final class PausePiece extends TextPiece {
  const PausePiece(this.mark);

  /// One of `, . ! ? ; :` (the punctuation the Piper voices were trained with).
  final String mark;

  @override
  bool operator ==(Object other) => other is PausePiece && other.mark == mark;

  @override
  int get hashCode => mark.hashCode;

  @override
  String toString() => 'pause($mark)';
}

/// Splits a normalized line into words and pauses. Dashes, brackets and ellipses become pauses
/// (comma or full stop); quotes and other symbols are left out; hyphenated words are split
/// ("Zickzack-Zebra" → two words); an apostrophe between letters stays in the word ("I'm").
/// Repeated pauses collapse into the strongest.
List<TextPiece> textPieces(String text) {
  final pieces = <TextPiece>[];
  final word = StringBuffer();

  void endWord() {
    if (word.isEmpty) return;
    pieces.add(WordPiece(word.toString()));
    word.clear();
  }

  void pause(String mark) {
    endWord();
    if (pieces.isEmpty) return; // no pause before the first word
    final last = pieces.last;
    if (last is PausePiece) {
      if (_strength(mark) > _strength(last.mark)) {
        pieces[pieces.length - 1] = PausePiece(mark);
      }
      return;
    }
    pieces.add(PausePiece(mark));
  }

  final chars = text.runes.map(String.fromCharCode).toList();
  for (var i = 0; i < chars.length; i++) {
    final char = chars[i];
    final previous = i > 0 ? chars[i - 1] : '';
    final next = i + 1 < chars.length ? chars[i + 1] : '';
    if (isWordChar(char)) {
      word.write(char);
    } else if (_apostrophes.contains(char) &&
        isWordChar(previous) &&
        isWordChar(next)) {
      word.write("'");
    } else if (',.!?;:'.contains(char)) {
      pause(char);
    } else if (char == '…') {
      pause('.');
    } else if ('-‐‑'.contains(char) &&
        isWordChar(previous) &&
        isWordChar(next)) {
      endWord();
    } else if ('—–()[]{}'.contains(char) || char == '-') {
      pause(',');
    } else {
      endWord(); // spaces, quotes, symbols
    }
  }
  endWord();
  return pieces;
}

/// A letter or digit of a word (Latin letters with diacritics included).
bool isWordChar(String char) {
  if (char.isEmpty) return false;
  final c = char.runes.first;
  return (c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      (c >= 0xC0 && c <= 0x24F && c != 0xD7 && c != 0xF7) ||
      c == 0xDF;
}

const _apostrophes = {"'", '’', '‘', '`', '´'};

int _strength(String mark) => switch (mark) {
      '.' || '!' || '?' => 2,
      ';' || ':' => 1,
      _ => 0,
    };

/// Joins phonemized words and pauses into a Piper phoneme string: words separated by spaces, a
/// pause mark right after its word ("hˈaloː, ɪç bɪn").
String joinPhonemes(List<(TextPiece, String)> pieces) {
  final out = StringBuffer();
  for (final (piece, phonemes) in pieces) {
    switch (piece) {
      case PausePiece(:final mark):
        out.write(mark);
      case WordPiece():
        if (phonemes.isEmpty) continue;
        if (out.isNotEmpty) out.write(' ');
        out.write(phonemes);
    }
  }
  return out.toString().trim();
}
