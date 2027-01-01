// SPDX-License-Identifier: AGPL-3.0-or-later

part of 'theater_screen.dart';

/// A read-only view of the stage for tests (integration tests take screenshots of moments inside
/// a transition). [TheaterScreen.onProbe] hands it out once the stage has loaded; no production
/// code uses it.
@visibleForTesting
abstract interface class TheaterProbe {
  /// The index of the scene last begun; null before the first.
  int? get sceneIndex;

  /// Whether the show plays within the little ones' limits (the soft stage: gentle variants, a
  /// soft lightning), as its audience asks; true until the show's audience is known.
  bool get softStage;

  /// What the stage is busy with, and how far along it is (linear time, 0..1).
  StageActivity get activity;
  double get activityProgress;

  /// How far the cover of the opening, a scene change or the closing hides the stage, 0..1.
  double get transitionCovered;

  /// The line being spoken: its role (null = narrator) and the speaker cue style shown; null
  /// when no line plays.
  ({RoleId? role, SpeakerCueStyle style})? get speakerCue;

  /// The style the effects play in: the story's, or the stage setting "Effects look"'s.
  StoryStyle get effectsStyle;

  /// The scene look playing now (plan scene-looks): whether the stage has look definitions
  /// (false: it plays the empty catalog's neutral looks, review "Lighting & looks" F6), how
  /// dark the night is (0..1), whether the weather, season and mood tints play ("Weather looks"),
  /// the variants chosen per renderer, and whether the storm's thunder and a rainbow play (a
  /// bow of light or a drawn rainbow's raised glow; plan weather-renderers): whether it is a
  /// drawn one raised ([rainbowDrawn]), the bow's strength now ([rainbowStrength]: the variant's
  /// × the appearing and the fade, 0.6 of it for a bow by itself; a drawn one's glow factor),
  /// how many bows it draws ([rainbowBows]: 1 or 2; 0 for none or a drawn one) and the glints
  /// in the last frame ([rainbowGlints]).
  ({
    bool defined,
    double darkness,
    bool graded,
    Map<String, String> variants,
    bool thunder,
    bool rainbow,
    bool rainbowDrawn,
    double rainbowStrength,
    int rainbowBows,
    int rainbowGlints,
  }) get look;

  /// The weather's light now (plan weather-renderers): the rain, snow, hail and sparks alive
  /// (lit particles), the most the rain's fields keep alive at the detail level (`rainTarget`;
  /// drops and their splashes, so the drops alone stay a little under it), whether a fog part's veil plays, how dark a clouds effect or the
  /// weather's clouds turn the top of the sky (the grade's cloud band, 0..1; the rig's own band
  /// is in [rig]), lightning's flash on the stage (0..1), and the lightning's bolt on the stage
  /// until its flash has gone: how bright its channel is now (0 between its strokes), whether
  /// it has forks and the brightest flash its strokes gave the stage so far (each stroke's peak,
  /// whether or not a frame fell on it; null: none).
  ({
    int rain,
    int rainTarget,
    int snow,
    int hail,
    int sparks,
    bool fog,
    double cloudBand,
    double flash,
    ({double channel, bool forks, double struck})? bolt,
  }) get weather;

  /// The drawn clouds now (plan drawn-clouds): each cloud's origin (`layer`: cut out as a fixed
  /// figure, it moves with the wind; `plate`: painted on the plate, darkened in place), its box
  /// on the stage, how far the weather darkens it now (0..1, toward the storm grey), the darkest
  /// it has been since its view began ([maxDark], latched) and how far it has moved (stage
  /// units, latched: a slow frame never misses it).
  List<({String origin, Rect box, double dark, double maxDark, double moved})>
      get clouds;

  /// The light rig the grade shows now (plan light-rig, ADR-0036; eased, a change of time on
  /// its way): [LightRig.asDrawn] for a scene played as drawn.
  LightRig get rig;

  /// The detail level the stage plays at now (plan lit-figures-and-shadows, ADR-0037): measured
  /// by the stage itself, or pinned by [TheaterScreen.detail].
  StageDetail get detail;

