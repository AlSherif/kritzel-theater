// SPDX-License-Identifier: AGPL-3.0-or-later

/// Where the caption of a line is shown.
enum CaptionStyle {
  /// A band at the bottom of the stage (the narrator and off-stage speakers always use it).
  band,

  /// A speech bubble above the speaking figure, its tail pointing at the figure's head.
  bubble,
}

/// What lies behind a caption's text (plan design-settings-theater, Decisions 5 and 13): a
/// see-through plate or bubble ([soft], the default), a nearly opaque one ([solid]) or none
/// ([textOnly]: the letters carry an outline; it hides the least and is harder to read). One
/// value for subtitles and speech bubbles.
enum CaptionBackground {
  soft,
  solid,
  textOnly;

  /// The background actually shown: the device's high-contrast setting gives [solid] whatever
  /// is chosen.
  CaptionBackground shown({required bool highContrast}) =>
      highContrast ? solid : this;
}

/// The caption font a stored choice [stored] means (plan design-settings-theater, Decision 1):
/// the family name when it is one of the [bundled] reading fonts, else null, "As the look" (a
/// missing value, the word `look` and a font this version doesn't bundle).
String? captionFontOf(String? stored, Iterable<String> bundled) =>
    stored != null && bundled.contains(stored) ? stored : null;
