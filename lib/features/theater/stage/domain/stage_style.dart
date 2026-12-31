// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show StoryStyle;

import '../../effects/effects_model.dart' show ShadeCue;

/// How the stage shows who is speaking while a line plays (an app setting, "Theater settings").
enum SpeakerCueStyle {
  /// No cue.
  none,

  /// A soft warm-gold halo along the speaker's outline, pulsing gently.
  glow,

  /// The speaker rocks gently about its feet.
  wiggle,

  /// Every other figure on stage dims.
  spotlight,

  /// The speaker's size pulses slightly, feet on the line.
  breathe,

  /// One small hop when the line starts.
  hop;

  /// Whether the cue moves the figure (shown as [glow] when the platform asks for reduced motion).
  bool get moves => this == wiggle || this == breathe || this == hop;

  /// The style actually shown: with [reduceMotion], a moving style becomes [glow].
  SpeakerCueStyle shown({required bool reduceMotion}) =>
      reduceMotion && moves ? glow : this;

  /// Whether the narrator gets the stage vignette with this style (glow and spotlight); the moving
  /// styles and [none] show nothing for the narrator (a moving backdrop looks wrong).
  bool get narratorVignette => this == glow || this == spotlight;

  /// How the line's cue darkens the stage (the lights' `ShadeCue`; plan lighting-part: the
  /// part `lighting` doesn't know the stage's cue styles): a role's spotlight or glow, any other
  /// role's cue as motion, the narrator's only with its vignette (null: no darkening).
  ShadeCue? shadeCue({required bool narrator}) => narrator
      ? (narratorVignette ? ShadeCue.narrator : null)
      : switch (this) {
          spotlight => ShadeCue.spotlight,
          glow => ShadeCue.glow,
          _ => ShadeCue.motion,
        };
}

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

/// How the stage draws its effects (plan script-author, Decision 14): as each story says
/// ([automatic], the story's `StoryStyle` the writer picked from the drawings), or always as
/// [paper] cut-outs or always in [crayon]. Read when a show starts; the story itself never
/// changes, so a shared story keeps its author's choice.
enum EffectsLook {
  automatic,
  paper,
  crayon;

  /// The style a story written in [story] plays in with this look.
  StoryStyle styleFor(StoryStyle story) => switch (this) {
        automatic => story,
        paper => StoryStyle.paper,
        crayon => StoryStyle.crayon,
      };
}

/// Whether the scene looks colour the stage (plan scene-looks, Decision 6): as each story says
/// ([automatic]: its weather, season and mood looks), or [off]: those play neutral (no tints,
/// fog, shimmer or glow scaling) while the rain, the snow, the clouds, the thunder and the time
/// of day with its strength stay. Read when a show starts.
enum WeatherLooks {
  automatic,
  off;

  /// Whether the looks colour the stage.
  bool get on => this == automatic;
}
