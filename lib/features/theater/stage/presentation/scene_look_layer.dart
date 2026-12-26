// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:kritzel_theater/features/stories/stories.dart'
    show LookId, LookStep, Scene, SceneLook, StoryLook, StoryMood;

import '../../effects/effects.dart';
import '../../looks/looks.dart';
import 'stage_tween.dart';

/// One state of the grade: the night's darkness and colour, the combined grade and the sky's.
typedef _GradeFrame = ({
  double darkness,
  int nightColour,
  LookGrade grade,
  SkyGrade sky,
});

/// The scene looks on the stage (plan scene-looks, Decisions 5, 7 and 9): each scene's look
/// from the theater's definitions (`looks`), played through the effects; `TheaterGame` only
/// calls it.
///
/// - [begin] resolves a scene's look ([resolveSceneLook]) and sets the [grade] (the night, the
///   time's sky region, the season, the weather and the mood look over the scenery, the
///   letterbox paper of a drawing and the figures), the weather's clouds, rain or snow, its fog
///   and shimmer, and thunder now and then for a stormy look;
/// - [change] crossfades to a [LookStep]'s look over its pace on the stage clock (at once under
///   reduced motion); a change of light (`transition:*`) changes the time the same way over its
///   own length ([changeTime], [endTime]);
/// - [thunder] and [rainbow] play those effect parts with their variant (the part's, else the
///   scene's pick, else the definition's default: the diagonal lightning);
/// - [playStream] plays a rain, snow or clouds part with its variant, [fog] a fog part.
///
/// `StageEffectPlayer` decides which effect parts come here.
///
/// The stage always plays looks (review "Lighting & looks", F6): until [use] gives the
/// definitions it holds the empty catalog, whose looks are each axis's neutral one and whose
/// variants are the renderers' defaults (ADR-0028's fallbacks).
class SceneLookLayer {
  SceneLookLayer({
    required this.grade,
    required this.effects,
    required void Function(double dx) onShake,
    StoryLook story = StoryLook.plain,
    StoryMood mood = StoryMood.cheerful,
  })  : _onShake = onShake,
        _story = story,
        _mood = mood {
    // The grade is driven by this layer's own fades.
    grade.fadeSeconds = 0;
  }

  /// The grade over the scenery, the effects' back layer and the figures (mounted by the
  /// stage).
  final StageGrade grade;
  final StageEffects effects;
  final void Function(double dx) _onShake;
  final StoryLook _story;
  final StoryMood _mood;

  /// Behind the figures, inside the grade: the rainbow and the back fog.
  final PositionComponent back = PositionComponent(
      size: Vector2(StageGeometry.width, StageGeometry.height), priority: -2);

  /// Over the graded stage, under the effects' front layer: the front fog, the shimmer and the
  /// thunder flashes; it also runs the crossfades and the storm's timer.
  final PositionComponent front = PositionComponent(
      size: Vector2(StageGeometry.width, StageGeometry.height), priority: 30);

  LookCatalog _catalog = LookCatalog.empty();
  bool _weatherLooks = true;

  /// Until [use] gives the story's: the young children's, the safe side (review G1).
  AudienceLimits _limits = AudienceLimits.youngChildren;
  EffectStyle style = EffectStyle.paper;
  bool reduceMotion = false;

  /// The audience limits in use (tests).
  @visibleForTesting
  AudienceLimits get limits => _limits;

  SceneLook _current = SceneLook.plain;
  LookId? _timeBeforeEffect;

  /// The stream kinds a `rain`, `snow` or `clouds` step plays now: the weather's own stream of
  /// that kind waits until the step's ends.
  final Set<EffectKind> _stepStreams = {};

  static const _streamKinds = {
    EffectKind.rain,
    EffectKind.snow,
    EffectKind.clouds
  };
  StageLook _look = StageLook.plain;
  List<DrawingColour> _colours = const [];
  _GradeFrame? _shown;
  StageTween? _fade;
  final List<Component> _parts = [];
  PaperRainbow? _rainbow;
  int _seed = 0;

  /// Seconds between the storm's flashes, and before its first one in a scene.
  static const double stormGap = 11;
  static const double stormFirst = 2;

  /// Whether [use] gave definitions (false: the empty catalog's neutral looks play).
  bool get defined => !_catalog.isEmpty;

  /// The look playing now.
  StageLook get look => _look;

  /// The mood look playing: the scene's, else the story's.
  LookId get moodLook => _current.mood ?? _story.mood;

  /// The scene's look as changed by its steps so far.
  SceneLook get sceneLook => _current;

  /// Whether a rainbow step plays now.
  bool get rainbowShown => _rainbow?.stopping == false;

