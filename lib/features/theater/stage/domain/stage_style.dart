// SPDX-License-Identifier: AGPL-3.0-or-later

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
