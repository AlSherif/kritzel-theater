// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show StoryMood;
import 'tone_looks.dart';

/// The kinds of craft card this version knows. A card's kind is an open string (ADR-0026): a
/// card file may hold kinds a later version adds (`spice`, `exemplar`, `fact`); the deck keeps
/// them and deals none of them. A story is dealt a [tone], a [genre] and an [idea] ([known]);
/// the playwright's prompts read the [core], the [audience], [language] and [step] cards
/// ([prompt]; plan writer-pipeline).
abstract final class CardKinds {
  /// How the story feels (funny, calm …); sets the story's mood and the looks it starts from.
  static const tone = 'tone';

  /// What kind of story it is (fairy tale, rhymes …).
  static const genre = 'genre';

  /// A prepared story idea ("a lost thing is found"), mostly for a family without a prompt.
  /// A story's brief stores its id as `seed`.
  static const idea = 'idea';

  /// The kinds a story is dealt, in the card file's order.
  static const known = [tone, genre, idea];

  /// The craft every play is written by.
  static const core = 'core';

  /// Who the play is for; the card's id is the audience's id.
  static const audience = 'audience';

  /// How to write in a language; the card's id is the language code.
  static const language = 'language';

  /// A step's prompt ([StepIds]).
  static const step = 'step';

  /// The kinds the playwright's prompts read: such a card needs its text and no label.
  static const prompt = [core, audience, language, step];
}

/// The ids of the step cards the playwright's prompts read.
abstract final class StepIds {
  /// The plan's labels.
  static const plan = 'plan';

  /// The play's shape; holds `{language}` and `{length}`.
  static const play = 'play';

  /// The plan and the play in one answer; holds `{plan}` and `{play}`.
  static const planAndPlay = 'planAndPlay';

  /// The cold edit.
  static const edit = 'edit';

  /// A length's sentence: `length` and the length's id with a capital (`lengthShort`).
  static String length(String id) =>
      id.isEmpty ? 'length' : 'length${id[0].toUpperCase()}${id.substring(1)}';
}

/// One craft card (ADR-0038, decision 2): a piece of the writer's craft a story is dealt. Its
/// [kind] and its stable [id] (stored in a story's brief), the [labels] the family sees by
/// language, and the [text] the writer is sent (English, like every model instruction; a label
/// is more than a word, owner 2026-12-19). The request says `<what>: <English label>. <text>`,
/// as the story modifiers spike measured it. A tone card also carries the story [mood] it sets
/// and the [looks] it starts from. A tone or a genre may say more to one audience
/// ([textByAudience]), say something else to one ([insteadFor]) and name device notes
/// ([devices]); what a writer of an audience reads of it is the deck's
/// (`CraftDeck.textFor`). [extras] holds every key of the card file this version doesn't
/// read, unchanged (ADR-0026).
final class CraftCard {
  CraftCard({
    required this.kind,
    required this.id,
    Map<String, String> labels = const {},
    this.text = '',
    this.mood,
    this.looks,
    Map<String, String> textByAudience = const {},
    Map<String, String> insteadFor = const {},
    List<String> devices = const [],
    Map<String, Object?> extras = const {},
  })  : labels = Map.unmodifiable(labels),
        textByAudience = Map.unmodifiable(textByAudience),
        insteadFor = Map.unmodifiable(insteadFor),
        devices = List.unmodifiable(devices),
        extras = Map.unmodifiable(extras);

  final String kind;
  final String id;

  /// The labels by language code (`en`, `de`). Unmodifiable.
  final Map<String, String> labels;

  /// The instruction the writer is sent; empty for a card of a kind this version doesn't know
  /// that carries none.
  final String text;

  /// The story mood a tone sets (the spike's fixed table, review C6); null for other cards and
  /// for a mood this version doesn't know (then the writer picks the mood).
  final StoryMood? mood;

  /// The looks a tone starts from; null for other cards.
  final ToneLooks? looks;

  /// What the card says to one audience on top of its [text], by audience id (`byAudience` in
  /// the card file): the common text stays and this follows it. Unmodifiable.
  final Map<String, String> textByAudience;

  /// What the card says to one audience in place of its [text], by audience id: that writer
  /// reads neither the common text nor the device notes (the little ones' `sarcastic` has no
  /// irony in it; plan new-cards, Decision 16). Unmodifiable.
  final Map<String, String> insteadFor;

  /// The ids of the device notes the card carries, in their order (ADR-0038, P7: our own
  /// words on a device, nothing quoted). Unmodifiable.
  final List<String> devices;

  /// What this version doesn't read of the card. Unmodifiable.
  final Map<String, Object?> extras;

  /// The label in [language]; the English one for a language the card has no label in, the id
  /// for a card without labels.
  String label(String language) => labels[language] ?? labels['en'] ?? id;
}
