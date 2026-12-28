// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show SkyKind;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;
import '../../lighting/lighting.dart';
import '../../looks/looks.dart' show DefinitionAxis, LookCatalog;
import '../domain/sprite_turn.dart';
import '../domain/stage_port.dart';
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';
import 'backdrop_component.dart';
import 'figure_component.dart';
import 'placeholder_sprite.dart';
import 'scene_change.dart';
import 'scene_drawings.dart';
import 'stage_image_loading.dart';
import 'script_twins.dart';
import 'stage_effect_player.dart';
import 'stage_openings.dart';
import 'stage_vignette.dart';

/// What the stage is busy with besides the roles: the show's opening, a scene change, its
/// closing, a pan, the travel scroll, or nothing.
enum StageActivity { idle, opening, change, closing, pan, travel }

/// The Flame stage: a fixed 1600 × 900 world (ADR-0007) that performs what the timeline runner
/// asks for. All timing runs on the game clock.
///
/// Layers, back to front: inside the scene looks' grade ([StageGrade], plan scene-looks) the
/// scenery (one [BackdropComponent] per view; several while a pan or a travel moves them), the
/// looks' back layer (the rainbow, the back fog), the stage effects behind the figures
/// ([StageEffects.back]) and the roles; over it the looks' front layer (the front fog, the
/// shimmer, the thunder flashes), the stage effects in front ([StageEffects.front]), the
/// narrator's vignette, the cover of the opening, the scene changes and the closing
/// ([SceneChange]; format v5). The scene looks play through [SceneLookLayer]. Stage effects end
/// with their scene; their colours come from the scene drawing's main colours
/// ([TheaterImages.palette]), their pace from the script's mood. Scene transitions and the
/// travel scroll behave as `stories/script` documents them (see docs/modules/theater.md, "Scenes").
/// Captions are not drawn here: [caption] feeds the Flutter caption overlay, and [speakerHead]
/// tells a speech bubble where the speaker's head is.
///
/// Speaker cues (see docs/modules/theater.md, "Speaker cues"): while a caption shows, its role's
/// figure gets the [cueStyle] (spotlight dims the other figures); the narrator gets a vignette for
/// glow and spotlight, nothing for the moving styles. The cue ends with the caption.
///
/// Images (see docs/modules/theater.md, "Image lifecycle"): the cast sprites are decoded before
/// the show and kept until the stage goes away. The scenery images (backdrop drawings, canvas item
/// figures outside the cast) are held per scene in [SceneDrawings]: the current scene's and the
/// next one's (after the last scene: the first, for a replay).
class TheaterGame extends FlameGame implements StagePort {
  /// [scenes] tells the stage which scenery images to decode ahead of each scene.
  TheaterGame({
    required List<CastMember> cast,
    required List<Scene> scenes,
    required TheaterImages images,
    SpeakerCueStyle cueStyle = SpeakerCueStyle.none,
    StoryMood mood = StoryMood.cheerful,
    StoryStyle style = StoryStyle.paper,
    StoryLook look = StoryLook.plain,
    Change? opening,
  })  : _showOpening = opening,
        _storyLook = look,
        _storyMood = mood,
        _cast = {for (final member in cast) member.id: member},
        _cueStyle = cueStyle,
        _scenes = List.unmodifiable(scenes),
        _images = images,
        _mood = effectMoodOf(mood),
        _style = effectStyleOf(style),
        super(
          camera: CameraComponent.withFixedResolution(
            width: StageGeometry.width,
            height: StageGeometry.height,
          ),
        );

  final Map<RoleId, CastMember> _cast;
  final List<Scene> _scenes;

  /// The show's opening: the stage loads covered in its colour until [open] plays it; null: a
  /// still stage (a preview) that loads uncovered.
  final Change? _showOpening;
  final TheaterImages _images;
  final EffectMood _mood;
  final StoryMood _storyMood;
  final StoryLook _storyLook;
  EffectStyle _style;

  /// The stage effects: lights, weather and sparkles (effects spike).
  final StageEffects effects = StageEffects();

  /// The grade over the scenery, the effects behind the figures and the figures: the scene
  /// looks' night, time of day, season, weather and mood colours (plan scene-looks).
  final StageGrade _grade = StageGrade()..priority = -1;

  /// The scene looks (plan scene-looks): played from the definitions once [useLooks] gave
  /// them.
  late final SceneLookLayer _looks = SceneLookLayer(
    grade: _grade,
    effects: effects,
    onShake: _shake,
    story: _storyLook,
    mood: _storyMood,
  );

  /// The drawn lights and the lighting steps of format v5 (plan lights-and-toolkit; review
  /// "Lighting & looks" F6: their wiring lives in [StageLighting]).
  late final StageLighting _lighting = StageLighting(
    grade: _grade,
    budget: effects.budget,
    sprite: (figure) => _sprites[figure]?.image,
    palette: () => [for (final c in _drawingColours(_scene)) c.argb],
    mood: _mood,
    figures: () => _onStage,
    figureOf: _figureRefOf,
    lookOf: () => (look: _looks.look, scene: _looks.sceneLook),
    effects: effects,
  );
  late final StageLights _lights = _lighting.lights
    ..journeying = (() => _looks.journeying);
  late final StageEffectPlayer _effectPlayer = StageEffectPlayer(
      effects: effects,
      looks: _looks,
      lighting: _lighting,
      onStage: () => _onStage,
      colours: () => _drawingColours(_scene),
      mood: _mood,
      wait: wait,
      leave: (role, duration) => animate(
          ExitStep(role, toward: StageDirection.up, duration: duration)),
      sceneSteps: () => _scene?.timeline ?? const []);
  late final LightingSteps _steps = _lighting.steps;

  /// The main colours of the scene drawings (ARGB), read once before the show; absent or null =
  /// a paper scene's fallback colours.
  final Map<DrawingRef, List<int>?> _palettes = {};

  /// The setting words of the scene drawings (plan light-sources-and-shapes: a room plays
  /// indoors), read once before the show.
  final Map<DrawingRef, List<String>> _settings = {};

  /// The look definitions' room words (the empty catalog's: the built-in list).
  Set<String> _indoorWords = builtInIndoorWords;

  /// Longest side a backdrop drawing is decoded at (pixels); larger drawings are scaled down.
  static const int maxDrawingSide = 2048;

  /// How long (game time) a scene waits for its scenery images before it plays with paper for the
  /// missing ones.
  static const Duration sceneImageWait = Duration(milliseconds: 1500);

