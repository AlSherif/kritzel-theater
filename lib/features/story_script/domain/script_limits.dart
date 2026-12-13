// SPDX-License-Identifier: AGPL-3.0-or-later

/// Hard caps for a story (FIRST_DRAFT.md, Q8: small stories, cheap to generate, easy to watch) and
/// for its steps. `validateScript` checks them. Values other than the Q8 caps are initial and may
/// be tuned.
abstract final class ScriptLimits {
  static const int minScenes = 1;

  /// Up to six scenes (Q8 changed by the owner on 2026-12-10: a wide stage set plays one scene
  /// per screen). A limit, not a format change.
  static const int maxScenes = 6;
  static const int maxCharacters = 4;

  /// Target length range of `estimateLength`: longer blocks, shorter only warns.
  static const Duration minLength = Duration(seconds: 30);
  static const Duration maxLength = Duration(seconds: 90);

  /// Speaking rate at voice speed 1.0, used by the length estimate.
  static const int wordsPerMinute = 150;

  /// Range of voice pitch and speed multipliers.
  static const double minVoice = 0.5;
  static const double maxVoice = 2.0;

  /// Longest step or scene transition.
  static const Duration maxStepDuration = Duration(seconds: 10);

  /// Range of `ScaleStep.factor`.
  static const double minScale = 0.5;
  static const double maxScale = 2.0;

  /// Upper bounds of `BounceStep.times` and `SpinStep.turns` (lower bound 1).
  static const int maxBounces = 5;
  static const int maxTurns = 3;

  /// Most items on one canvas, and the range of an item's scale.
  static const int maxBackdropItems = 12;
  static const double minItemScale = 0.25;
  static const double maxItemScale = 4.0;

  /// Upper bounds of a travel (screens lower bound 1).
  static const int maxTravelScreens = 8;
  static const Duration maxTravelDuration = Duration(seconds: 30);
}

/// Default durations of steps and transitions.
abstract final class TimingDefaults {
  static const Duration enter = Duration(milliseconds: 1500);
  static const Duration move = Duration(milliseconds: 1500);
  static const Duration exit = Duration(milliseconds: 1500);
  static const Duration bounce = Duration(milliseconds: 1000);
  static const Duration wiggle = Duration(milliseconds: 1000);
  static const Duration spin = Duration(milliseconds: 1000);
  static const Duration flip = Duration(milliseconds: 300);
  static const Duration scale = Duration(milliseconds: 500);
  static const Duration fade = Duration(seconds: 1);
  static const Duration curtain = Duration(seconds: 2);
  static const Duration pan = Duration(seconds: 2);

  /// Default scroll time per tile repeat of a travel.
  static const Duration travelPerScreen = Duration(seconds: 3);
}
