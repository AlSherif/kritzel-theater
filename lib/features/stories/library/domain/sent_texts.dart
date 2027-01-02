// SPDX-License-Identifier: AGPL-3.0-or-later

/// The places of the texts the writer and the translator send (plan language-check, Decision 9):
/// each text a request carries that is not the app's fixed instruction is labelled with one of
/// these kinds and a ref, so the gateway's word check can say where a word was found and the
/// screens can offer that place's fix. One file, used by the adapters, the fixes and the
/// labelling guard test.
abstract final class SentTextKind {
  /// The family's idea (the prompt); no ref.
  static const prompt = 'prompt';

  /// One of the family's own lines (its speaker and text); ref: its place in the brief, `0` first.
  static const ownLine = 'ownLine';

  /// A library figure's facts (its name, what it is, its description and tags, its drawing's
  /// title); ref: the figure's id.
  static const figureName = 'figureName';

  /// A stage set's title; ref: the stage set's id.
  static const stageSetName = 'stageSetName';

  /// A stage set's setting, tags and placed figures' names, descriptions and tags; ref: the
  /// stage set's id.
  static const stageSetDescription = 'stageSetDescription';

  /// A text of a stored story (a role's name, a line, a stage wish); ref: its id as `storyTexts`
  /// names it (`n0`, `s1.t3`, `s0.w`, …).
  static const storyLine = 'storyLine';

  /// The title, a line or a piece of stage business of the play a new story is staged from
  /// (plan writer-pipeline); ref: the line's number (`L3`), none otherwise. The play is the
  /// AI's own text and passed the word check when it came back, so a word found here is rare
  /// and has no place the family could fix; a stored story's lines go out as [storyLine].
  static const playLine = 'playLine';

  /// A stored story's title; no ref.
  static const storyTitle = 'storyTitle';

  /// A change the family asked for in a change round; ref: the scene's id, none for the whole
  /// story.
  static const changeRequest = 'changeRequest';
}

/// A text a request carries, with its place ([SentTextKind] and the ref).
typedef SentText = ({String kind, String? ref, String text});

/// Where the word check found words (plan language-check): the place's kind and ref, and the
/// words as they are written there.
typedef FlaggedText = ({String kind, String? ref, List<String> words});