  /// The caption on screen; null = none. Disposed by the screen that owns the game.
  final ValueNotifier<Caption?> caption = ValueNotifier(null);

  /// The speaking figure's head point in stage units (top centre of its bounds), updated every
  /// frame while a role on stage speaks; null otherwise. Disposed by the screen that owns the game.
  final ValueNotifier<Offset?> speakerHead = ValueNotifier(null);

  SpeakerCueStyle _cueStyle;
  bool _reduceMotion = false;

  /// The speaker cue style; a change applies at once to the line on screen (the settings preview).
  SpeakerCueStyle get cueStyle => _cueStyle;
  set cueStyle(SpeakerCueStyle style) {
    if (style == _cueStyle) return;
    _cueStyle = style;
    _restartCue();
  }

  /// Whether the platform asks for reduced motion: moving cues are shown as glow.
  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool reduce) {
    if (reduce == _reduceMotion) return;
    _reduceMotion = reduce;
    effects.reduceMotion = reduce;
    _change.reduceMotion = reduce;
    _looks.reduceMotion = reduce;
    _lighting.reduceMotion = reduce;
    for (final figure in _onStage.values) {
      figure.reduceMotion = reduce;
    }
    _restartCue();
  }

  /// The cue style actually shown (reduced motion applied).
  SpeakerCueStyle get shownCueStyle =>
      _cueStyle.shown(reduceMotion: _reduceMotion);

  /// The line being spoken: its role (null = narrator) and the cue style shown; null when no line
  /// plays.
  ({RoleId? role, SpeakerCueStyle style})? get speakerCue {
    final current = caption.value;
    return current == null ? null : (role: current.role, style: shownCueStyle);
  }

  /// The narrator's vignette.
  final StageVignette vignette = StageVignette(priority: 50);

  final Map<FigureRef, Sprite?> _sprites = {};

  /// How each figure's sprite is drawn, as the image port reported it (small; kept for the
  /// stage's lifetime, also for scenery figures whose images come and go).
  final Map<FigureRef, SpriteOrientation> _orientations = {};

  /// What sky thing each figure is, as its image reported it (plan drawn-clouds).
  final Map<FigureRef, SkyKind?> _skies = {};

  /// Where each figure's mouth is on its sprite (plan mouths; none: it wobbles when it talks).
  final Map<FigureRef, SpriteBox> _mouths = {};
  late final SceneDrawings _drawings = SceneDrawings(_decodeScenery);
  final Map<RoleId, FigureComponent> _onStage = {};

  /// Roles of a travel scene that arrive with its backdrop: placed on the strip during the
  /// scroll, on stage once it has ended.
  final Map<RoleId, ({FigureComponent figure, Vector2 foot})> _arriving = {};

  /// The figure each role plays with in this scene (its placement's, or the cast's; changed by a
  /// transformation) and its size (the placement's scale, changed by a scale step), so a role
  /// that exits and enters again keeps both.
  final Map<RoleId, FigureRef> _sceneFigure = {};
  final Map<RoleId, double> _sceneScale = {};
  final PositionComponent _scenery = PositionComponent(priority: -3);
  final List<BackdropComponent> _views = [];
  final SceneChange _change = SceneChange(priority: 100);

  /// The black frame around the stage opening (plan lights-quick-wins): over everything, so a
  /// scene change plays inside the picture too.
  final StageOpeningMask _mask = StageOpeningMask(priority: 200);

  /// The stage openings: the pictures' rectangles, where roles rest and hide (plan
  /// lighting-part, P3).
  late final StageOpenings _openings = StageOpenings(
      drawingSprite: (drawing) => _drawings.sprite(drawingImage(drawing)),
      views: () => _views,
      scenery: () => _scenery.position,
      sceneBackdrop: () => _scene?.backdrop);
  Scene? _scene;
  int? _sceneIndex;
  StageActivity _activity = StageActivity.idle;
  double _progress = 0;
  bool Function()? _pauseTest;
  var _removed = false;
  Completer<void>? _paused;

  /// The figures on stage, by role.
  Map<RoleId, FigureComponent> get figures => Map.unmodifiable(_onStage);

  /// The mounted backdrop views, back to front (one when no pan or travel moves the scenery).
  List<BackdropComponent> get views => List.unmodifiable(_views);

  /// The scenery images held now (decoded or decoding).
  @visibleForTesting
  Set<SceneryImage> get heldSceneryImages => _drawings.held;

  /// How far the cover of the opening, a scene change or the closing hides the stage, 0..1.
  double get transitionCovered => _change.covered;

  /// What the stage is busy with, and how far along it is (linear time, 0..1).
  StageActivity get activity => _activity;
  double get activityProgress => _progress;

  /// The index of the scene last begun; null before the first.
  int? get sceneIndex => _sceneIndex;

  /// Plays the effects in [style] from now on (the stage setting "Effects look", plan
  /// script-author Decision 14, applied before the show starts): the particles' and weather's
  /// forms; the lights and the grade look the same in both (plan lights-quick-wins: no crayon
  /// light shader any more).
  Future<void> useStyle(StoryStyle style) async {
    final next = effectStyleOf(style);
    if (next == _style) return;
    _style = next;
    _effectPlayer.style = next;
    _looks.style = next;
    _lighting.style = next;
  }

  /// The style the effects play in.
  StoryStyle get style => storyStyleOf(_style);

  /// Whether the stage plays within the little ones' limits (the soft stage); true until
  /// [useLooks] gave the show's.
  bool get softStage => _looks.limits.gentleVariants;

  /// Plays the scene looks from [catalog] (before the show starts; a scene already playing
  /// changes to its look): each scene's weather, season, time of day and mood look (plan
  /// scene-looks); [weatherLooks] false is the family's stage setting "Weather looks: off";
  /// [limits] are the story's audience's (plan audience-setting). Until then the stage plays the
  /// empty catalog's neutral looks (review F6: one mode).
  void useLooks(LookCatalog catalog,
      {bool weatherLooks = true, required AudienceLimits limits}) {
    _looks.use(catalog, weatherLooks: weatherLooks, limits: limits);
    // Every rainbow ramp a scene may ask for (each variant, and as the bow by itself after rain)
    // before the show: a bow's first use builds nothing (plan weather-renderers).
    final bows = [
      for (final id in catalog.variantIds('rainbow'))
        catalog.rainbowOf(catalog.variant('rainbow', id)),
      if (catalog.variantIds('rainbow').isEmpty) BowLook.bright,
    ];
    final afterRain = {
      for (final id in catalog.ids(DefinitionAxis.weather))
        if (catalog.weather(id, night: false).afterRain case final a?) a,
    };
    effects.atlas.warm([
      ...bows,
      for (final bow in bows)
        for (final a in afterRain) bow.byItself(a),
    ]);
    _effectPlayer.catalog = catalog;
    _lighting.use(catalog);
    _indoorWords = catalog.indoorWords;
  }

  /// The scene look playing now (tests and the probe).
  StageLook get stageLook => _looks.look;

  /// Whether the stage has look definitions, and whether a rainbow step plays now (the probe).
  ({
    bool defined,
    bool rainbow,
    ({bool drawn, double strength, int bows, int glints}) bow
  }) get lookState => (
        defined: _looks.defined,
        rainbow: _looks.rainbowShown,
        bow: _looks.rainbowState,
      );

  /// The drawn clouds of the views now (the probe; plan drawn-clouds): each cloud's origin
  /// (`layer`, `plate`), its box on the stage, how far it is darkened, the darkest it has been in
  /// its view and how far it has moved.
  List<({String origin, ui.Rect box, double dark, double maxDark, double moved})>
      get cloudState => [
            for (final view in _views)
              if (view.drawnClouds case final clouds?)
                for (final c in clouds.clouds)
                  (
                    origin: c.origin,
                    box: c.box,
                    dark: c.dark,
                    maxDark: clouds.maxDark,
                    moved: c.moved,
                  ),
          ];

  /// What the weather does to the drawn clouds now (tests).
  CloudWeather get cloudWeather => _looks.cloudWeather;

  /// The weather's light now (the probe; plan weather-renderers).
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
  }) get weatherState {
    Iterable<LitParticles> fields(LitKind kind) => [
          ...effects.litOf(kind),
          ..._lighting.steps.particles
              .whereType<LitParticles>()
              .where((f) => f.recipe.kind == kind && !f.stopping),
        ];
    int alive(LitKind kind) => fields(kind).fold(0, (n, f) => n + f.alive);
    // The latest lightning with a bolt (its strokes are a few hundredths of a second, which a
    // slow frame can step over; the bolt stays until its flash has gone).
    final bolt = _looks.flashes.where((f) => f.bolt != null).lastOrNull;
    return (
      rain: alive(LitKind.rain),
      // The most its fields keep alive at the stage's detail level (plan figure-balancing:
      // a test waits for a share of it, whatever the level and the frame rate).
      rainTarget: fields(LitKind.rain).fold(0, (n, f) => n + f.target),
      snow: alive(LitKind.snow),
      hail: alive(LitKind.hail),
      sparks: alive(LitKind.sparks) + alive(LitKind.sparkle),
      fog: _looks.fogShown,
      cloudBand: _grade.cloudBand,
      flash: _grade.totalFlash,
      bolt: bolt == null
          ? null
          : (
              channel: bolt.shown.channel,
              forks: bolt.bolt!.forks.isNotEmpty,
              struck: bolt.struck,
            ),
    );
  }

  /// The grade (tests).
  @visibleForTesting
  StageGrade get grade => _grade;

  /// The lights' wiring (tests).
  @visibleForTesting
  StageLighting get lighting => _lighting;

  /// The scene look layer (tests).
  @visibleForTesting
  SceneLookLayer get looks => _looks;

  /// The drawn lights (for tests and the probe).
  StageLights get lights => _lights;

  /// The lighting steps (for tests and the probe).
  LightingSteps get lightingSteps => _steps;

  /// The effect steps' player (for tests and the probe).
  StageEffectPlayer get effectPlayer => _effectPlayer;

  /// The figures' cast, looming and passing shadows (plan shadows).
  StageShadows get shadows => _lighting.shadows;

  StageDetail _detail = StageDetail.full;

  /// The detail level the stage plays at (plan lit-figures-and-shadows, ADR-0037): measured by
  /// the theater screen's meter, pinned by tests and the labs; [StageDetail.full] until set.
  /// The shadows and the figures' light follow it from the next frame; the effects read it
  /// (plan weather-renderers).
  StageDetail get detail => _detail;
  set detail(StageDetail level) {
    _detail = level;
    final budget = DetailBudget.of(level);
    _lighting.detail = budget;
    effects.detail = budget;
  }

  /// Whether nothing one-shot runs now (the meter may change the level): no opening, scene
  /// change, pan or travel, and no burst playing.
  bool get calmForDetail =>
      _activity == StageActivity.idle && !effects.bursting;

  /// The thunder's shake: the whole stage moves sideways by [dx] stage units.
  void _shake(double dx) => camera.viewfinder.position = Vector2(-dx, 0);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    effects.back.priority = -1;
    effects.front.priority = 40;
    _looks
      ..drawnRainbow = (() => _lights.drawnRainbow)
      ..setRainbowBoost = ((v) => _lights.rainbowBoost = v);
    effects
      ..reduceMotion = _reduceMotion
      ..flash = (() => _grade.totalFlash)
      ..pictureOf = (() => _grade.picture)
      // The weather's sprites before the show: no renderer's first use stalls.
      ..load();
    _change.reduceMotion = _reduceMotion;
    _effectPlayer.style = _style;
    _looks
      ..reduceMotion = _reduceMotion
      ..style = _style;
    _lighting
      ..reduceMotion = _reduceMotion
      ..style = _style;
    // The grade holds what the looks colour: the scenery (a letterboxed drawing's paper
    // included), the looks' back layer (rainbow, fog), the effects behind the figures, the
    // shadows and the figures; the glows, front fog, shimmer and flashes stay over it.
    _grade.addAll([_scenery, _looks.back, effects.back, _lighting.shadows]);
    world.addAll([
      _grade,
      _lighting.figureLighting,
      _lights,
      _lighting.contourGlows,
      _steps,
      _looks.front,
      effects.front,
      vignette,
      _change,
      _mask
    ]);
    // Without the shader (or until it has loaded) every change plays as the even fade.
    loadTransitionShader().then((program) => _change.program = program);
    // Without the grade shader (the widget tests) the grade falls back to a flat multiply.
    loadGradeShader().then((program) => _grade
      ..program = program
      ..devicePixelRatio =
          ui.PlatformDispatcher.instance.views.firstOrNull?.devicePixelRatio ??
              1);
    // The roles' sprites (cast, scene and transformation figures), the scene drawings' colours
    // and the first scene's images before the show starts; the second scene's images are
    // decoded while the first one plays.
    final first = _sceneryOf(_scenes.firstOrNull);
    _drawings.request(first);
    await Future.wait([
      for (final figure in _roleFigures())
        decodeSprite(() => _figureBytes(figure))
            .then((sprite) => _keep(sprite, () => _sprites[figure] = sprite)),
      for (final drawing in _sceneDrawings())
        _images.palette(drawing).then((colours) => _palettes[drawing] = colours,
            onError: (Object _) => _palettes[drawing] = null),
      for (final drawing in _sceneDrawings())
        _images.setting(drawing).then((words) => _settings[drawing] = words,
            onError: (Object _) => _settings[drawing] = const <String>[]),
      _drawings.ready(first),
      _loadLights(),
      _openings.load(_scenes, _images),
    ]);
    if (_scenes.isNotEmpty) _drawings.request(_sceneryOf(_sceneAfter(0)));
    _setViews([_view(Backdrop.paper)]);
    // Covered until the show's opening.
    if (_showOpening case final opening?) {
      _change.hold(_coverColour(opening.colour, _scenes.firstOrNull));
    }
  }

  /// The scenery images [scene] shows (its backdrop's and its travel tile's).
  Set<SceneryImage> _sceneryOf(Scene? scene) =>
      sceneryOf(scene, {for (final member in _cast.values) member.figure});

  /// Every figure a role plays with: cast figures, placements' figures, transformations' figures.
  Set<FigureRef> _roleFigures() => roleFiguresOf(
      [for (final member in _cast.values) member.figure], _scenes);

  /// The scene drawings' light sources and the sprites of their light layers (small; kept for
  /// the stage's lifetime like the cast's).
  Future<void> _loadLights() async {
    final layers = (await _lighting.load(_scenes, _images, clouds: _images))
      ..removeAll(_roleFigures());
    await Future.wait([
      for (final figure in layers)
        decodeSprite(() => _figureBytes(figure))
            .then((sprite) => _keep(sprite, () => _sprites[figure] = sprite)),
    ]);
  }

  /// The drawings the scenes stand on (their colours colour the effects).
  Set<DrawingRef> _sceneDrawings() => {
        for (final scene in _scenes)
          if (scene.backdrop case ImageBackdrop(:final drawing)) drawing,
      };

  /// The scene after [index]; after the last one the first (a replay starts there).
  Scene? _sceneAfter(int index) =>
      _scenes.isEmpty ? null : _scenes[(index + 1) % _scenes.length];

  Future<Sprite?> _decodeScenery(SceneryImage image) => image.drawing
      ? decodeSprite(() => _images.drawing(DrawingRef(image.id)),
          maxSide: maxDrawingSide)
      : decodeSprite(() => _figureBytes(FigureRef(image.id)));

  /// The sprite bytes of [figure]; notes its orientation.
  Future<Uint8List?> _figureBytes(FigureRef figure) async {
    final image = await _images.figure(figure);
    if (image != null) {
      _orientations[figure] = image.orientation;
      _skies[figure] = image.sky;
      _lighting.noteFigure(figure, image.light);
      if (image.mouth case final mouth?) _mouths[figure] = mouth;
    }
    return image?.bytes;
  }

  /// How [figure]'s decoded [sprite] is drawn; a placeholder (no sprite) looks right.
  SpriteOrientation _orientationOf(FigureRef figure, Sprite? sprite) =>
      sprite == null
          ? SpriteOrientation.sideRight
          : _orientations[figure] ?? SpriteOrientation.sideRight;

  /// Completes when [images] are decoded, or after [sceneImageWait] of game time.
  Future<void> _awaitScenery(Set<SceneryImage> images) {
    final timeout = Completer<void>();
    final timer = TimerComponent(
      period: sceneImageWait.inMicroseconds / Duration.microsecondsPerSecond,
      removeOnFinish: true,
      onTick: timeout.complete,
    );
    add(timer);
    return Future.any([_drawings.ready(images), timeout.future])
        .whenComplete(timer.removeFromParent);
  }

  @override
  void updateTree(double dt) {
    // Views removed in the last frame have left the tree now: their released images can go.
    processLifecycleEvents();
    _drawings.flushReleased();
    super.updateTree(dt);
    _mask.openings = _openings.openings();
    _updateSpeakerHead();
    _checkPause();
  }

  /// The black frame around the stage opening (tests and the probe).
  StageOpeningMask get openingMask => _mask;

  void _updateSpeakerHead() {
    final role = caption.value?.role;
    final figure = role == null ? null : _onStage[role];
    final head = figure == null || !figure.isMounted ? null : figure.headPoint;
    _setSpeakerHead(head == null ? null : Offset(head.x, head.y));
  }

  /// Whether a write of [speakerHead] waits for the end of the frame ([_setSpeakerHead]).
  bool _headDeferred = false;
  Offset? _deferredHead;

  /// Writes [speakerHead], but never during the build phase: Flame's `GameWidget` runs
  /// `update(0)` inside its `LayoutBuilder` whenever it is rebuilt or resized (a screen's
  /// `setState`, the system bars going away). Notifying the caption overlay then would rebuild
  /// a widget outside that builder during build ("setState() or markNeedsBuild() called during
  /// build", the speaker-cue flake). Such a write happens right after the frame instead; the
  /// latest value wins.
  void _setSpeakerHead(Offset? head) {
    // Without a widget (a game driven by tests) there is no build phase.
    if (!isAttached ||
        SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.persistentCallbacks) {
      _headDeferred = false;
      speakerHead.value = head;
      return;
    }
    _deferredHead = head;
    if (_headDeferred) return;
    _headDeferred = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // A tick may have written a newer value meanwhile (it cleared the flag), and a removed
      // stage's notifier may be disposed already.
      if (!_headDeferred || _removed) return;
      _headDeferred = false;
      speakerHead.value = _deferredHead;
    });
  }

  /// Stores a decoded [sprite] through [store], unless the stage was removed meanwhile: then its
  /// image is released at once (a close during loading must not leak decoded images).
  void _keep(Sprite? sprite, void Function() store) {
    if (_removed) {
      sprite?.image.dispose();
    } else {
      store();
    }
  }

  @override
  Future<void> beginScene(int index, Scene scene) {
    final images = _sceneryOf(scene);
    _drawings.request(images);
    // Synchronous when the images are ready: the transition starts in this call.
    if (_drawings.isReady(images)) return _playScene(index, scene, images);
    return _awaitScenery(images).then((_) => _playScene(index, scene, images));
  }

  Future<void> _playScene(
      int index, Scene scene, Set<SceneryImage> images) async {
    _scene = scene;
    _sceneIndex = index;
    await _transition(index, scene);
    // The old scene's views are gone: keep this scene's images and decode the next one's.
    final next = _sceneryOf(index < _scenes.length ? _sceneAfter(index) : null);
    _drawings
      ..retain({...images, ...next})
      ..request(next);
  }

  /// Performs [scene]'s transition; the first scene's is covered by the show's opening (the
  /// stage cuts to it).
  Future<void> _transition(int index, Scene scene) async {
    switch (scene.transition) {
      case _ when index == 0:
      case Cut():
        _switchTo(scene);
        _setActivity(StageActivity.idle, 0);
      case final Change change:
        await _change.change(change, _coverColour(change.colour, scene),
            _runner(StageActivity.change), () => _switchTo(scene));
      case Pan(:final toward, :final duration):
        await _pan(scene, toward, duration);
    }
  }

  @override
  Future<void> open(Change opening) => _change.open(opening,
      _coverColour(opening.colour, _scene), _runner(StageActivity.opening));

  @override
  Future<void> close(Change closing) => _change.close(closing,
      _coverColour(closing.colour, _scene), _runner(StageActivity.closing));

  /// Runs a visual of [activity] on the stage clock (for the scene changes).
  StageRun _runner(StageActivity activity) => (seconds, onProgress) => _run(
      activity,
      Duration(
          microseconds: (seconds * Duration.microsecondsPerSecond).round()),
      onProgress);

  int _coverColour(ChangeColour colour, Scene? scene) =>
      coverColour(colour, _drawingColours(scene), _mood);

  /// The main colours of [scene]'s drawing, for the effects' palettes; empty for a paper scene.
  List<({int argb, double share})> _drawingColours(Scene? scene) {
    final drawing = switch (scene?.backdrop) {
      ImageBackdrop(:final drawing) => drawing,
      _ => null,
    };
    return [
      for (final argb
          in (drawing == null ? null : _palettes[drawing]) ?? const <int>[])
        (argb: argb, share: 0.0),
    ];
  }

  /// Whether [scene] plays in a room by its drawing's setting words (plan
  /// light-sources-and-shapes, Decision 8); the room times keep their own rig.
  bool _indoorsBySetting(Scene scene) {
    final time = scene.look.time.id;
    if (indoorTimes.contains(time)) return false;
    final drawing = switch (scene.backdrop) {
      ImageBackdrop(:final drawing) => drawing,
      _ => null,
    };
    if (drawing == null) return false;
    return isIndoors(time, _settings[drawing] ?? const [],
        indoorWords: _indoorWords);
  }

  /// The backdrop a scene opens on: its travel's tile, else its own backdrop.
  static Backdrop _opening(Scene scene) => scene.travel?.tile ?? scene.backdrop;

  /// Cuts to [scene]: its opening backdrop and its `onStage` roles (of a travel scene: the
  /// travellers; the others wait on the strip), at once. The old scene's effects end.
  void _switchTo(Scene scene) {
    _newScene(scene);
    for (final figure in _onStage.values) {
      figure.removeFromParent();
    }
    _onStage.clear();
    _setViews([_view(_opening(scene))]);
    for (final placement in _startingOn(scene)) {
      final figure = _place(placement.role, Vector2.zero(), placement.facing);
      figure.position.setFrom(_openings.restAt(placement.at,
          backdrop: _opening(scene), figure: figure));
    }
    _placeArrivals(scene);
  }

  /// Starts [scene]'s stage state: the effects of the last scene end and its look starts (at
  /// once, or over [lookSeconds] for a pan), each placed role gets its scene figure and size,
  /// and roles still arriving from a travel that never ran go away.
  void _newScene(Scene scene, {double lookSeconds = 0}) {
    effects.stopAll();
    _looks.begin(scene, _drawingColours(scene), fadeSeconds: lookSeconds);
    _grade.indoors = _indoorsBySetting(scene);
    _lighting.begin();
    _steps.endScene();
    _effectPlayer.endScene();
    for (final arrival in _arriving.values) {
      arrival.figure.removeFromParent();
    }
    _arriving.clear();
    _sceneFigure.clear();
    _sceneScale.clear();
    for (final placement in scene.onStage) {
      if (placement.figure case final figure?) {
        _sceneFigure[placement.role] = figure;
      }
      _sceneScale[placement.role] = _limited(placement.scale);
    }
  }

  /// A size from the script (a placement's scale, a scale step) as the stage plays it: within
  /// [FigureHeightLimits] (plan figure-balancing; the script stays as written).
  static double _limited(double scale) => FigureHeightLimits.sizeFactor(scale,
      baseShare: StageGeometry.figureHeight / StageGeometry.height);

  /// The placements on stage when [scene] opens: all, or a travel's travellers.
  static List<Placement> _startingOn(Scene scene) {
    final travel = scene.travel;
    if (travel == null) return scene.onStage;
    final travellers = travel.travellers.toSet();
    return [
      for (final placement in scene.onStage)
        if (travellers.contains(placement.role)) placement,
    ];
  }

  /// The direction of [direction] as a unit vector (stage y points down).
  static Vector2 _unit(StageDirection direction) => switch (direction) {
        StageDirection.left => Vector2(-1, 0),
        StageDirection.right => Vector2(1, 0),
        StageDirection.up => Vector2(0, -1),
        StageDirection.down => Vector2(0, 1),
      };

  /// One stage length along [unit]: the width for left and right, the height for up and down.
  static Vector2 _span(Vector2 unit) =>
      Vector2(unit.x * StageGeometry.width, unit.y * StageGeometry.height);

  /// Places the roles of a travel scene that arrive with its backdrop at their spot on the
  /// strip (out of sight; [scroll] brings them in).
  void _placeArrivals(Scene scene) {
    final travel = scene.travel;
    if (travel == null) return;
    final travellers = travel.travellers.toSet();
    final end = _span(_unit(travel.toward))
      ..scale(math.max(0, travel.screens).toDouble());
    for (final placement in scene.onStage) {
      if (travellers.contains(placement.role)) continue;
      // They ride in with the scene's own backdrop: its picture is their opening.
      final figure = _figure(placement.role, Vector2.zero(), placement.facing);
      final foot = _openings.restAt(placement.at,
              backdrop: scene.backdrop, figure: figure) +
          end;
      figure.position.setFrom(foot);
      _grade.add(figure);
      _arriving[placement.role] = (figure: figure, foot: foot);
    }
  }

  /// The camera moves [toward] a direction: the old view slides out to the other side while the
  /// new view slides in (along x or y); roles in both scenes glide from their old screen position
  /// to their new placement (facing switched at the start, size to the placement's scale). The
  /// old scene's effects end. A travel scene's roles that arrive with its backdrop wait on the
  /// strip.
  Future<void> _pan(Scene scene, StageDirection toward, Duration duration) {
    _newScene(scene,
        lookSeconds: duration.inMicroseconds / Duration.microsecondsPerSecond);
    final offset = _span(_unit(toward));
    final oldViews = [..._views];
    final oldAt = [for (final view in oldViews) view.position.clone()];
    final newView = _view(_opening(scene))..position.setFrom(offset);
    _views.add(newView);
    _scenery.add(newView);
    _lights.attach(newView);

    final placements = {
      for (final placement in _startingOn(scene)) placement.role: placement
    };
    final leaving = <FigureComponent, Vector2>{};
    final carried = <FigureComponent,
        ({Vector2 from, Vector2 to, double size, double toSize})>{};
    final swapped = <RoleId, FigureComponent>{};
    for (final MapEntry(key: role, value: old) in _onStage.entries) {
      final placement = placements[role];
      if (placement == null) {
        leaving[old] = old.position.clone();
        continue;
      }
      var figure = old;
      if (_shows[old] != _figureRefOf(role).id) {
        // Another figure plays the role in the new scene (its placement's figure, or the cast
        // figure again after a transformation): it glides across in place of the old one.
        figure = _figure(role, old.position.clone(), placement.facing)
          ..scale.setFrom(old.scale);
        old.removeFromParent();
        swapped[role] = figure;
      } else {
        figure.face(placement.facing);
        // A kept pose ends with its scene.
        if (!figure.effectAtRest) figure.rest(duration).ignore();
      }
      carried[figure] = (
        from: figure.position.clone(),
        to: _openings.restAt(placement.at,
            backdrop: _opening(scene),
            figure: figure,
            size: _limited(placement.scale)),
        size: figure.sizeFactor,
        toSize: _limited(placement.scale),
      );
    }
    _onStage.removeWhere((role, _) => !placements.containsKey(role));
    swapped.forEach(_addOnStage);
    // Figures leaving with the old view drop their part of the cue; a leaving speaker ends it.
    for (final figure in leaving.keys) {
      figure
        ..endCue()
        ..stopTalking()
        ..setDimmed(false);
    }
    _speakerLeft();
    final arriving = <FigureComponent, Vector2>{};
    for (final placement in placements.values) {
      if (_onStage.containsKey(placement.role)) continue;
      final figure = _place(placement.role, Vector2.zero(), placement.facing);
      final foot = _openings.restAt(placement.at,
          backdrop: _opening(scene), figure: figure);
      figure.position.setFrom(foot + offset);
      arriving[figure] = foot;
    }
    _placeArrivals(scene);

    return _run(StageActivity.pan, duration, (t) {
      final eased = Curves.easeInOut.transform(t);
      final shift = offset * -eased;
      for (final (i, view) in oldViews.indexed) {
        view.position.setFrom(oldAt[i] + shift);
      }
      newView.position.setFrom(offset + shift);
      leaving.forEach((figure, at) => figure.position.setFrom(at + shift));
      arriving.forEach(
          (figure, foot) => figure.position.setFrom(foot + offset + shift));
      carried.forEach((figure, glide) {
        figure.position.setFrom(glide.from + (glide.to - glide.from) * eased);
        final size = glide.size + (glide.toSize - glide.size) * eased;
        figure.scale.setValues(size, size);
      });
      if (t >= 1) {
        for (final view in oldViews) {
          view.removeFromParent();
          _views.remove(view);
        }
        for (final figure in leaving.keys) {
          figure.removeFromParent();
        }
        newView.position.setZero();
        // The view rests now: the time's light starts from its drawn sun or moon there.
        _lights.settle();
      }
    });
  }

  /// Scrolls a strip of the travel's tile repeats followed by the scene's backdrop, so the roles
  /// appear to move toward the travel's direction (along x or y); ends with the backdrop exactly
  /// in view. The travellers walk in place (looking along a sideways travel); the scene's other
  /// roles ride in with its backdrop and are on stage once it is in view.
  @override
  Future<void> scroll(Travel travel) {
    final unit = _unit(travel.toward);
    final span = _span(unit);
    final length = unit.x != 0 ? StageGeometry.width : StageGeometry.height;
    final screens = math.max(0, travel.screens);
    // The strip: `screens` tiles, then the backdrop. A view is built and mounted only when it comes
    // into sight (or is next to come), and unmounted once it has scrolled out.
    final strip = List<BackdropComponent?>.filled(screens + 1, null);
    BackdropComponent viewAt(int i) => strip[i] ??=
        _view(i < screens ? travel.tile : _scene?.backdrop ?? Backdrop.paper)
          ..position.setFrom(span * i.toDouble());
    void show(double scrolled) {
      final inSight = [
        for (var i = 0; i <= screens; i++)
          if ((i * length - scrolled).abs() < length - 1e-6) i,
      ];
      final shown = {
        ...inSight,
        if (inSight.isNotEmpty && inSight.last < screens) inSight.last + 1,
      };
      for (final view in _views) {
        if (!shown.any((i) => identical(strip[i], view))) {
          view.removeFromParent();
        }
      }
      _views
        ..clear()
        ..addAll([for (final i in shown.toList()..sort()) viewAt(i)]);
      for (final view in _views) {
        if (view.parent == null) _scenery.add(view);
      }
    }

    final sideways = switch (travel.toward) {
      StageDirection.left => Facing.left,
      StageDirection.right => Facing.right,
      StageDirection.up || StageDirection.down => null,
    };
    for (final role in travel.travellers) {
      final figure = _onStage[role];
      if (figure == null) continue;
      if (sideways != null &&
          figure.orientation.view != SpriteView.front &&
          figure.orientation.view != SpriteView.none) {
        figure.face(sideways);
      }
      figure.walkInPlace(travel.duration).ignore();
    }
    final arriving = {..._arriving};
    _setViews(const []);
    return _run(StageActivity.travel, travel.duration, (t) {
      final scrolled = screens * length * t;
      show(scrolled);
      final at = unit * -scrolled;
      _scenery.position.setFrom(at);
      for (final arrival in arriving.values) {
        arrival.figure.position.setFrom(arrival.foot + at);
      }
      if (t >= 1) {
        _views.single.position.setZero();
        _scenery.position.setZero();
        _lights.attach(_views.single);
        arriving.forEach((role, arrival) {
          if (!identical(_arriving[role]?.figure, arrival.figure)) return;
          _arriving.remove(role);
          arrival.figure.position
              .setFrom(arrival.foot - span * screens.toDouble());
          _onStage[role] = arrival.figure;
          _cueNewFigure(role, arrival.figure);
        });
      }
    });
  }

  /// Runs a visual of [activity] over [duration] on the game clock; [onProgress] gets the linear
  /// progress 0..1 (exactly 1 at the end; at once for a zero duration).
  Future<void> _run(StageActivity activity, Duration duration,
      void Function(double t) onProgress) {
    if (duration <= Duration.zero) {
      onProgress(1);
      _setActivity(StageActivity.idle, 0);
      return Future.value();
    }
    onProgress(0);
    _setActivity(activity, 0);
    final tween = StageTween(
      seconds: duration.inMicroseconds / Duration.microsecondsPerSecond,
      onProgress: (t) {
        onProgress(t);
        // Report the last frame too, so a pause test on the progress can't miss a short visual.
        _setActivity(activity, t);
        if (t >= 1) _setActivity(StageActivity.idle, 0);
      },
    );
    add(tween);
    return tween.done;
  }

  void _setActivity(StageActivity activity, double progress) {
    _activity = activity;
    _progress = progress;
    _checkPause();
  }

  void _checkPause() {
    final test = _pauseTest;
    if (test != null && test()) {
      _pauseTest = null;
      pauseEngine();
      _paused?.complete();
    }
  }

  /// Pauses the engine as soon as [test] holds after an activity update or a frame (for
  /// screenshots of a moment mid-transition or mid-line); the Future completes then. The caller resumes the engine. A new call
  /// replaces a pending one, whose Future then fails with a [StateError]. For tests (through
  /// `TheaterProbe`).
  Future<void> pauseWhen(bool Function() test) {
    final pending = _paused;
    if (_pauseTest != null && pending != null && !pending.isCompleted) {
      pending.completeError(StateError('pauseWhen replaced'));
    }
    _pauseTest = test;
    final paused = _paused = Completer<void>();
    return paused.future;
  }

  void _setViews(List<BackdropComponent> views) {
    for (final view in _views) {
      view.removeFromParent();
    }
    _views
      ..clear()
      ..addAll(views);
    _scenery
      ..position.setZero()
      ..addAll(views);
    if (views.length == 1) {
      _lights.attach(views.single);
    } else {
      _lights.detach();
    }
  }

  BackdropComponent _view(Backdrop backdrop) => BackdropComponent(
        backdrop: backdrop,
        figureSprite: (figure) =>
            _sprites[figure] ?? _drawings.sprite(figureImage(figure)),
        figureOrientation: (figure) =>
            _orientations[figure] ?? SpriteOrientation.sideRight,
        drawingSprite: (drawing) => _drawings.sprite(drawingImage(drawing)),
        layers: _lighting.layerLights(backdrop),
        clouds: _lighting.cloudsOf(backdrop),
        // A cloud that gives light stays where it is drawn, with its glow (plan drawn-clouds).
        figureSky: (figure) =>
            _lighting.figureLight(figure) == null ? _skies[figure] : null,
        cloudWeather: () => _looks.cloudWeather,
        picture: _openings.pictureOf(backdrop),
      );

  @override
  Future<void> animate(TimelineStep step) {
    switch (step) {
      case EnterStep(
          :final role,
          :final to,
          :final from,
          :final scale,
          :final duration,
          :final peek
        ):
        _onStage.remove(role)?.removeFromParent();
        // The role enters at its size and keeps it until a scale step (format v3).
        _sceneScale[role] = _limited(scale);
        final figure = _place(
            role, Vector2.zero(), enterFacing(_orientationFor(role), from));
        final target = _openings.restAt(to, figure: figure);
        final outside = _openings.offstage(figure, target, from);
        figure.position.setFrom(outside);
        if (!peek) return figure.walkTo(target, duration);
        // A peek (format v6): a third of the way in, a look, and back; the role stays off stage.
        _onStage.remove(role);
        final half = duration ~/ 3;
        return figure
            .walkTo(outside + (target - outside) * 0.35, half)
            .then((_) => wait(half))
            .then((_) => figure.walkTo(outside, half))
            .then((_) => figure.removeFromParent());
      case ExitStep(:final role, :final toward, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        final target = _openings.offstage(figure, figure.position, toward);
        return figure.walkTo(target, duration).then((_) {
          if (identical(_onStage[role], figure)) _onStage.remove(role);
          figure.removeFromParent();
          _speakerLeft();
        });
      case MoveStep(:final role, :final to, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        return figure.walkTo(_openings.restAt(to, figure: figure), duration,
            arc: step.arc, roll: step.roll);
      case GestureStep(:final role, :final duration):
        final figure = _onStage[role];
        if (figure == null) return wait(duration);
        return switch (step) {
          BounceStep(:final times) => figure.bounce(times, duration),
          WiggleStep() => figure.wiggle(duration),
          SpinStep(:final turns) => figure.spin(turns, duration),
          FlipStep() => figure.flip(duration),
          ScaleStep(:final factor) => () {
              final size = _limited(factor);
              _sceneScale[role] = size;
              return figure.scaleTo(size, duration);
            }(),
          FigureEffectStep() => _effectPlayer.figure(figure, step),
          TransformStep() => _transform(figure, step),
        };
      case SayStep() ||
            WaitStep() ||
            TogetherStep() ||
            StageEffectStep() ||
            StageEffectEnd() ||
            LookStep() ||
            GlowStep() ||
            FocusStep() ||
            LightStep() ||
            ParticlesStep() ||
            WashStep() ||
            LightingEnd() ||
            OpaqueStep():
        throw ArgumentError.value(step, 'step', 'not a figure step');
    }
  }

  /// Turns the role of [figure] into the figure [TransformStep.to], with its look: a sparkle
  /// around it (the figure changes at its height), a spin (it changes facing away), or at once.
  Future<void> _transform(FigureComponent figure, TransformStep step) async {
    final role = step.role;
    _sceneFigure[role] = step.to;
    final half = step.duration ~/ 2;
    switch (step.look) {
      case TransformLook.sparkle:
        _effectPlayer.sparkle(figure.stageBounds.inflate(40), step.duration);
        await wait(half);
      case TransformLook.spin:
        await figure.spin(1, half);
      case TransformLook.none:
        break;
    }
    if (!identical(_onStage[role], figure)) return;
    // The new figure keeps what the old one did: its size, a kept pose and a walk in place.
    final changed = _figure(role, figure.position.clone(), figure.facing)
      ..scale.setFrom(figure.scale);
    if (figure.keptEffect case final kept?) changed.holdEffect(kept);
    final march = figure.marchLeft;
    figure.removeFromParent();
    _addOnStage(role, changed);
    if (march != null) changed.walkInPlace(march).ignore();
    switch (step.look) {
      case TransformLook.sparkle:
        await wait(step.duration - half);
      case TransformLook.spin:
        await changed.spin(1, step.duration - half);
      case TransformLook.none:
        await wait(step.duration);
    }
  }

  @override
  Future<void> effect(TimelineStep step) {
    switch (step) {
      // A look change (plan scene-looks) and the effects of format v6 (plan effects-round-2).
      case LookStep():
        return _looks.play(step, wait: wait);
      case StageEffectStep():
        return _effectPlayer.play(step);
      case StageEffectEnd():
        _effectPlayer.end(step);
        return Future.value();
      // The lighting steps of format v5 (plan lights-and-toolkit): they take no time.
      case GlowStep() ||
            FocusStep() ||
            LightStep() ||
            ParticlesStep() ||
            WashStep() ||
            LightingEnd():
        _steps.play(step);
        return Future.value();
      default:
        throw ArgumentError.value(step, 'step', 'not a stage effect step');
    }
  }

  @override
  Future<void> wait(Duration duration) {
    if (duration <= Duration.zero) return Future.value();
    final done = Completer<void>();
    add(TimerComponent(
      period: duration.inMicroseconds / Duration.microsecondsPerSecond,
      removeOnFinish: true,
      onTick: done.complete,
    ));
    return done.future;
  }

  @override
  void onRemove() {
    _removed = true;
    // Release the decoded sprites (native memory) when the stage goes away.
    for (final sprite in _sprites.values) {
      sprite?.image.dispose();
    }
    _sprites.clear();
    _drawings.close();
    effects.dispose();
    super.onRemove();
  }

  @override
  void showCaption(Caption caption) {
    this.caption.value = caption;
    _steps.lineShown();
    _restartCue();
  }

  @override
  void clearCaption() {
    caption.value = null;
    _endCue();
    _steps.lineCleared();
  }

  /// Ends any cue and starts the one for the caption on screen, if any.
  void _restartCue() {
    _endCue();
    final current = caption.value;
    if (current == null) return;
    final style = shownCueStyle;
    final role = current.role;
    if (role == null) {
      vignette.show(style.narratorVignette);
      _lights.speaker((role: null, cue: style.shadeCue(narrator: true)));
      return;
    }
    // A role that is not on stage gets no figure cue (and no spotlight).
    final speaker = _onStage[role];
    if (speaker == null) return;
    speaker
      ..startCue(style)
      ..startTalking(cueMoves: style.moves);
    // The speaker's light (Decision 8): the stage darkens outside it, the others with it.
    _lights.speaker((role: role, cue: style.shadeCue(narrator: false)));
  }

  void _endCue() {
    for (final figure in _onStage.values) {
      figure
        ..endCue()
        ..stopTalking()
        ..setDimmed(false);
    }
    vignette.show(false);
    _lights.speaker(null);
  }

  /// After a role left the stage: if it is the one speaking, its cue ends (a spotlight no longer
  /// dims the others; the narrator's rule doesn't apply to a role).
  void _speakerLeft() {
    final speaker = caption.value?.role;
    if (speaker != null && !_onStage.containsKey(speaker)) _restartCue();
  }

  /// Gives a figure placed while a line plays its part of the cue (the speaker entering during
  /// its own line, or another figure entering under a spotlight).
  void _cueNewFigure(RoleId role, FigureComponent figure) {
    final current = caption.value;
    final speaker = current?.role;
    if (current == null || speaker == null) return;
    // The whole cue now has a figure: the speaker's own part and its light (a figure entering
    // under the spotlight darkens with the stage).
    if (role == speaker) _restartCue();
  }

  /// Where a role told to rest at [at] stands now (stage units): inside the stage opening on
  /// screen, with [figure] by its size (the scene start view's drag ends there too).
  Vector2 restAt(StagePoint at, {FigureComponent? figure}) =>
      _openings.restAt(at, figure: figure);

  /// The figure [role] plays with in this scene.
  FigureRef _figureRefOf(RoleId role) =>
      _sceneFigure[role] ?? _cast[role]?.figure ?? FigureRef(role.value);

  /// How the sprite [role] is played with is drawn.
  SpriteOrientation _orientationFor(RoleId role) {
    final figureRef = _figureRefOf(role);
    return _orientationOf(figureRef, _sprites[figureRef]);
  }

  /// Puts [role] on stage with its scene figure and size.
  FigureComponent _place(RoleId role, Vector2 foot, Facing facing) {
    final figure = _figure(role, foot, facing);
    _addOnStage(role, figure);
    return figure;
  }

  void _addOnStage(RoleId role, FigureComponent figure) {
    _onStage[role] = figure;
    _grade.add(figure);
    _cueNewFigure(role, figure);
  }

  /// A figure for [role] (its scene figure, at its scene size), not yet on stage.
  FigureComponent _figure(RoleId role, Vector2 foot, Facing facing) {
    final member = _cast[role];
    final figureRef = _figureRefOf(role);
    final sprite = _sprites[figureRef];
    final PositionComponent art;
    final Vector2 size;
    if (sprite != null && sprite.srcSize.y > 0) {
      size = Vector2(
          StageGeometry.figureHeight * sprite.srcSize.x / sprite.srcSize.y,
          StageGeometry.figureHeight);
      art = SpriteComponent(sprite: sprite);
    } else {
      size = Vector2(StageGeometry.figureHeight * placeholderAspectRatio,
          StageGeometry.figureHeight);
      art = PlaceholderSprite(
          figure: figureRef, label: member?.name ?? role.value, size: size);
    }
    final scale = _sceneScale[role] ?? 1.0;
    final figure = FigureComponent(
      role: role,
      facing: facing,
      orientation: _orientationOf(figureRef, sprite),
      art: size,
      artComponent: art,
      mouth: sprite == null ? null : _mouths[figureRef],
      position: foot.clone(),
    )
      ..scale.setValues(scale, scale)
      ..reduceMotion = _reduceMotion;
    _shows[figure] = figureRef.id;
    return figure;
  }

  /// The id of the figure each figure component shows.
  final Expando<String> _shows = Expando('shows');
}
