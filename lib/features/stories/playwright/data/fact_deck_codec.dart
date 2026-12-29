// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/fact_card.dart';

// The fact file's codec (plan fact-cards; ADR-0038, ADR-0026): the envelope
// `{"format": "kritzel-theater.story-facts", "version": 1, "subjects": {...}, "facts": [...]}`,
// described by `schema/story-facts.v1.schema.json`. The app reads what the deal needs: a
// fact's id, subjects, texts, audiences, fits and hook, and the synonym table; the sources,
// the check date and the groups are for the people who keep the list (the guard test and the
// record `docs/evaluations/fact-cards.md` read them). Reading follows ADR-0026: an unknown
// key is reported in a note; a subject a fact names that the table doesn't hold is reported
// and never matches; a file of a newer version is read as far as it is understood and
// reported. A broken file (not JSON, another format, no version, no subject table, no fact
// list, a fact without an id, a subject or both texts, a wrong type, a fact defined twice) is
// refused whole with a [FactDeckFormatException]: these are told to children as true, and
// half a list is not the list that was checked.

/// The envelope's format name.
const factDeckFormat = 'kritzel-theater.story-facts';

/// The version this reader understands and the shipped file declares.
const factDeckVersion = 1;

/// A fact file that can't be read, with the [reason].
final class FactDeckFormatException implements Exception {
  const FactDeckFormatException(this.reason);

  final String reason;

  @override
  String toString() => 'FactDeckFormatException: $reason';
}

const _fileKeys = {
  'format',
  'version',
  'description',
  'groups',
  'subjects',
  'facts',
};
const _factKeys = {
  'id',
  'group',
  'audiences',
  'subjects',
  'fits',
  'hook',
  'text',
  'sources',
  'checked',
};
const _subjectKeys = {'en', 'de', 'tags'};

/// Reads the fact file with the contents [text]. Throws a [FactDeckFormatException] for a
/// broken file; what the reader met and didn't know is in the deck's notes.
FactDeck decodeFactDeck(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    throw FactDeckFormatException('not JSON (${e.message})');
  }
  if (decoded is! Map<String, Object?> || decoded['format'] != factDeckFormat) {
    throw const FactDeckFormatException('not a fact file');
  }
  final version = decoded['version'];
  if (version is! int || version < 1) {
    throw const FactDeckFormatException('no version');
  }
  final notes = <String>[];
  if (version > factDeckVersion) {
    notes.add('version $version is newer than $factDeckVersion; read as far '
        'as understood');
  }
  for (final key in decoded.keys) {
    if (!_fileKeys.contains(key)) notes.add('unknown key "$key"');
  }
  final rawSubjects = decoded['subjects'];
  if (rawSubjects is! Map<String, Object?>) {
    throw const FactDeckFormatException('no subject table');
  }
  final subjects = <String, FactSubject>{
    for (final MapEntry(:key, :value) in rawSubjects.entries)
      key: _subject(key, value, notes),
  };
  final rawFacts = decoded['facts'];
  if (rawFacts is! List) throw const FactDeckFormatException('no fact list');
  final facts = <FactCard>[];
  final ids = <String>{};
  for (final (index, entry) in rawFacts.indexed) {
    final fact = _fact(entry, index, notes);
    if (!ids.add(fact.id)) {
      throw FactDeckFormatException('fact "${fact.id}" is defined twice');
    }
    for (final subject in fact.subjects) {
      if (!subjects.containsKey(subject)) {
        notes.add('fact "${fact.id}": unknown subject "$subject"');
      }
    }
    facts.add(fact);
  }
  return FactDeck(facts, subjects: subjects, version: version, notes: notes);
}

List<String> _strings(Object? value, Never Function(String) broken, String key,
    {bool required = false}) {
  switch (value) {
    case null when !required:
      return const [];
    case final List<Object?> list when list.every((e) => e is String):
      return list.cast<String>();
    default:
      broken('"$key" is no list of texts');
  }
}

FactSubject _subject(String id, Object? entry, List<String> notes) {
  Never broken(String reason) =>
      throw FactDeckFormatException('subject "$id": $reason');
  if (entry is! Map<String, Object?>) broken('not an object');
  final words = <String, List<String>>{};
  for (final MapEntry(:key, :value) in entry.entries) {
    if (key == 'tags') continue;
    // Another language's words are kept: a later version's stories may be in it.
    if (value is List<Object?> && value.every((e) => e is String)) {
      words[key] = value.cast<String>();
    } else if (_subjectKeys.contains(key)) {
      broken('"$key" is no list of words');
    } else {
      notes.add('subject "$id": unknown key "$key"');
    }
  }
  return FactSubject(id,
      words: words, tags: _strings(entry['tags'], broken, 'tags'));
}

FactCard _fact(Object? entry, int index, List<String> notes) {
  var name = 'fact ${index + 1}';
  Never broken(String reason) =>
      throw FactDeckFormatException('$name: $reason');
  if (entry is! Map<String, Object?>) broken('not an object');
  final id = entry['id'];
  if (id is! String || id.isEmpty) broken('no id');
  name = 'fact "$id"';
  for (final key in entry.keys) {
    if (!_factKeys.contains(key)) notes.add('$name: unknown key "$key"');
  }
  final subjects = _strings(entry['subjects'], broken, 'subjects');
  if (subjects.isEmpty) broken('no subject');
  final text = entry['text'];
  if (text is! Map<String, Object?> ||
      text.values.any((t) => t is! String || t.trim().isEmpty)) {
    broken('"text" is no text by language');
  }
  final texts = text.cast<String, String>();
  for (final language in ['de', 'en']) {
    if (!texts.containsKey(language)) broken('no text in "$language"');
  }
  final hook = entry['hook'];
  if (hook != null && hook is! String) broken('"hook" is no text');
  final audiences = entry['audiences'];
  return FactCard(
    id: id,
    subjects: subjects,
    texts: texts,
    audiences: audiences == null
        ? const ['child', 'teen', 'adult']
        : _strings(audiences, broken, 'audiences'),
    fits: _strings(entry['fits'], broken, 'fits'),
    // One line: it stands in a list the playwright reads.
    hook: (hook as String?)?.replaceAll(RegExp(r'\s+'), ' ').trim(),
  );
}
