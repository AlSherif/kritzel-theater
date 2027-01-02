// SPDX-License-Identifier: AGPL-3.0-or-later

/// Hard caps for a story (FIRST_DRAFT.md, Q8: small stories, cheap to generate, easy to watch) and
/// for its steps. `validateScript` checks them. Values other than the Q8 caps are initial and may
/// be tuned.
abstract final class ScriptLimits {
  static const int minScenes = 1;

  /// Up to six scenes (Q8 changed by the owner on 2026-12-10: a wide stage set plays one scene
  /// per screen). A limit, not a format change.
  static const int maxScenes = 6;

  /// Up to six characters (owner, 2026-12-18, decision 4 after the story spike; was 4). A limit,
  /// not a format change: the format holds any number.
  static const int maxCharacters = 6;

  /// Target length range of `estimateLength`: longer blocks, shorter only warns. The most is
  /// what a full-length play takes when staged (plan writer-pipeline, the owner 2026-12-27; it
  /// was 90 seconds): a short story is asked at 60 to 90 seconds and may run over a little
  /// without being thrown away.
  static const Duration minLength = Duration(seconds: 30);
  static const Duration maxLength = Duration(seconds: 200);

  /// The most a stage set's play-through takes (the theater's "Play through" and "try on
  /// stage"): a look at the set, not a story, so it keeps the 90 seconds [maxLength] had
  /// before the full-length play.
  static const Duration maxPlayThroughLength = Duration(seconds: 90);

  /// Speaking rate at voice speed 1.0, used by the length estimate.
  static const int wordsPerMinute = 150;

  /// Range of voice pitch and speed multipliers.
  static const double minVoice = 0.5;
  static const double maxVoice = 2.0;

  /// Longest step or scene transition.
  static const Duration maxStepDuration = Duration(seconds: 10);

  /// Range of `ScaleStep.factor` and `Placement.scale` (the stage set's range, ADR-0022).
  static const double minScale = 0.1;
  static const double maxScale = 3.0;

  /// Default strength of a stage or figure effect (0..1).
  static const double defaultEffectStrength = 0.6;

  /// Longest lasting stage effect with a duration (a sparkle's burst: [maxStepDuration]).
  static const Duration maxEffectDuration = Duration(seconds: 60);

  /// The highest arc of a move, as a share of the stage height (format v6).
  static const double maxArc = 0.5;

  /// Stored text limits, in Unicode code points (decision 8 after the story spike): a role's
  /// name (and a story's title), a line, a scene's stage wish. A safe margin above what the
  /// writer is asked for, so nothing the AI writes is cut.
  static const int maxNameLength = 1000;
  static const int maxLineLength = 2000;
  static const int maxStageWishLength = 2000;

  /// Upper bounds of `BounceStep.times` and `SpinStep.turns` (lower bound 1).
  static const int maxBounces = 5;
  static const int maxTurns = 3;

  /// Most items on one canvas, and the range of an item's scale.
  static const int maxBackdropItems = 12;
  static const double minItemScale = 0.25;
  static const double maxItemScale = 4.0;

  /// Most lighting steps (look, glow, focus, light, particles, wash and their ends) in one
  /// scene, its travel's included (format v5).
  static const int maxLightingSteps = 24;

  /// Most toolkit uses (washes and custom particles) in one scene (the looks spike).
  static const int maxToolkitUses = 2;

  /// Most variants one scene asks for (one per renderer).
  static const int maxSceneVariants = 12;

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
  static const Duration pan = Duration(seconds: 2);
  static const Duration transform = Duration(milliseconds: 1200);

  /// A sparkle's own burst.
  static const Duration sparkle = Duration(milliseconds: 2400);

  /// Thunder's flashes and shake (format v5).
  static const Duration thunder = Duration(milliseconds: 1000);

  /// A shadow passing across the stage (plan shadows).
  static const Duration shadowPassing = Duration(milliseconds: 2500);

  /// Fire's bursts, a cloud of dust, flung sparks and an impact (plan effect-looks).
  static const Duration fireBreath = Duration(milliseconds: 1400);
  static const Duration fireBurst = Duration(milliseconds: 1200);
  static const Duration dust = Duration(milliseconds: 1000);
  static const Duration sparks = Duration(milliseconds: 1000);
  static const Duration impact = Duration(milliseconds: 800);

  /// A material that bursts, and one soft lot that comes and goes (plan effect-forms).
  static const Duration materialBurst = Duration(milliseconds: 1200);
  static const Duration materialOnce = Duration(seconds: 1);

  /// How long a lasting stage effect takes to fade in (its step's length).
  static const Duration effectFade = Duration(seconds: 1);

  /// The own lengths of the figure effects the script knows (format v6; the effects of format
  /// v5 and the float), by effect id; another figure effect takes [effectFade].
  static const Map<String, Duration> figureEffects = {
    'figure:bow': Duration(milliseconds: 1300),
    'figure:stretch': Duration(milliseconds: 1100),
    'figure:squash': Duration(milliseconds: 1500),
    'figure:tilt': Duration(milliseconds: 600),
    'figure:shake': Duration(milliseconds: 800),
    'figure:wobble': Duration(milliseconds: 1300),
    'figure:hop': Duration(milliseconds: 750),
    'figure:fall-over': Duration(milliseconds: 900),
    'figure:grow': Duration(milliseconds: 800),
    'figure:shrink': Duration(milliseconds: 800),
    'figure:rest': Duration(milliseconds: 400),
    'figure:float': Duration(milliseconds: 1600),
    'figure:float:away': Duration(milliseconds: 2000),
  };

  /// Default scroll time per tile repeat of a travel.
  static const Duration travelPerScreen = Duration(seconds: 3);
}
