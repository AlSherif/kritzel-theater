// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show FigureRef, JsonExtras;

/// Who says one of the family's own lines (ADR-0044, format v8): always somebody. Sealed; a
/// kind a later version adds is kept as an [OtherSpeaker] (ADR-0026).
sealed class LineSpeaker {
  const LineSpeaker();

  /// The kind as the storage format writes it.
  String get kind;

  /// The figures this speaker names; empty for the narrator, anyone and an unknown kind.
  List<FigureSpeaks> get figures => const [];
}

/// The narrator says the line.
final class NarratorSpeaks extends LineSpeaker {
  const NarratorSpeaks();

  @override
  String get kind => 'narrator';

  @override
  bool operator ==(Object other) => other is NarratorSpeaks;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'narrator';
}

/// One figure says the line: its [name] when it was picked and, when it was picked from the
/// story's figures, its [ref] (the ref survives a rename, the name a figure that is gone).
final class FigureSpeaks extends LineSpeaker {
  const FigureSpeaks(this.name, {this.ref, this.extras = JsonExtras.empty});

  final String name;
  final FigureRef? ref;

  /// Unknown keys of the stored figure, written back unchanged.
  final JsonExtras extras;

  @override
  String get kind => 'figure';

  @override
  List<FigureSpeaks> get figures => [this];

  @override
  bool operator ==(Object other) =>
      other is FigureSpeaks && other.name == name && other.ref == ref;

  @override
  int get hashCode => Object.hash(name, ref);

  @override
  String toString() => name;
}

/// One of two or more [figures] says the line: the writer chooses who fits.
final class OneOfSpeaks extends LineSpeaker {
  OneOfSpeaks(List<FigureSpeaks> figures)
      : figures = List.unmodifiable(figures);

  @override
  final List<FigureSpeaks> figures;

  @override
  String get kind => 'oneOf';

  @override
  bool operator ==(Object other) =>
      other is OneOfSpeaks &&
      other.figures.length == figures.length &&
      [for (final (i, f) in figures.indexed) f == other.figures[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hashAll(figures);

  @override
  String toString() => 'one of ${figures.join(', ')}';
}

/// Any figure of the story the writer finds fitting says the line (the narrator only when no
/// figure is on stage).
final class AnyoneSpeaks extends LineSpeaker {
  const AnyoneSpeaks();

  @override
  String get kind => 'anyone';

  @override
  bool operator ==(Object other) => other is AnyoneSpeaks;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'anyone';
}

/// A speaker of a [kind] this version doesn't know, with the [rest] of its stored object: kept
/// and written back as read; the writer is asked as for [AnyoneSpeaks].
final class OtherSpeaker extends LineSpeaker {
  const OtherSpeaker(this.kind, {this.rest = JsonExtras.empty});

  @override
  final String kind;
  final JsonExtras rest;

  /// Whether [kind] is a word the format takes: a letter, then letters and digits.
  static bool isWellFormed(String kind) =>
      RegExp(r'^[a-z][A-Za-z0-9]{0,31}$').hasMatch(kind);

  @override
  bool operator ==(Object other) => other is OtherSpeaker && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => kind;
}

/// One of the family's own lines (ADR-0044): who says it ([speaker], never nobody) and its
/// [text], kept word for word.
final class OwnLine {
  const OwnLine(this.speaker, this.text, {this.extras = JsonExtras.empty});

  final LineSpeaker speaker;
  final String text;

  /// Unknown keys of the stored line, written back unchanged.
  final JsonExtras extras;

  OwnLine withText(String text) => OwnLine(speaker, text, extras: extras);

  OwnLine withSpeaker(LineSpeaker speaker) =>
      OwnLine(speaker, text, extras: extras);

  @override
  bool operator ==(Object other) =>
      other is OwnLine && other.speaker == speaker && other.text == text;

  @override
  int get hashCode => Object.hash(speaker, text);

  @override
  String toString() => '$speaker: $text';
}

/// The figures a line's speaker names that the story no longer has: a figure with a ref that
/// is not among [present], or one known by name only whose name none of [present] carries
/// (upper and lower case aside). Empty for the narrator, anyone and a speaker whose figures
/// are all there.
List<FigureSpeaks> goneSpeakers(
    LineSpeaker speaker, Map<FigureRef, String?> present) {
  final names = {
    for (final name in present.values)
      if (name != null) name.trim().toLowerCase(),
  };
  bool gone(FigureSpeaks figure) => switch (figure.ref) {
        final ref? => !present.containsKey(ref),
        null => !names.contains(figure.name.trim().toLowerCase()),
      };
  return [
    for (final figure in speaker.figures)
      if (gone(figure)) figure,
  ];
}

/// [speaker] with its figures called as they are called now: by the names of [present], where
/// they are there by ref (a figure renamed after it was picked).
LineSpeaker namedNow(LineSpeaker speaker, Map<FigureRef, String?> present) {
  FigureSpeaks now(FigureSpeaks figure) => switch (present[figure.ref]) {
        final name? =>
          FigureSpeaks(name, ref: figure.ref, extras: figure.extras),
        null => figure,
      };
  return switch (speaker) {
    final FigureSpeaks figure => now(figure),
    OneOfSpeaks(:final figures) =>
      OneOfSpeaks([for (final figure in figures) now(figure)]),
    _ => speaker,
  };
}

/// The names that mean the narrator before a line's colon, lower case (German and English).
const narratorWords = {'erzähler', 'erzählerin', 'narrator', 'erzähler*in'};

final _named = RegExp(r'^([^:]{1,40}):\s*(.+)$');

/// The own lines written as text, one per non-blank row of [text], in order: `Name: words` is
/// that figure's line (by name, without a ref), `Erzähler:` or `Narrator:` and a row without a
/// name the narrator's. The words are kept as written (only the blanks around them and a pair
/// of quotes around all of them are taken off). The notation of recipes and test matrices; the
/// app's screens never read a line this way (ADR-0044: a row has its speaker picked).
List<OwnLine> parseOwnLines(String text) => [
      for (final raw in text.split('\n'))
        if (raw.trim() case final line when line.isNotEmpty) _parse(line),
    ];

/// The own lines of [rows], each `Name: words` ([parseOwnLines]).
List<OwnLine> ownLinesOf(Iterable<String> rows) =>
    [for (final row in rows) ...parseOwnLines(row)];

OwnLine _parse(String line) {
  final match = _named.firstMatch(line);
  if (match == null) return OwnLine(const NarratorSpeaks(), _unquoted(line));
  final name = match.group(1)!.trim();
  final text = _unquoted(match.group(2)!.trim());
  return narratorWords.contains(name.toLowerCase())
      ? OwnLine(const NarratorSpeaks(), text)
      : OwnLine(FigureSpeaks(name), text);
}

String _unquoted(String text) {
  const pairs = {'"': '"', '„': '“', '“': '”', '»': '«', '«': '»'};
  if (text.length >= 2) {
    final close = pairs[text[0]];
    if (close != null && text.endsWith(close)) {
      return text.substring(1, text.length - 1).trim();
    }
  }
  return text;
}