  /// The key's light on each figure on stage (plan lit-figures-and-shadows): the side it comes
  /// from (`left`, `right`, `above`), its strength (0..1), and whether the figure holds a
  /// baked light map (none at the minimal level); a figure without a light is left out.
  Map<RoleId, ({String side, double strength, bool mapped})> get figureLights;

  /// The figures' cast shadows now: each casting role, and whether it is an oval (a lean or
  /// minimal stage's fallback) instead of its silhouette.
  Map<RoleId, ({bool oval})> get shadows;

  /// How tall each role on stage stands now, as a share of the stage height (its size, without
  /// a figure effect's stretch; plan figure-balancing).
  Map<RoleId, double> get figureHeights;

  /// The sun bodies shown now (plan light-rig, Decision 12: at most one per scene): where each
  /// comes from (`plate`, `layer` or `figure`), its box on the stage, and whether a second
  /// copy of it stands over it (a sun cut out but left on the plate: a stage set to repair).
  List<({String origin, Rect box, bool repeated})> get suns;

  /// The practical lights the grade draws now (plan light-sources-and-shapes; the stage's
  /// fractions, the darkness's reach applied): the chosen ones by name (`drawn:<word>#n`,
  /// `lightOn`, an effect's key, `pool:n`), and the ones left with only their halo
  /// (Decision 3).
  ({List<Practical> lit, List<String> names, List<String> haloOnly})
      get practicals;

  /// The contour glow on each figure that has one now (plan light-sources-and-shapes, pitch
  /// black): its strength (0..1); a figure without one is left out.
  Map<RoleId, double> get contourGlows;

  /// The lights playing now (plan lights-and-toolkit): the scene's light sources (their light
  /// word, how much of a layer shows, whether it glows), whether the time's pool lights a role, the darkness of the speaker's or a focus's shade, the focus hint,
  /// whether a directed light and a colour wash play, and the particles alive.
  ({
    List<({String word, double shown, bool glows})> sources,
    bool timeLight,
    double shade,
    String? focus,
    bool light,
    bool wash,
    int particles,
  }) get lighting;

  /// What the caption overlay laid out last (plan design-settings-theater, T4c): the plate's
  /// or the bubble's rectangle on the screen, the lines and the page shown, the tone, the
  /// fill and a bubble's place; null while no caption shows.
  CaptionLayout? get captionLayout;

  /// What the captions know of the stage now ([CaptionFacts], stage units).
  CaptionFacts get captionFacts;

  /// Whether the family holds the show (plan player-pause): the stage's engine is paused.
  bool get showPaused;

  /// How [role]'s figure talks (plan mouths): whether it has a mouth, whether it talks now, how
  /// it moves ([TalkMotion]; null: it doesn't move) and how far its mouth is open (0 closed);
  /// null when the role is not on stage.
  ({bool hasMouth, bool talking, TalkMotion? motion, double mouthOpen})? talkOf(
      RoleId role);

  /// Pauses the stage as soon as [condition] holds after an activity update or a frame; the Future completes
  /// then. The caller continues the show with [resume]. A new call replaces a pending one, whose
  /// Future then fails with a [StateError].
  Future<void> pauseWhen(bool Function(TheaterProbe probe) condition);

  /// Continues a stage paused by [pauseWhen].
  void resume();
}

/// The probe of a [TheaterGame]. (In this library because `TheaterProbe` is visible for tests
/// only.)
class _GameProbe implements TheaterProbe {
  _GameProbe(this._game, this._captionLayout);

  final TheaterGame _game;
  final CaptionLayoutHolder _captionLayout;

  @override
  CaptionLayout? get captionLayout => _captionLayout.value;

  @override
  CaptionFacts get captionFacts => _game.captionFacts.value;

  @override
  bool get showPaused => _game.showPaused;

  @override
  int? get sceneIndex => _game.sceneIndex;

  @override
  bool get softStage => _game.softStage;

  @override
  StageActivity get activity => _game.activity;

  @override
  double get activityProgress => _game.activityProgress;

