// SPDX-License-Identifier: AGPL-3.0-or-later

/// The places of the texts the AI scan's requests send (plan language-check, Decision 9): the
/// gateway's word check names them, the screens offer their fix. One file, used by the adapter,
/// the fixes and the labelling guard test.
abstract final class ScanTextKind {
  /// The family's hint sent with a picture (the one-tap prompt; plan one-tap-story); no ref.
  static const hint = 'hint';

  /// A figure's name or what it is; ref: the actor's place in a per-drawing request (`0`
  /// first), none for a request about one figure.
  static const figureName = 'figureName';
}

/// Where the word check found words: the place's kind and ref, and the words as written there.
typedef ScanFlaggedText = ({String kind, String? ref, List<String> words});