  /// Plays looks from [catalog]; [weatherLooks] false is the family's "Weather looks: off"
  /// (Decision 6); [limits] are the story's audience's (plan audience-setting: for young
  /// children the gentle variants and a softer flash). A scene already playing changes to its
  /// look over [fadeSeconds] (the stage settings' preview); a show calls it before its first
  /// scene.
  void use(LookCatalog catalog,
      {bool weatherLooks = true,
      required AudienceLimits limits,
      double fadeSeconds = 0.6}) {
    _catalog = catalog;
    _weatherLooks = weatherLooks;
    _limits = limits;
    if (_began) _apply(fadeSeconds: fadeSeconds, streams: true);
  }

  /// Whether a scene has begun.
  bool _began = false;

  /// Starts [scene]'s look: its grade (at once, or over [fadeSeconds] for a pan), its weather
  /// streams, fog, shimmer and storm. [colours] are the scene drawing's main colours (the
  /// night's colour comes from them).
  void begin(Scene scene, List<DrawingColour> colours,
      {double fadeSeconds = 0}) {
    _stopParts();
    _rainbow?.stop();
    _rainbow = null;
    _colours = colours;
    _current = scene.look;
    _timeBeforeEffect = null;
    _timeStep?.removeFromParent();
    _timeStep = null;
    endFog();
    _stepStreams.clear();
    _began = true;
    _apply(fadeSeconds: fadeSeconds, streams: true);
  }

  /// Plays the look step [step] and completes after its pace on the stage clock ([wait]).
  Future<void> play(LookStep step,
      {required Future<void> Function(Duration) wait}) {
    change(step);
    return wait(step.pace.duration);
  }

  /// Whether the catalog defines the time [id] (the empty catalog defines none: a change of
  /// light then plays the night or day effect's own light).
  bool hasTime(LookId id) => _catalog.find(DefinitionAxis.time, id.id) != null;

  /// The stage effect parts' [kinds] ended (null: every effect), after the stage stopped them:
  /// where a step's rain, snow or clouds ended the scene's weather plays its own again (an end
  /// of a stream only the weather played stops it, as the writer said; ending everything brings
  /// the weather back).
  void endStreams(Set<EffectKind>? kinds) {
    if (kinds == null) {
      _stepStreams.clear();
      _startStreams(_look);
      return;
    }
    final restarted = {
      for (final kind in kinds.intersection(_streamKinds))
        if (_stepStreams.remove(kind)) kind,
    };
    if (restarted.isNotEmpty) _startStreams(_look, only: restarted);
  }

  /// Ends what effects played here: the rainbow, a changed time, the effect fog and the
  /// streams (every effect ended).
  void endAll() {
    endRainbow();
    endTime();
    endFog();
    endStreams(null);
  }

  /// Crossfades to the look after [step] over its pace or [seconds] (at once under reduced
  /// motion).
  void change(LookStep step, {double? seconds}) {
    // A look step that sets the time keeps it past a change of light's end, and a change of
    // light still on its way (a sunset towards the night) doesn't overwrite it later.
    if (step.time != null) {
      _timeBeforeEffect = null;
      _timeStep?.removeFromParent();
      _timeStep = null;
    }
    _current = lookAfter(_current, step);
    _apply(
        fadeSeconds: seconds ?? step.pace.duration.inMicroseconds / 1e6,
        streams:
            step.weather != null || step.mood != null || step.season != null);
  }

  /// A change of light (plan effects-round-2, Outcome 5): the time of day changes to [to] over
  /// [seconds] (through [via] first, half the time each: a sunset's colours on the way to the
  /// night), while the scene plays on; its end ([endTime]) brings the earlier time back. At once
  /// under reduced motion.
  void changeTime(LookId to, {LookId? via, double seconds = 2}) {
    final before = _timeBeforeEffect ?? _current.time;
    _timeStep?.removeFromParent();
    _timeStep = null;
    if (via != null && !reduceMotion && seconds > 0) {
      _setTime(via, seconds / 2);
      final next = TimerComponent(
          period: seconds / 2,
          removeOnFinish: true,
          onTick: () {
            _timeStep = null;
            _setTime(to, seconds / 2);
          });
      _timeStep = next;
      front.add(next);
    } else {
      _setTime(to, seconds);
    }
    _timeBeforeEffect = before;
  }

  TimerComponent? _timeStep;

  void _setTime(LookId time, double seconds) {
    _current = lookAfter(_current, LookStep(time: time));
    _apply(fadeSeconds: seconds, streams: false);
  }

  /// A change of light ended (or `lights-on`): the time it changed goes back over [seconds].
  void endTime({double? seconds}) {
    _timeStep?.removeFromParent();
    _timeStep = null;
    final before = _timeBeforeEffect;
    if (before == null) return;
    _timeBeforeEffect = null;
    change(LookStep(time: before), seconds: seconds);
  }

