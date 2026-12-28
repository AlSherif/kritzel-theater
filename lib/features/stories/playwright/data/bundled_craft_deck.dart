// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../domain/craft_deck.dart';
import 'craft_deck_codec.dart';

/// The shipped card file (ADR-0038, decision 2).
const craftDeckAsset = 'assets/stories/playwright/cards.json';

/// The folder of the shipped device notes (plan new-cards, Decision 11): one Markdown file per
/// note, named by its id.
const deviceNotesFolder = 'assets/stories/playwright/devices';

/// The file of the device note [id].
String deviceNoteAsset(String id) => '$deviceNotesFolder/$id.md';

const _deviceMark = 'Device:';

/// The note a device note's [file] holds: what follows its line "Device:" (above it stand the
/// note's title and after whom it is written, which no writer is sent: a name invites
/// imitation; plan new-cards, Decision 5). Null for a file without it.
String? deviceNoteOf(String file) {
  final at = file.indexOf(_deviceMark);
  if (at < 0) return null;
  final note = file.substring(at + _deviceMark.length).trim();
  return note.isEmpty ? null : note;
}

/// The shipped craft cards (read from [bundle], the app's by default) with the device notes
/// their cards name. A note that is missing or has no "Device:" line is reported in the deck's
/// notes and its card is dealt without it (ADR-0026); a guard test holds the shipped files
/// complete.
Future<CraftDeck> loadBundledCraftDeck([AssetBundle? bundle]) async {
  final from = bundle ?? rootBundle;
  final deck = decodeCraftDeck(await from.loadString(craftDeckAsset));
  return withDeviceNotesFrom(
      deck, (id) => from.loadString(deviceNoteAsset(id)));
}

/// [deck] with the device notes its cards name, each read by [read] (the note's file by id).
Future<CraftDeck> withDeviceNotesFrom(
    CraftDeck deck, Future<String> Function(String id) read) async {
  final notes = <String, String>{};
  final missing = <String>[];
  for (final id in deck.deviceIds) {
    String? note;
    try {
      note = deviceNoteOf(await read(id));
    } on Object {
      note = null;
    }
    if (note == null) {
      missing
          .add('device note "$id" is missing; its cards are dealt without it');
    } else {
      notes[id] = note;
    }
  }
  return deck.withDeviceNotes(notes, more: missing);
}
