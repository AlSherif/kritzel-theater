// SPDX-License-Identifier: AGPL-3.0-or-later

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
}

/// Where the caption of a line is shown.
enum CaptionStyle {
  /// A band at the bottom of the stage (the narrator and off-stage speakers always use it).
  band,

  /// A speech bubble above the speaking figure, its tail pointing at the figure's head.
  bubble,
}
