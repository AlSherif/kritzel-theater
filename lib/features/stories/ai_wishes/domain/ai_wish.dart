// SPDX-License-Identifier: AGPL-3.0-or-later

/// What the writer's AI asked for that the app doesn't have (plan ai-wishes-and-test-stories,
/// ADR-0029): a look id no definition holds, a transition or colour word the format doesn't
/// know, an action, a stage effect without a kind. Counted on the device so the family (and the
/// developer they show the list to) can see which options would be worth adding.
///
/// Privacy (ADR-0029): a wish keeps its [AiWish.word] only when [wishOf] lets it through:
/// shaped like an id and none of the words of the story's or the family's texts. Never a story
/// text, a prompt, a name or an image.
library;

/// The kind of thing the AI asked for. Open like `SystemMark` (ADR-0026): a kind this app
/// version doesn't know, read from storage, is kept and shown by its word.
extension type const AiWishKind(String name) {
  static const weather = AiWishKind('weather');
  static const time = AiWishKind('time');
  static const mood = AiWishKind('mood');
  static const season = AiWishKind('season');
  static const variant = AiWishKind('variant');
  static const colour = AiWishKind('colour');
  static const wash = AiWishKind('wash');
  static const particles = AiWishKind('particles');
  static const transition = AiWishKind('transition');
  static const action = AiWishKind('action');
  static const effect = AiWishKind('effect');

  /// A word after an effect id the effect doesn't read (plan effects-round-2: kept in the
  /// step's `more` setting).
  static const effectTail = AiWishKind('effectTail');
  static const storyMood = AiWishKind('storyMood');
  static const storyLook = AiWishKind('storyLook');

  /// The kinds this app version names, in this order.
  static const known = [
    weather,
    time,
    mood,
    season,
    variant,
    colour,
    wash,
    particles,
    transition,
    action,
    effect,
    effectTail,
    storyMood,
    storyLook,
  ];

  /// Whether this app version names the kind.
  bool get isKnown => known.contains(this);
}

/// One thing the AI asked for: its [kind] and, where safe, its [word]. A null [word] means
/// "asked for, but not recorded by name" (the privacy filter, or a free text such as an
/// effect's description).
final class AiWish {
  const AiWish(this.kind, this.word);

  final AiWishKind kind;
  final String? word;

  @override
  bool operator ==(Object other) =>
      other is AiWish && other.kind == kind && other.word == word;

  @override
  int get hashCode => Object.hash(kind, word);

  @override
  String toString() => 'AiWish(${kind.name}, ${word ?? '-'})';
}

final _idShape = RegExp(r'^[a-z][A-Za-z0-9]{0,31}(\.[a-z][A-Za-z0-9]{0,31})?$');

final _hump = RegExp(r'(?<=[a-z0-9])(?=[A-Z])');

/// The privacy filter (ADR-0029): [word] is kept by name only when it is shaped like an id
/// (`^[a-z][A-Za-z0-9]{0,31}(\.[a-z][A-Za-z0-9]{0,31})?$`) and, compared case-insensitively,
/// neither it nor any of its dot-separated parts nor any camel-case word of them (`lenaNight`:
/// `lena`, `night`; the writer joins "Lena night" that way) is one of [blocked] (every word of
/// the story's and the family's texts, from [wordsOf]); otherwise the wish keeps only its kind.
/// A compound with a common story word loses its name too: privacy first.
AiWish wishOf(AiWishKind kind, String? word, {required Set<String> blocked}) {
  if (word == null || !_idShape.hasMatch(word)) return AiWish(kind, null);
  final parts = word.split('.');
  final pieces = [
    word.toLowerCase(),
    for (final part in parts) ...[
      part.toLowerCase(),
      for (final piece in part.split(_hump)) piece.toLowerCase(),
    ],
  ];
  if (pieces.any(blocked.contains)) return AiWish(kind, null);
  return AiWish(kind, word);
}

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// The words of [texts], lower-cased, split on everything that isn't a letter or a digit
/// (Unicode letters count: "Kätzchen" stays one word).
Set<String> wordsOf(Iterable<String> texts) => {
      for (final text in texts)
        for (final w in text.toLowerCase().split(_notWord))
          if (w.isNotEmpty) w,
    };

/// One row of the list: [kind], [word] (null: without a name) and in how many story writes it
/// was asked for ([count]).
final class AiWishCount {
  const AiWishCount(this.kind, this.word, this.count);

  final AiWishKind kind;
  final String? word;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is AiWishCount &&
      other.kind == kind &&
      other.word == word &&
      other.count == count;

  @override
  int get hashCode => Object.hash(kind, word, count);

  @override
  String toString() => 'AiWishCount(${kind.name}, ${word ?? '-'}, $count)';
}

/// The list on this device: its [rows] (by count, the highest first, then kind, then word,
/// the named before the unnamed) and the day the counting started ([since], UTC, date only;
/// null when nothing was counted).
final class AiWishes {
  AiWishes(Iterable<AiWishCount> rows, {this.since})
      : rows = List.unmodifiable(rows.toList()..sort(_byCount));

  static final empty = AiWishes(const []);

  final List<AiWishCount> rows;
  final DateTime? since;

  bool get isEmpty => rows.isEmpty;
}

int _byCount(AiWishCount a, AiWishCount b) {
  final count = b.count.compareTo(a.count);
  if (count != 0) return count;
  final kind = a.kind.name.compareTo(b.kind.name);
  if (kind != 0) return kind;
  if (a.word == b.word) return 0;
  if (a.word == null) return 1;
  if (b.word == null) return -1;
  return a.word!.compareTo(b.word!);
}

/// Where the wishes are counted (port; `PreferencesAiWishLog` on the device). The writer's one
/// write path (`WriteStory`) records each story write's wishes.
abstract interface class AiWishLog {
  /// Counts each distinct wish of one story write once. Never throws.
  Future<void> record(Iterable<AiWish> asked);

  /// The list as counted so far; empty when nothing was counted or the store can't be read.
  Future<AiWishes> read();

  /// Forgets every count.
  Future<void> clear();

  /// Records nothing (the default where no store is wired).
  static const AiWishLog none = _NoWishLog();
}

final class _NoWishLog implements AiWishLog {
  const _NoWishLog();

  @override
  Future<void> record(Iterable<AiWish> asked) async {}

  @override
  Future<AiWishes> read() async => AiWishes.empty;

  @override
  Future<void> clear() async {}
}