  /// A thunder part: one lightning of [variant] (null: the scene's pick, else the default).
  void thunder(LookId? variant, double strength) =>
      _flash(_lightningOf(variant), _strengthOf(strength));

  /// A lasting thunder part (a thunderstorm): a lightning of [variant] at once and then every
  /// [stormGap] seconds until the returned stop.
  void Function() storm(LookId? variant, double strength) {
    final first = TimerComponent(
        period: 0.4,
        removeOnFinish: true,
        onTick: () => thunder(variant, strength));
    final again = TimerComponent(
        period: stormGap,
        repeat: true,
        onTick: () => thunder(variant, strength));
    front.addAll([first, again]);
    return () {
      first.removeFromParent();
      again.removeFromParent();
    };
  }

  /// A rainbow part: a rainbow of [variant] behind the figures until it ends.
  void rainbow(LookId? variant, double strength) {
    _rainbow?.stop();
    final rainbow = PaperRainbow(
        style: style,
        strength: _strengthOf(strength),
        look: _catalog.rainbowOf(
            stepVariant(_catalog, _look, 'rainbow', variant, limits: _limits)));
    _rainbow = rainbow;
    back.add(rainbow);
  }

  /// Ends the rainbow step's rainbow.
  void endRainbow() {
    _rainbow?.stop();
    _rainbow = null;
  }

  /// Plays a rain, snow or clouds part of [kind] (its [effect] look) with [variant] (null: the
  /// scene's pick, else the renderer's default); [hail] draws a rain stream as bouncing pellets.
  void playStream(EffectKind kind, LookId? variant, EffectLook effect,
      {ui.Rect? area, bool hail = false}) {
    final catalog = _catalog;
    _stepStreams.add(kind);
    final chosen =
        stepVariant(catalog, _look, kind.name, variant, limits: _limits);
    final graded = _look.graded;
    if (kind == EffectKind.clouds) {
      final c = catalog.cloudsOf(chosen);
      effects.play(
          c.colours.isEmpty ? effect : effect.copyWith(palette: c.colours),
          recipe: cloudRecipe(c),
          tint: graded ? c.shade : 0,
          cloudArea: cloudArea(c));
    } else {
      final s = catalog.streamOf(chosen);
      final recipe = streamRecipe(effect.kind, s, style);
      effects.play(effect,
          area: area,
          recipe: hail ? hailRecipe(recipe) : recipe,
          tint: graded ? s.tint : 0);
    }
  }

  /// A fog part: fog behind and in front of the figures of [amount] (0..1) until [endFog].
  void fog(double amount) {
    endFog();
    final night = _look.night;
    _effectFog
      ..add(PaperFog(
          amount: amount,
          style: style,
          reduceMotion: reduceMotion,
          seed: _seed++))
      ..add(PaperFog(
          amount: amount,
          colour: night ? 0xFF7D879C : 0xFFE4E7EB,
          style: style,
          front: true,
          reduceMotion: reduceMotion,
          seed: _seed++));
    back.add(_effectFog.first);
    front.add(_effectFog.last);
  }

  final List<PaperFog> _effectFog = [];

  /// Ends the fog part's fog.
  void endFog() {
    for (final f in _effectFog) {
      f.stop();
    }
    _effectFog.clear();
  }

  // --- Applying a look ----------------------------------------------------------------------

  void _apply({required double fadeSeconds, required bool streams}) {
    final catalog = _catalog;
    final next = resolveSceneLook(_current,
        story: _story,
        storyMood: _mood,
        catalog: catalog,
        weatherLooks: _weatherLooks,
        limits: _limits);
    final previous = _look;
    _look = next;
    _fadeGrade(_frameOf(next), reduceMotion ? 0 : fadeSeconds);
    if (streams) _startStreams(next);
    _startExtras(previous, next, restart: streams);
  }

  _GradeFrame _frameOf(StageLook l) => (
        darkness: l.darkness,
        nightColour: nightTone(
            l.nightColour ??
                effectPalette(EffectKind.night, _colours, mood: l.motion).first,
            l.nightStrength),
        grade: l.grade,
        sky: l.sky,
      );

  void _fadeGrade(_GradeFrame to, double seconds) {
    _fade?.removeFromParent();
    _fade = null;
    final from = _shown;
    if (from == null || seconds <= 0) {
      _setGrade(to);
      return;
    }
    final tween = StageTween(
      seconds: seconds,
      onProgress: (t) {
        final e = Curves.easeInOut.transform(t);
        _setGrade((
          darkness: from.darkness + (to.darkness - from.darkness) * e,
          nightColour: lerpArgb(from.nightColour, to.nightColour, e),
          grade: LookGrade.lerp(from.grade, to.grade, e),
          sky: SkyGrade.lerp(from.sky, to.sky, e),
        ));
      },
    );
    _fade = tween;
    front.add(tween);
  }

