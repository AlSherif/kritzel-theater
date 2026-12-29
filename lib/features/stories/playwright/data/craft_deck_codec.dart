// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../../script/script.dart' show LookId, StoryMood;
import '../domain/craft_card.dart';
import '../domain/craft_deck.dart';
import '../domain/tone_looks.dart';

// The card file's codec (ADR-0038, decision 2; ADR-0026, ADR-0028): the envelope
// `{"format": "kritzel-theater.story-craft", "version": 3, "cards": [...]}`, described by
// `schema/story-craft.v3.schema.json` (version 1, `story-craft.v1.schema.json`, had no cards for
// the playwright's prompts; version 2, `…v2…`, no text per audience and no device notes; both
// are read as before). Reading follows ADR-0026: an unknown key is kept (the
// file's in the deck's extras, a card's in the card's) and reported in a note; a card of a kind
// this version doesn't know is kept with all it carries and reported; a file of a newer
// version is read as far as it is understood and reported. A broken file (not JSON, another
// format, no version, no card list, a card without a kind or an id, a tone, genre or idea
// without both labels or its text, a core, audience, language or step card without its text, a
// wrong type, a text for an audience that is no text, a device that is no id, a card defined
// twice) is refused whole with a
// [CraftDeckFormatException]: the cards are the writer's instructions, and a story written
// from half of them would be another story.

/// The envelope's format name.
const craftDeckFormat = 'kritzel-theater.story-craft';

/// The version this reader understands and the shipped file declares.
const craftDeckVersion = 3;

/// A card file that can't be read, with the [reason].
final class CraftDeckFormatException implements Exception {
  const CraftDeckFormatException(this.reason);

  final String reason;

  @override
  String toString() => 'CraftDeckFormatException: $reason';
}

const _fileKeys = {'format', 'version', 'description', 'cards'};
const _cardKeys = {
  'kind',
  'id',
  'labels',
  'text',
  'mood',
  'looks',
  'byAudience',
  'insteadFor',
  'devices',
};
const _lookKeys = {'mood', 'weather', 'time', 'note', 'variants'};
final _id = RegExp(r'^[a-z][A-Za-z0-9]{0,47}$');

/// Reads the card file with the contents [text]. Throws a [CraftDeckFormatException] for a
/// broken file; what the reader met and didn't know is in the deck's notes.
CraftDeck decodeCraftDeck(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    throw CraftDeckFormatException('not JSON (${e.message})');
  }
  if (decoded is! Map<String, Object?> ||
      decoded['format'] != craftDeckFormat) {
    throw const CraftDeckFormatException('not a card file');
  }
  final version = decoded['version'];
  if (version is! int || version < 1) {
    throw const CraftDeckFormatException('no version');
  }
  final notes = <String>[];
  if (version > craftDeckVersion) {
    notes.add('version $version is newer than $craftDeckVersion; read as far '
        'as understood');
  }
  final raw = decoded['cards'];
  if (raw is! List) throw const CraftDeckFormatException('no card list');
  final extras = <String, Object?>{
    for (final MapEntry(:key, :value) in decoded.entries)
      if (!_fileKeys.contains(key)) key: value,
  };
  for (final key in extras.keys) {
    notes.add('unknown key "$key", kept');
  }
  final cards = <CraftCard>[];
  final seen = <(String, String)>{};
  for (final (i, entry) in raw.indexed) {
    final card = _card(entry, i, notes);
    if (!seen.add((card.kind, card.id))) {
      throw CraftDeckFormatException(
          '${card.kind} ${card.id} is defined twice');
    }
    cards.add(card);
  }
  return CraftDeck(cards, version: version, notes: notes, extras: extras);
}