  @override
  double get transitionCovered => _game.transitionCovered;

  @override
  ({RoleId? role, SpeakerCueStyle style})? get speakerCue => _game.speakerCue;

  @override
  StoryStyle get effectsStyle => _game.style;

  @override
  ({
    bool defined,
    double darkness,
    bool graded,
    Map<String, String> variants,
    bool thunder,
    bool rainbow,
    bool rainbowDrawn,
    double rainbowStrength,
    int rainbowBows,
    int rainbowGlints,
  }) get look {
    final look = _game.stageLook;
    final state = _game.lookState;
    return (
      defined: state.defined,
      darkness: look.darkness,
      graded: look.graded,
      variants: look.variants,
      thunder: look.thunder,
      rainbow: state.rainbow,
      rainbowDrawn: state.bow.drawn,
      rainbowStrength: state.bow.strength,
      rainbowBows: state.bow.bows,
      rainbowGlints: state.bow.glints,
    );
  }

  @override
  ({
    int rain,
    int rainTarget,
    int snow,
    int hail,
    int sparks,
    bool fog,
    double cloudBand,
    double flash,
    ({double channel, bool forks, double struck})? bolt,
  }) get weather => _game.weatherState;

  @override
  List<({String origin, Rect box, double dark, double maxDark, double moved})>
      get clouds => _game.cloudState;

  @override
  LightRig get rig => _game.lights.grade.shownRig;

  @override
  StageDetail get detail => _game.detail;

  @override
  Map<RoleId, ({String side, double strength, bool mapped})> get figureLights =>
      {
        for (final MapEntry(key: role, value: figure) in _game.figures.entries)
          if (figure.light.key case final light?)
            role: (
              side: light.side,
              strength: light.strength,
              mapped: figure.light.mapped,
            ),
      };

  @override
  Map<RoleId, double> get figureHeights => {
        for (final MapEntry(key: role, value: figure) in _game.figures.entries)
          role: figure.sizeFactor *
              StageGeometry.figureHeight /
              StageGeometry.height,
      };

  @override
  Map<RoleId, ({bool oval})> get shadows {
    final ovals = _game.shadows.ovals;
    return {
      for (final s in _game.shadows.shadows)
        s.role: (oval: ovals.contains(s.role)),
    };
  }

  @override
  List<({String origin, Rect box, bool repeated})> get suns =>
      _game.lights.suns;

  @override
  ({List<Practical> lit, List<String> names, List<String> haloOnly})
      get practicals => (
            lit: _game.lights.grade.practicals,
            names: _game.lights.litNames,
            haloOnly: _game.lights.haloOnly,
          );

  @override
  Map<RoleId, double> get contourGlows => {
        for (final MapEntry(:key, :value) in _game.figures.entries)
          if (value.light.contourGlow case final glow?) key: glow,
      };

  @override
  ({
    List<({String word, double shown, bool glows})> sources,
    bool timeLight,
    double shade,
    String? focus,
    bool light,
    bool wash,
    int particles,
  }) get lighting {
    final lights = _game.lights, steps = _game.lightingSteps;
    return (
      sources: [
        for (final s in lights.sources)
          (word: s.light.kind, shown: s.shown, glows: s.glows),
      ],
      timeLight: lights.timeLightOn != null,
      shade: lights.grade.shadeDarkness,
      focus: steps.focus?.hint.name,
      light: steps.light != null,
      wash: steps.wash != null,
      particles: _game.effects.budget.used,
    );
  }

  @override
  ({bool hasMouth, bool talking, TalkMotion? motion, double mouthOpen})? talkOf(
      RoleId role) {
    final figure = _game.figures[role];
    return figure == null
        ? null
        : (
            hasMouth: figure.hasMouth,
            talking: figure.talking,
            motion: figure.talkMotion,
            mouthOpen: figure.mouthOpen,
          );
  }

  @override
  Future<void> pauseWhen(bool Function(TheaterProbe probe) condition) =>
      _game.pauseWhen(() => condition(this));

  @override
  void resume() => _game.resumeEngine();
}
