// SPDX-License-Identifier: AGPL-3.0-or-later

/// The audiences a fact card knows (plan story-audiences); a story for another one is dealt
/// the child's facts, as the gateway writes under the child's rules for an id it doesn't know.
const _knownAudiences = {'little', 'child', 'teen', 'adult'};

/// The audiences a fact without its own list suits: every one from `child` up.
const _fromChildUp = ['child', 'teen', 'adult'];

/// A checked true fact the playwright may be given (plan fact-cards; ADR-0038): its [id] (a
/// story's commission records it), the [subjects] it fits (ids of the deck's synonym table),
/// its text by language, the [audiences] it suits, the tones and genres it suits best
/// ([fits]: card ids, a preference, never a filter) and a [hook]: one English line on how a
/// play could use it, a suggestion for the playwright, not a fact and never shown or spoken.
/// The sources and the check date stay in the file and its record
/// (`docs/evaluations/fact-cards.md`).
final class FactCard {
  FactCard({
    required this.id,
    required List<String> subjects,
    required Map<String, String> texts,
    List<String> audiences = _fromChildUp,
    List<String> fits = const [],
    this.hook,
  })  : subjects = List.unmodifiable(subjects),
        texts = Map.unmodifiable(texts),
        audiences = List.unmodifiable(audiences),
        fits = List.unmodifiable(fits);

  final String id;
  final List<String> subjects;

  /// The fact by language code (`de`, `en`). Unmodifiable.
  final Map<String, String> texts;

  /// Open ids: one this version doesn't know is kept and suits no audience it knows.
  final List<String> audiences;

  /// Open ids: one the deck of craft cards doesn't hold is kept and never preferred.
  final List<String> fits;
  final String? hook;

  /// The fact in [language]; the English text for a language it has none in.
  String text(String language) => texts[language] ?? texts['en'] ?? '';

  /// Whether a story for [audience] may be dealt this fact; an audience this version doesn't
  /// know reads as `child`.
  bool suits(String audience) => audiences
      .contains(_knownAudiences.contains(audience) ? audience : 'child');
}

/// One subject of the synonym table: what it is called, by language code (whole words and
/// their other forms: "octopus", "octopuses", "Tintenfisch"), and the [tags] that mean it
/// (`kind:cat`).
final class FactSubject {
  FactSubject(this.id,
      {Map<String, List<String>> words = const {},
      List<String> tags = const []})
      : words = Map.unmodifiable({
          for (final MapEntry(:key, :value) in words.entries)
            key: List<String>.unmodifiable(value),
        }),
        tags = List.unmodifiable(tags);

  final String id;
  final Map<String, List<String>> words;
  final List<String> tags;
}

/// The fact cards the app holds, as the fact file lists them (plan fact-cards): the [facts]
/// in the file's order and the synonym table [subjects] by id. Unmodifiable. [notes] says
/// what the reader met and didn't know (ADR-0026): reported, never dropped silently.
final class FactDeck {
  FactDeck(List<FactCard> facts,
      {Map<String, FactSubject> subjects = const {},
      this.version = 1,
      List<String> notes = const []})
      : facts = List.unmodifiable(facts),
        subjects = Map.unmodifiable(subjects),
        notes = List.unmodifiable(notes);

  /// A deck without facts: no story is dealt one.
  static final empty = FactDeck(const []);

  final List<FactCard> facts;
  final Map<String, FactSubject> subjects;
  final int version;
  final List<String> notes;

  /// The fact with [id]; null for one this deck doesn't hold.
  FactCard? fact(String id) => facts.where((f) => f.id == id).firstOrNull;
}