CraftCard _card(Object? entry, int index, List<String> notes) {
  Never broken(String why) =>
      throw CraftDeckFormatException('card $index is broken: $why');
  if (entry is! Map<String, Object?>) broken('not an object');
  final kind = entry['kind'];
  final id = entry['id'];
  if (kind is! String || kind.isEmpty) broken('no kind');
  if (id is! String || !_id.hasMatch(id)) broken('no id');
  final name = '$kind $id';
  final known = CardKinds.known.contains(kind);
  final prompt = CardKinds.prompt.contains(kind);
  if (!known && !prompt) notes.add('$name: unknown kind, kept and not dealt');
  final extras = <String, Object?>{
    for (final MapEntry(:key, :value) in entry.entries)
      if (!_cardKeys.contains(key)) key: value,
  };
  for (final key in extras.keys) {
    notes.add('$name: unknown key "$key", kept');
  }

  final labels = <String, String>{};
  switch (entry['labels']) {
    case null when !known:
      break;
    case final Map<String, Object?> map:
      for (final MapEntry(:key, :value) in map.entries) {
        if (value is! String) broken('the label "$key" is no text');
        labels[key] = value;
      }
    default:
      broken('no labels');
  }
  final text = switch (entry['text']) {
    final String t => t,
    null when !known => '',
    _ => broken('no text'),
  };
  if (known) {
    for (final language in const ['en', 'de']) {
      if ((labels[language] ?? '').trim().isEmpty) {
        broken('no label in "$language"');
      }
    }
  }
  if ((known || prompt) && text.trim().isEmpty) broken('no text');

  StoryMood? mood;
  switch (entry['mood']) {
    case null:
      break;
    case final String word:
      mood = StoryMood.values.where((m) => m.name == word).firstOrNull;
      if (mood == null) {
        // An open word (ADR-0026): kept, and the writer picks the mood.
        extras['mood'] = word;
        notes.add('$name: unknown mood "$word", kept');
      }
    default:
      broken('the mood is no text');
  }
  ToneLooks? looks;
  switch (entry['looks']) {
    case null:
      break;
    case final Map<String, Object?> map:
      looks = _looks(map, broken);
      final unknown = {
        for (final MapEntry(:key, :value) in map.entries)
          if (!_lookKeys.contains(key)) key: value,
      };
      if (unknown.isNotEmpty) {
        extras['looks'] = unknown;
        for (final key in unknown.keys) {
          notes.add('$name: unknown key "looks.$key", kept');
        }
      }
    default:
      broken('the looks are no object');
  }
  Map<String, String> texts(String key) {
    final out = <String, String>{};
    switch (entry[key]) {
      case null:
        break;
      case final Map<String, Object?> map:
        for (final MapEntry(key: audience, :value) in map.entries) {
          if (value is! String || value.trim().isEmpty) {
            broken('"$key" for "$audience" is no text');
          }
          out[audience] = value;
        }
      default:
        broken('"$key" is no object');
    }
    return out;
  }

  final devices = <String>[];
  switch (entry['devices']) {
    case null:
      break;
    case final List<Object?> list:
      for (final device in list) {
        if (device is! String || !_id.hasMatch(device)) {
          broken('a device is no id');
        }
        if (!devices.contains(device)) devices.add(device);
      }
    default:
      broken('the devices are no list');
  }
  return CraftCard(
      kind: kind,
      id: id,
      labels: labels,
      text: text,
      mood: mood,
      looks: looks,
      textByAudience: texts('byAudience'),
      insteadFor: texts('insteadFor'),
      devices: devices,
      extras: extras);
}

ToneLooks _looks(Map<String, Object?> map, Never Function(String) broken) {
  LookId look(String key, {LookId? or}) {
    final value = map[key];
    if (value == null && or != null) return or;
    if (value is! String || !LookId.isWellFormed(value)) {
      broken('the looks\' $key is no look id');
    }
    return LookId(value);
  }

  final note = map['note'];
  if (note is! String?) broken('the looks\' note is no text');
  final variants = map['variants'] ?? const <Object?>[];
  if (variants is! List) broken('the looks\' variants are no list');
  return ToneLooks(
    mood: look('mood'),
    weather: look('weather'),
    time: look('time', or: const LookId('day')),
    note: note,
    variants: List.unmodifiable([
      for (final v in variants)
        if (v is String && LookId.isWellFormed(v))
          LookId(v)
        else
          broken('a variant of the looks is no look id'),
    ]),
  );
}

/// [deck] as a card file's JSON: what [decodeCraftDeck] read, with every kept key written back
/// (ADR-0026).
Map<String, Object?> encodeCraftDeck(CraftDeck deck) => {
      'format': craftDeckFormat,
      'version': deck.version,
      ...deck.extras,
      'cards': [for (final card in deck.cards) _encodeCard(card)],
    };

Map<String, Object?> _encodeCard(CraftCard card) {
  final extras = {...card.extras};
  final lookExtras = extras.remove('looks');
  final looks = card.looks;
  return {
    'kind': card.kind,
    'id': card.id,
    if (card.labels.isNotEmpty) 'labels': card.labels,
    if (card.text.isNotEmpty) 'text': card.text,
    if (card.mood case final mood?) 'mood': mood.name,
    if (looks != null)
      'looks': {
        'mood': looks.mood.id,
        'weather': looks.weather.id,
        'time': looks.time.id,
        if (looks.note case final note?) 'note': note,
        'variants': [for (final v in looks.variants) v.id],
        if (lookExtras case final Map<String, Object?> more) ...more,
      },
    if (card.devices.isNotEmpty) 'devices': card.devices,
    if (card.textByAudience.isNotEmpty) 'byAudience': card.textByAudience,
    if (card.insteadFor.isNotEmpty) 'insteadFor': card.insteadFor,
    ...extras,
  };
}