  void _setGrade(_GradeFrame f) {
    _shown = f;
    grade
      ..nightColour = f.nightColour
      ..darknessTarget = f.darkness
      ..curve = 0.7
      ..stageLevelTarget = f.grade.level
      ..saturationTarget = f.grade.saturation
      ..contrastTarget = f.grade.contrast
      ..tint = f.grade.tint
      ..tintTarget = f.grade.tintAmount
      ..look = f.grade
      ..sky = f.sky;
  }

  /// The weather's clouds, rain and snow for the whole scene ([only] those kinds), each
  /// restarted with the look's variant and counts; a kind a step plays now keeps the step's.
  void _startStreams(StageLook l, {Set<EffectKind>? only}) {
    bool restarts(EffectKind kind) =>
        (only == null || only.contains(kind)) && !_stepStreams.contains(kind);
    for (final kind in [EffectKind.clouds, EffectKind.rain, EffectKind.snow]) {
      if (restarts(kind)) effects.stop(kind);
    }
    EffectLook base(EffectKind kind, List<int> palette) => EffectLook(
        kind: kind,
        intensity: 1,
        mood: l.motion,
        style: style,
        palette: palette.isEmpty
            ? effectPalette(kind, _colours, mood: l.motion)
            : palette);
    if (l.clouds case final c? when restarts(EffectKind.clouds)) {
      effects.play(base(EffectKind.clouds, c.colours),
          recipe: cloudRecipe(c), tint: l.cloudTint, cloudArea: cloudArea(c));
    }
    for (final (kind, stream) in [
      (EffectKind.rain, l.rain),
      (EffectKind.snow, l.snow),
    ]) {
      if (stream == null || !restarts(kind)) continue;
      effects.play(base(kind, const []),
          recipe: streamRecipe(kind, stream, style), tint: stream.tint);
    }
  }

  /// The fog, the shimmer and the storm of [next] (kept when they don't change).
  void _startExtras(StageLook previous, StageLook next,
      {required bool restart}) {
    final same = !restart &&
        previous.fog == next.fog &&
        previous.shimmer == next.shimmer &&
        previous.thunder == next.thunder &&
        previous.night == next.night;
    if (same && _parts.isNotEmpty) return;
    _stopParts();
    if (next.fog > 0) {
      _part(
          back,
          PaperFog(
              amount: next.fog,
              style: style,
              reduceMotion: reduceMotion,
              seed: _seed++));
      _part(
          front,
          PaperFog(
              amount: next.fog,
              colour: next.night ? 0xFF7D879C : 0xFFE4E7EB,
              style: style,
              front: true,
              reduceMotion: reduceMotion,
              seed: _seed++));
    }
    if (next.shimmer > 0) {
      _part(
          front,
          GoldenShimmer(
              amount: next.shimmer, style: style, reduceMotion: reduceMotion));
    }
    if (next.thunder) {
      _part(
          front,
          TimerComponent(
              period: stormFirst,
              removeOnFinish: true,
              onTick: () => _flash(_look.lightning, LightStrength.normal)));
      _part(
          front,
          TimerComponent(
              period: stormGap,
              repeat: true,
              onTick: () => _flash(_look.lightning, LightStrength.normal)));
    }
  }

  void _part(PositionComponent layer, Component c) {
    layer.add(c);
    _parts.add(c);
  }

  void _stopParts() {
    for (final c in _parts) {
      if (c is Fading) {
        c.stop();
      } else {
        c.removeFromParent();
      }
    }
    _parts.clear();
  }

  LightningLook _lightningOf(LookId? chosen) {
    return _limits.lightning(_catalog.lightningOf(
        stepVariant(_catalog, _look, 'lightning', chosen, limits: _limits)));
  }

  void _flash(LightningLook lightning, LightStrength strength) {
    front.add(ThunderFlash(
      strength: strength,
      style: style,
      reduceMotion: reduceMotion,
      lightning: lightning,
      seed: _seed++,
      bolt: ui.Offset(
          StageGeometry.width * (lightning.angleDeg >= 0 ? 0.42 : 0.66), 20),
      onShake: _onShake,
    ));
  }

  static LightStrength _strengthOf(double intensity) => intensity < 0.45
      ? LightStrength.soft
      : intensity < 0.8
          ? LightStrength.normal
          : LightStrength.strong;

  /// The playing look's thunder flashes (for tests).
  Iterable<ThunderFlash> get flashes =>
      front.children.whereType<ThunderFlash>();

  /// The fog, shimmer and storm parts of the scene now (for tests).
  List<Component> get parts => List.unmodifiable(_parts);

  /// The rainbow playing now (for tests).
  PaperRainbow? get shownRainbow => _rainbow;
}
