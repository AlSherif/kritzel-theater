// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show LookId, StoryMood;

/// The looks a tone starts from (plan writer-looks, Decision 3; the looks spike's "Defaults per
/// tone", `docs/evaluations/looks.md`): the [mood] look, the [weather] and [time] of day with a
/// [note] on where they change, and the effect [variants] the look picks. Ids of the theater's
/// definitions; where the writer starts, not limits ("the story is king", owner 2026-12-20).
/// A tone card carries them (`looks` in the card file).
final class ToneLooks {
  const ToneLooks(
      {required this.mood,
      required this.weather,
      this.time = const LookId('day'),
      this.note,
      this.variants = const []});

  final LookId mood;
  final LookId weather;
  final LookId time;
  final String? note;
  final List<LookId> variants;
}

/// The mood look of each story mood, for a story without a tone (the v4 → v5 migration's
/// pairs, `docs/evaluations/looks.md`, "Parameters for format v5").
const moodLooks = <StoryMood, LookId>{
  StoryMood.cheerful: LookId('cheerful'),
  StoryMood.exciting: LookId('exciting'),
  StoryMood.calm: LookId('calm'),
  StoryMood.spookyButKind: LookId('spooky'),
};
