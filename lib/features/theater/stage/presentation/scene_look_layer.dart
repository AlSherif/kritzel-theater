// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:kritzel_theater/features/stories/stories.dart'
    show
        LookId,
        LookIds,
        LookStep,
        RoleId,
        Scene,
        SceneLook,
        StageEffectEnd,
        StageEffectKind,
        StageEffectStep,
        StoryLook,
        StoryMood,
        TimelineStep;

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
///   reduced motion); the `night` and `day` stage effects change the time the same way
///   ([setTime], [endTime]);
/// - [thunder] and [rainbow] play those steps with their variant (the step's, else the scene's
///   pick, else the definition's default: the diagonal lightning);
/// - [playStream] plays a rain, snow or clouds step with its variant.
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
  EffectStyle style = EffectStyle.paper;
  bool reduceMotion = false;

  SceneLook _current = SceneLook.plain;
  LookId? _timeBeforeEffect;

  /// The stream kinds a `rain`, `snow` or `clouds` step plays now: the weather's own stream of
  /// that kind waits until the step's ends.
  final Set<EffectKind> _stepStreams = {};

  static const _streamKinds = {
    StageEffectKind.rain: EffectKind.rain,
    StageEffectKind.snow: EffectKind.snow,
    StageEffectKind.clouds: EffectKind.clouds,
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

  /// The scene's look as changed by its steps so far.
  SceneLook get sceneLook => _current;

  /// Whether a rainbow step plays now.
  bool get rainbowShown => _rainbow?.stopping == false;

  /// Plays looks from [catalog]; [weatherLooks] false is the family's "Weather looks: off"
  /// (Decision 6). A scene already playing changes to its look over [fadeSeconds] (the stage
  /// settings' preview); a show calls it before its first scene.
  void use(LookCatalog catalog,
      {bool weatherLooks = true, double fadeSeconds = 0.6}) {
    _catalog = catalog;
    _weatherLooks = weatherLooks;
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
    _stepStreams.clear();
    _began = true;
    _apply(fadeSeconds: fadeSeconds, streams: true);
  }

  /// Whether [play] plays [step]: a look change, thunder, the rainbow, the night, the day, rain,
  /// snow and clouds (and the ends of thunder and the rainbow).
  bool plays(TimelineStep step) => switch (step) {
        LookStep() => true,
        StageEffectStep(
          kind: StageEffectKind.thunder ||
              StageEffectKind.rainbow ||
              StageEffectKind.night ||
              StageEffectKind.day ||
              StageEffectKind.rain ||
              StageEffectKind.snow ||
              StageEffectKind.clouds
        ) ||
        StageEffectEnd(
          kind: StageEffectKind.thunder || StageEffectKind.rainbow
        ) =>
          true,
        _ => false,
      };

  /// Plays [step] (one [plays] takes) and completes after its duration on the stage clock
  /// ([wait]): a look step its pace, a stage effect its step duration, an end at once.
  /// [effectLook] gives a stage effect step's look (its palette and mood), [boundsOf] a role's
  /// box on the stage (null: not on stage; a targeted effect then only waits).
  Future<void> play(TimelineStep step,
      {required Future<void> Function(Duration) wait,
      required EffectLook Function(StageEffectStep) effectLook,
      required ui.Rect? Function(RoleId) boundsOf}) {
    switch (step) {
      case LookStep(:final pace):
        change(step);
        return wait(pace.duration);
      case StageEffectEnd(:final kind):
        end(kind);
        return Future.value();
      case StageEffectStep(kind: StageEffectKind.thunder):
        thunder(step);
      case StageEffectStep(kind: StageEffectKind.rainbow):
        rainbow(step);
      case StageEffectStep(kind: StageEffectKind.night || StageEffectKind.day):
        final night = step.kind == StageEffectKind.night;
        final time = night ? LookIds.night : LookIds.day;
        if (_catalog.find(DefinitionAxis.time, time.id) == null) {
          // No definition of that time (the empty catalog): the grade can't change it, so the
          // effect keeps its own light.
          effects.play(effectLook(step));
        } else {
          // The grade darkens; the effect keeps only its sky cut-outs.
          effects.play(effectLook(step), light: false);
          setTime(night: night);
        }
      case StageEffectStep(:final target):
        final around = target == null ? null : boundsOf(target);
        if (target == null || around != null) {
          playStream(step, effectLook(step), area: around?.inflate(40));
        }
      default:
        return Future.value();
    }
    return wait(step.stepDuration);
  }

  /// A stage effect's end ([kind] null: every effect), after the stage stopped the ended
  /// effects: the rainbow goes, the time a night or day step changed comes back, and where a
  /// step's rain, snow or clouds ended the scene's weather plays its own again (an end of a
  /// stream only the weather played stops it, as the writer said; ending everything brings
  /// the weather back).
  void end(StageEffectKind? kind) {
    if (kind == null || kind == StageEffectKind.rainbow) endRainbow();
    if (kind == null ||
        kind == StageEffectKind.night ||
        kind == StageEffectKind.day) {
      endTime();
    }
    if (kind == null) {
      _stepStreams.clear();
      _startStreams(_look);
    } else if (_streamKinds[kind] case final stream?
        when _stepStreams.remove(stream)) {
      _startStreams(_look, only: {stream});
    }
  }

  /// Crossfades to the look after [step] over its pace (at once under reduced motion).
  void change(LookStep step) {
    // A look step that sets the time keeps it past a night or day effect's end.
    if (step.time != null) _timeBeforeEffect = null;
    _current = lookAfter(_current, step);
    _apply(
        fadeSeconds: step.pace.duration.inMicroseconds / 1e6,
        streams:
            step.weather != null || step.mood != null || step.season != null);
  }

  /// A `night` ([night] true) or `day` stage effect: the time of day changes to it.
  void setTime({required bool night}) {
    final before = _timeBeforeEffect ?? _current.time;
    change(LookStep(time: night ? LookIds.night : LookIds.day));
    _timeBeforeEffect = before;
  }

  /// The `night` or `day` effect ended: the time it changed goes back.
  void endTime() {
    final before = _timeBeforeEffect;
    if (before == null) return;
    _timeBeforeEffect = null;
    change(LookStep(time: before));
  }

  /// A thunder step: one lightning of its variant.
  void thunder(StageEffectStep step) =>
      _flash(_lightningOf(step.variant), _strengthOf(step.intensity));

  /// A rainbow step: a rainbow of its variant behind the figures until it ends.
  void rainbow(StageEffectStep step) {
    _rainbow?.stop();
    final rainbow = PaperRainbow(
        style: style,
        strength: _strengthOf(step.intensity),
        look: _catalog
            .rainbowOf(stepVariant(_catalog, _look, 'rainbow', step.variant)));
    _rainbow = rainbow;
    back.add(rainbow);
  }

  /// Ends the rainbow step's rainbow.
  void endRainbow() {
    _rainbow?.stop();
    _rainbow = null;
  }

  /// Plays a rain, snow or clouds [step] (its [effect] look) with its variant.
  void playStream(StageEffectStep step, EffectLook effect, {ui.Rect? area}) {
    final catalog = _catalog;
    final kind = step.kind.name;
    _stepStreams.add(_streamKinds[step.kind]!);
    final variant = stepVariant(catalog, _look, kind, step.variant);
    final graded = _look.graded;
    if (step.kind == StageEffectKind.clouds) {
      final c = catalog.cloudsOf(variant);
      effects.play(
          c.colours.isEmpty ? effect : effect.copyWith(palette: c.colours),
          recipe: cloudRecipe(c),
          tint: graded ? c.shade : 0,
          cloudArea: cloudArea(c));
    } else {
      final s = catalog.streamOf(variant);
      effects.play(effect,
          area: area,
          recipe: streamRecipe(effect.kind, s, style),
          tint: graded ? s.tint : 0);
    }
  }

  // --- Applying a look ----------------------------------------------------------------------

  void _apply({required double fadeSeconds, required bool streams}) {
    final catalog = _catalog;
    final next = resolveSceneLook(_current,
        story: _story,
        storyMood: _mood,
        catalog: catalog,
        weatherLooks: _weatherLooks);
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
      ..hatch = style == EffectStyle.crayon ? 1 : 0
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
    return _catalog
        .lightningOf(stepVariant(_catalog, _look, 'lightning', chosen));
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
