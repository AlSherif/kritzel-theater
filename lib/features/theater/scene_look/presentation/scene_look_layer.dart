// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show LookId, LookStep, Scene, SceneLook, SkyBodies, StoryLook, StoryMood;

import '../../effects/effects.dart';
import '../../looks/looks.dart';
import '../../particles/particles.dart';
import '../../weather/weather.dart';
import '../domain/stage_cloud.dart';

/// One state of the grade: the scene's light rig and the season's and mood look's grade.
typedef _GradeFrame = ({LightRig rig, LookGrade grade});

/// The scene looks on the stage (plan scene-looks, Decisions 5, 7 and 9): each scene's look
/// from the theater's definitions (`looks`), played through the effects; `TheaterGame` only
/// calls it.
///
/// - [begin] resolves a scene's look ([resolveSceneLook]) and sets the [grade] (the scene's
///   light rig, ADR-0036, and the season's and mood look's colours over the scenery, the
///   letterbox paper of a drawing and the figures), the weather's clouds, rain or snow, and
///   thunder now and then for a stormy look; it is the rig's one writer ([rig]: the rig shown
///   now, which the cast shadows and the probe read);
/// - [change] crossfades to a [LookStep]'s look over its pace on the stage clock (at once under
///   reduced motion); a change of light (`transition:*`) travels to its time through the times
///   of the day between ([changeTime], plan light-rig: the key moves along the sun's arc), and
///   its end brings the earlier time back ([endTime]);
/// - [thunder] and [rainbow] play those effect parts with their variant (the part's, else the
///   scene's pick, else the definition's default: the diagonal lightning);
/// - [playStream] plays a rain, snow or clouds part with its variant, [fog] a fog part;
/// - [cloudWeather] says what the weather does to the drawn clouds now (plan drawn-clouds).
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
    front.add(_LayerClock((dt) => _clock += dt));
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

  /// Until [use] gives the story's: the little ones', the safe side (review G1).
  AudienceLimits _limits = AudienceLimits.youngChildren;
  bool reduceMotion = false;

  /// The audience limits in use (the light effects' lightning flash keeps within them).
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
  LightBow? _rainbow;
  _RainbowBoost? _boost;

  /// Whether this scene's bow by itself has come (once per scene).
  bool _autoBowHad = false;

  /// Whether the weather's own rain falls now (its end may bring a bow by itself).
  bool _weatherRain = false;

  /// The drawn rainbow shown now (the lights' `drawnRainbow`; the host wires it): then no bow of
  /// light is drawn, the drawn one's glow rises instead.
  ui.Rect? Function() drawnRainbow = () => null;

  /// Gives the drawn rainbows' glow a factor (the lights' `rainbowBoost`; the host wires it).
  void Function(double boost) setRainbowBoost = _noBoost;
  static void _noBoost(double _) {}
  int _seed = 0;

  /// Seconds between the storm's flashes, and before its first one in a scene.
  static const double stormGap = 11;
  static const double stormFirst = 2;

  /// Whether [use] gave definitions (false: the empty catalog's neutral looks play).
  bool get defined => !_catalog.isEmpty;

  /// The look playing now.
  StageLook get look => _look;

  /// The light rig shown now (eased; a change of time on its way): what the grade draws, the
  /// cast shadows' key and the probe's rig.
  LightRig get rig => _shown?.rig ?? LightRig.asDrawn;

  /// The mood look playing: the scene's, else the story's.
  LookId get moodLook => _current.mood ?? _story.mood;

  /// The scene's look as changed by its steps so far.
  SceneLook get sceneLook => _current;

  /// Whether a rainbow plays now: a bow of light (a step's or one by itself after rain) or a
  /// drawn rainbow's raised glow.
  bool get rainbowShown =>
      _rainbow?.stopping == false || _boost?.stopping == false;

  /// The rainbow now for the probe (plan weather-renderers): whether a drawn rainbow's glow is
  /// raised, the bow's strength (the drawn one's glow factor while raised; 0: none), how many
  /// bows it draws and the glints drawn in the last frame.
  ({bool drawn, double strength, int bows, int glints}) get rainbowState {
    final bow = _rainbow, boost = _boost;
    if (boost != null && !boost.stopping) {
      return (drawn: true, strength: boost.value, bows: 0, glints: 0);
    }
    if (bow == null || bow.stopping) {
      return (drawn: false, strength: 0, bows: 0, glints: 0);
    }
    return (
      drawn: false,
      strength: bow.strength,
      bows: bow.bows,
      glints: bow.glints
    );
  }

  /// Whether a change of time is on its way (the drawn sun or moon travels then; plan
  /// light-sources-and-shapes).
  bool get journeying => _journey != null;

  /// Plays looks from [catalog]; [weatherLooks] false is the family's "Weather looks: off"
  /// (Decision 6); [limits] are the story's audience's (plan audience-setting: for the
  /// little ones the gentle variants and a softer flash). A scene already playing changes to its
  /// look over [fadeSeconds] (the stage settings' preview); a show calls it before its first
  /// scene. Every rainbow ramp a scene may ask for is built here, before the show (plan
  /// weather-renderers: a bow's first use builds nothing).
  void use(LookCatalog catalog,
      {bool weatherLooks = true,
      required AudienceLimits limits,
      double fadeSeconds = 0.6}) {
    final journey = _journey;
    _catalog = catalog;
    _weatherLooks = weatherLooks;
    _limits = limits;
    _warmRainbows(catalog);
    if (!_began) return;
    if (journey != null) {
      // A change of time on its way travels on to its last time under the new settings.
      _startStreams(_resolve());
      _journeyAlong(journey.path.sublist(journey.leg), journey.left);
      return;
    }
    _apply(fadeSeconds: fadeSeconds, streams: true);
  }

  /// Builds every rainbow ramp of [catalog] in the effects' [BowRamps]: each variant's bow (the
  /// renderer's default without one) and each as the bow by itself after rain.
  void _warmRainbows(LookCatalog catalog) {
    final variants = catalog.variantIds('rainbow');
    final bows = [
      for (final id in variants)
        catalog.rainbowOf(catalog.variant('rainbow', id)),
      if (variants.isEmpty) BowLook.bright,
    ];
    final afterRain = {
      for (final id in catalog.ids(DefinitionAxis.weather))
        if (catalog.weather(id, night: false).afterRain case final a?) a,
    };
    effects.ramps.warm([
      ...bows,
      for (final bow in bows)
        for (final a in afterRain) bow.byItself(a),
    ]);
  }

  /// Whether a scene has begun.
  bool _began = false;

  /// Starts [scene]'s look: its grade (at once, or over [fadeSeconds] for a pan), its weather
  /// streams, fog, shimmer and storm. [colours] are the scene drawing's main colours (the
  /// night's colour comes from them).
  void begin(Scene scene, List<DrawingColour> colours,
      {double fadeSeconds = 0}) {
    _stopParts();
    endRainbow();
    _autoBowHad = false;
    _weatherRain = false;
    _colours = colours;
    _current = scene.look;
    _timeBeforeEffect = null;
    endFog();
    _stepStreams.clear();
    _stepClouds.clear();
    _cancelCloudEnd();
    _stepCloudBand = 0;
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
    if (kinds == null || kinds.contains(EffectKind.clouds)) {
      _cancelCloudEnd();
      _stepCloudBand = 0;
      _easeCloudBand();
    }
    if (kinds == null) {
      final rained = _stepStreams.contains(EffectKind.rain);
      _stepStreams.clear();
      _stepClouds.clear();
      _startStreams(_look);
      if (rained && _look.rain == null) _afterRain(_look);
      return;
    }
    kinds.forEach(_stepClouds.remove);
    final restarted = {
      for (final kind in kinds.intersection(_streamKinds))
        if (_stepStreams.remove(kind)) kind,
    };
    if (restarted.isNotEmpty) _startStreams(_look, only: restarted);
    // A step's rain ended into a dry weather: a bow may come by itself.
    if (restarted.contains(EffectKind.rain) && _look.rain == null) {
      _afterRain(_look);
    }
  }

  /// What a rain, snow or clouds step playing now does to the drawn clouds, by its kind.
  final Map<EffectKind, CloudHold> _stepClouds = {};

  /// The drawn clouds' values of the scene weather [id] (`weathers.json`'s `cloudDark` and
  /// `cloudDrift`).
  CloudHold _cloudHoldOf(String id) {
    final w = _catalog.weather(id, night: false);
    return (dark: w.cloudDark, drift: w.cloudDrift);
  }

  /// What the weather does to the drawn clouds now (plan drawn-clouds): the scene weather's
  /// values while its clouds, rain or snow play, a rain, snow or clouds step's while it plays,
  /// and a wind's (`weather:wind`, a storm's wind) in its direction; the larger of each. A scene
  /// played as drawn (`SkyBodies.asDrawn`) keeps them still and undarkened; reduced motion
  /// keeps them still.
  CloudWeather get cloudWeather {
    if (_current.skyBodies == SkyBodies.asDrawn) return CloudWeather.still;
    final playing = effects.playing;
    final wind = effects.lookOf(EffectKind.wind);
    // The darkening follows the grade, as the scene weather's does ("Weather looks: off").
    final graded = _look.graded;
    return CloudWeather.of([
      // Only while the scene weather's own streams play, not a step's.
      if (playing
          .any((k) => _streamKinds.contains(k) && !_stepStreams.contains(k)))
        (dark: _look.cloudDark, drift: _look.cloudDrift),
      for (final MapEntry(:key, :value) in _stepClouds.entries)
        if (playing.contains(key))
          (dark: graded ? value.dark : 0.0, drift: value.drift),
      if (wind != null)
        cloudHoldOfStep('wind',
            strength: wind.intensity, weather: _cloudHoldOf),
    ], directionDeg: wind?.directionDeg, reduceMotion: reduceMotion);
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
    if (step.time != null) _timeBeforeEffect = null;
    final journey = step.time == null ? _journey : null;
    _current = lookAfter(_current, step);
    if (journey != null) {
      // A change of time on its way travels on, in the step's mood, season or weather.
      if (step.weather != null || step.mood != null || step.season != null) {
        _startStreams(_resolve());
      }
      _journeyAlong(journey.path.sublist(journey.leg), journey.left);
      return;
    }
    _apply(
        fadeSeconds: seconds ?? step.pace.duration.inMicroseconds / 1e6,
        streams:
            step.weather != null || step.mood != null || step.season != null);
  }

  /// A change of light (plan effects-round-2, Outcome 5; plan light-rig, "The moving sun"): the
  /// time of day changes to [to] over [seconds] (through [via] first: a sunset on the way to the
  /// night), while the scene plays on, travelling through every time of the day whose order
  /// lies between, forward in the day ([timePath]), so the key moves along the sun's arc and the
  /// cast shadows swing with it; its end ([endTime]) brings the earlier time back. Under reduced
  /// motion a cross-fade to [to] over the same time, without travelling.
  void changeTime(LookId to, {LookId? via, double seconds = 2}) {
    final before = _timeBeforeEffect ?? _current.time;
    final from = _current.time;
    _journeyAlong(
        reduceMotion
            ? [to]
            : [
                if (via != null)
                  // A [via] behind the scene's time (a sunrise in a day scene, a sunset at
                  // night) is reached by a fade, never by a run round the clock.
                  ...(_ahead(from, via, to) ? timePath(from, via) : [via]),
                ...timePath(via ?? from, to),
              ],
        seconds);
    _timeBeforeEffect = before;
  }

  /// Whether [via] lies after [from] and before [to] in the day's order (a time without an
  /// order never does, nor any when [to] is [from]'s time again).
  bool _ahead(LookId from, LookId via, LookId to) {
    final a = catalogOrder(from), v = catalogOrder(via), b = catalogOrder(to);
    if (a == null || v == null || b == null || v == a) return false;
    double ahead(double o) => (o - a) % 1;
    return b != a && ahead(v) < ahead(b);
  }

  /// A change of time on its way: the times still ahead ([path], from [leg]) and the stage
  /// seconds [left]; null when none travels.
  ({List<LookId> path, int leg, double left})? _journey;

  /// Travels through [path] over [seconds] from the rig shown now. Each leg's time is the
  /// scene's time while the key travels toward it: the sky bodies, the probe and a later look
  /// step see the time on the way.
  void _journeyAlong(List<LookId> path, double seconds) {
    final base = _current;
    final looks = [
      for (final id in path) _resolve(lookAfter(base, LookStep(time: id)))
    ];
    void enter(int leg) {
      _current = lookAfter(_current, LookStep(time: path[leg]));
      final previous = _look;
      _look = looks[leg];
      _startExtras(previous, _look, restart: false);
    }

    enter(0);
    _travel([for (final l in looks) _frameOf(l)],
        [for (final id in path) catalogOrder(id)], seconds,
        onLeg: enter,
        onProgress: (leg, left) =>
            _journey = left <= 0 ? null : (path: path, leg: leg, left: left));
  }

  /// The times a change of time from [from] to [to] passes, [to] last (plan light-rig, Decision
  /// 3): every time of the day ([LookCatalog.timesOfDay]) whose order lies after [from]'s and
  /// before [to]'s, forward in the day (past midnight from a night to a morning). A time without
  /// an order (a dark room) or the same order goes straight.
  List<LookId> timePath(LookId from, LookId to) {
    final a = catalogOrder(from), b = catalogOrder(to);
    if (a == null || b == null || a == b) return [to];
    double ahead(double o) => (o - a) % 1;
    final span = ahead(b);
    final between = [
      for (final t in _catalog.timesOfDay)
        if (ahead(t.order) > 0 && ahead(t.order) < span) t
    ]..sort((x, y) => ahead(x.order).compareTo(ahead(y.order)));
    return [for (final t in between) LookId(t.id), to];
  }

  /// The order in the day of the time [id] (null: none, or no definition).
  double? catalogOrder(LookId? id) =>
      id == null ? null : _catalog.time(id.id).look.order;

  /// Plays [frames] one after another over [seconds] (the first from the rig shown now), each
  /// leg's share by how far it goes in the day ([orders]; equal shares without them), eased at
  /// the ends only, so the sun travels without stopping at each time.
  void _travel(List<_GradeFrame> frames, List<double?> orders, double seconds,
      {void Function(int leg)? onLeg,
      void Function(int leg, double left)? onProgress}) {
    _fade?.removeFromParent();
    _fade = null;
    _journey = null;
    final start = _shown;
    if (start == null || seconds <= 0) {
      for (var leg = 1; leg < frames.length; leg++) {
        onLeg?.call(leg);
      }
      _shownOrder = orders.last ?? _shownOrder;
      _setGrade(frames.last);
      return;
    }
    final stops = [start, ...frames];
    final weights = <double>[];
    double? last = _shownOrder;
    for (final o in orders) {
      weights
          .add(last == null || o == null ? 1 : math.max(0.02, (o - last) % 1));
      last = o ?? last;
    }
    final total = weights.fold<double>(0, (a, b) => a + b);
    var entered = 0;
    final tween = StageTween(
      seconds: seconds,
      onProgress: (t) {
        final e = Curves.easeInOut.transform(t) * total;
        var acc = 0.0;
        var leg = 0;
        while (leg < weights.length - 1 && acc + weights[leg] < e) {
          acc += weights[leg];
          leg++;
        }
        final u = weights[leg] <= 0
            ? 1.0
            : ((e - acc) / weights[leg]).clamp(0.0, 1.0);
        while (entered < leg) {
          _shownOrder = orders[entered] ?? _shownOrder;
          onLeg?.call(++entered);
        }
        if (t >= 1) _shownOrder = orders.last ?? _shownOrder;
        onProgress?.call(entered, seconds * (1 - t));
        final a = stops[leg], b = stops[leg + 1];
        _setGrade((
          rig: mixRigs(a.rig, b.rig, u),
          grade: LookGrade.lerp(a.grade, b.grade, u),
        ));
      },
    );
    _fade = tween;
    front.add(tween);
  }

  double? _shownOrder;

  /// A change of light ended (or `lights-on`): the time it changed goes back over [seconds].
  void endTime({double? seconds}) {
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
      _cancelWaitingBolt();
    };
  }

  /// A rainbow part: a bow of light of [variant] behind the figures until it ends, at the
  /// variant's strength (a requested bow is what the scene is about; the part's [strength] is
  /// not applied). Where the scene shows a drawn rainbow ([drawnRainbow]) no bow is drawn: the
  /// drawn one's glow rises to 1.6 times, with the bloom and the slow shimmer, until it ends.
  void rainbow(LookId? variant, double strength) {
    endRainbow();
    final look = _catalog.rainbowOf(
        stepVariant(_catalog, _look, 'rainbow', variant, limits: _limits));
    if (drawnRainbow() != null) {
      final boost = _RainbowBoost(look,
          reduceMotion: reduceMotion, onBoost: (v) => setRainbowBoost(v));
      _boost = boost;
      front.add(boost);
      return;
    }
    _mountBow(look);
  }

  void _mountBow(BowLook look, {double? seconds}) {
    final bow = LightBow(
      look: look,
      atlas: effects.atlas,
      ramps: effects.ramps,
      // The shown rig: a drawn sun's arc places the bow (plan light-sources-and-shapes).
      rig: () => grade.shownRig,
      picture: () => grade.picture,
      detail: effects.detail,
      reduceMotion: reduceMotion,
      seconds: seconds,
      budget: effects.budget,
    );
    _rainbow = bow;
    back.add(bow);
  }

  /// Rain ended into [l]'s weather: the bow by itself, once per scene, when [afterRainBow] says
  /// so (a dry weather with `afterRain`, a low sun, outdoors, no drawn rainbow), for 8 s at its
  /// fainter strength with the main bow only.
  void _afterRain(StageLook l) {
    final strength = afterRainBow(
      rainEnded: true,
      afterRain: l.afterRain,
      time: l.timeLook,
      key: switch (((l.rig ?? rig).key, grade.drawnArc)) {
        (final key, final arc?) when key.strength > 0 => key.copyWith(arc: arc),
        (final key, _) => key,
      },
      indoors: grade.indoors,
      hadOne: _autoBowHad,
      drawn: drawnRainbow() != null,
    );
    if (strength == null || rainbowShown) return;
    _autoBowHad = true;
    _mountBow(l.rainbow.byItself(strength), seconds: bowByItselfSeconds);
  }

  /// Ends the rainbow step's rainbow (it fades out over 2.5 s).
  void endRainbow() {
    _rainbow?.stop();
    _rainbow = null;
    _boost?.stop();
    _boost = null;
  }

  /// Plays a rain, snow or clouds part of [kind] (its [effect] look) with [variant] (null: the
  /// scene's pick, else the renderer's default); [hail] plays a rain stream as bouncing pellets.
  /// Clouds draw nothing (plan weather-renderers): the top of the sky darkens by the variant
  /// ([CloudLook.skyBand]) until the part ends ([endStreams]).
  void playStream(EffectKind kind, LookId? variant, EffectLook effect,
      {ui.Rect? area, bool hail = false}) {
    final catalog = _catalog;
    _stepStreams.add(kind);
    final chosen =
        stepVariant(catalog, _look, kind.name, variant, limits: _limits);
    _stepClouds[kind] = cloudHoldOfStep(
        kind == EffectKind.rain && hail ? 'hail' : kind.name,
        variant: chosen?.id,
        strength: effect.intensity,
        weather: _cloudHoldOf);
    final graded = _look.graded;
    if (kind == EffectKind.clouds) {
      effects.play(effect);
      _stepCloudBand =
          catalog.cloudsOf(chosen).skyBand * effect.intensity.clamp(0.4, 1.0);
      _easeCloudBand();
      // A part with a length lets the sky go after it, as the effect's own timer ends it.
      _cancelCloudEnd();
      if (effect.duration case final length?) {
        final end = TimerComponent(
            period: length.inMicroseconds / Duration.microsecondsPerSecond,
            removeOnFinish: true,
            onTick: () {
              _cloudEnd = null;
              _stepCloudBand = 0;
              _easeCloudBand();
            });
        _cloudEnd = end;
        front.add(end);
      }
    } else {
      final s = catalog.streamOf(chosen);
      effects.play(effect,
          area: area,
          recipe: _recipeOf(kind, s, hail: hail),
          tint: graded ? s.tint : 0);
    }
  }

  static LitRecipe _recipeOf(EffectKind kind, StreamLook s,
          {bool hail = false}) =>
      kind == EffectKind.snow
          ? LitRecipes.snow(s)
          : hail
              ? LitRecipes.hail(s)
              : LitRecipes.rain(s);

  /// The darker top of the sky a clouds step asks for, and the weather's clouds'.
  double _stepCloudBand = 0, _weatherCloudBand = 0;
  StageTween? _cloudFade;

  /// Ends a clouds part with a length ([playStream]).
  TimerComponent? _cloudEnd;

  void _cancelCloudEnd() {
    _cloudEnd?.removeFromParent();
    _cloudEnd = null;
  }

  /// Eases the grade's cloud band to the larger of the step's and the weather's (1.5 s; at once
  /// under reduced motion).
  void _easeCloudBand() {
    final to = math.max(_stepCloudBand, _weatherCloudBand);
    _cloudFade?.removeFromParent();
    _cloudFade = null;
    final from = grade.cloudBand;
    if (reduceMotion || (to - from).abs() < 0.001) {
      grade.cloudBand = to;
      return;
    }
    final tween = StageTween(
        seconds: 1.5,
        onProgress: (t) => grade.cloudBand =
            from + (to - from) * Curves.easeInOut.transform(t));
    _cloudFade = tween;
    front.add(tween);
  }

  /// A fog part: a veil over the picture (the grade's, thicker at the top) and a few large soft
  /// drifts of light in front of the figures, of [amount] (0..1), until [endFog].
  void fog(double amount) {
    endFog();
    _fogFade(amount.clamp(0.0, 1.0));
    if (_effectFog == null) {
      final drifts = effects.lit(LitRecipes.fog(amount),
          area: effects.pictureOf(), intensity: 1, seed: _seed++);
      _effectFog = drifts;
      effects.front.add(drifts);
    }
  }

  LitParticles? _effectFog;
  StageTween? _fogTween;

  void _fogFade(double to) {
    _fogTween?.removeFromParent();
    _fogTween = null;
    final from = grade.effectFog;
    if (reduceMotion) {
      grade.effectFog = to;
      return;
    }
    final tween = StageTween(
        seconds: 2,
        onProgress: (t) => grade.effectFog =
            from + (to - from) * Curves.easeInOut.transform(t));
    _fogTween = tween;
    front.add(tween);
  }

  /// Ends the fog part's fog.
  void endFog() {
    _effectFog?.stop();
    _effectFog = null;
    if (grade.effectFog > 0.001 || _fogTween != null) _fogFade(0);
  }

  /// Whether a fog part plays now (for tests and the probe).
  bool get fogShown => _effectFog != null;

  // --- Applying a look ----------------------------------------------------------------------

  StageLook _resolve([SceneLook? scene]) => resolveSceneLook(scene ?? _current,
      story: _story,
      storyMood: _mood,
      catalog: _catalog,
      weatherLooks: _weatherLooks,
      limits: _limits);

  void _apply({required double fadeSeconds, required bool streams}) {
    final next = _resolve();
    final previous = _look;
    _look = next;
    _shownOrder = next.timeLook.order;
    _fadeGrade(_frameOf(next), reduceMotion ? 0 : fadeSeconds);
    if (streams) _startStreams(next);
    _startExtras(previous, next, restart: streams);
  }

  _GradeFrame _frameOf(StageLook l) =>
      (rig: l.rig ?? LightRig.asDrawn, grade: l.grade);

  void _fadeGrade(_GradeFrame to, double seconds) {
    _fade?.removeFromParent();
    _fade = null;
    _journey = null;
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
          rig: mixRigs(from.rig, to.rig, e),
          grade: LookGrade.lerp(from.grade, to.grade, e),
        ));
      },
    );
    _fade = tween;
    front.add(tween);
  }

  void _setGrade(_GradeFrame f) {
    _shown = f;
    grade
      ..rig = f.rig
      ..look = f.grade;
    // The weather's particles take the rig's light (plan weather-renderers).
    effects.light = ParticleLight.of(f.rig);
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
        palette: palette.isEmpty
            ? effectPalette(kind, _colours, mood: l.motion)
            : palette);
    if (restarts(EffectKind.clouds)) {
      // The weather's clouds draw nothing: the top of the sky darkens by their variant.
      final c = l.clouds;
      if (c != null) effects.play(base(EffectKind.clouds, c.colours));
      _weatherCloudBand = c != null && l.graded ? c.skyBand : 0;
      _easeCloudBand();
    }
    if (restarts(EffectKind.rain)) {
      final was = _weatherRain;
      _weatherRain = l.rain != null;
      // The weather's rain ended (a look step to a dry weather): a bow may come by itself.
      if (was && !_weatherRain) _afterRain(l);
    }
    for (final (kind, stream) in [
      (EffectKind.rain, l.rain),
      (EffectKind.snow, l.snow),
    ]) {
      if (stream == null || !restarts(kind)) continue;
      effects.play(base(kind, const []),
          recipe: _recipeOf(kind, stream), tint: stream.tint);
    }
  }

  /// The storm of [next] (kept when it doesn't change). The weather's fog is the rig's veil
  /// and its warm light the key's edge glow (plan light-rig): no overlay of their own.
  void _startExtras(StageLook previous, StageLook next,
      {required bool restart}) {
    final same = !restart && previous.thunder == next.thunder;
    if (same && _parts.isNotEmpty) return;
    _stopParts();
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
    // A bolt held back by the gap belongs to the storm that asked for it.
    _cancelWaitingBolt();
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

  /// The stage time of the last bolt (null: none yet): bolts keep [ThunderRules.boltGapSeconds]
  /// apart.
  double? _lastBolt;
  double _clock = 0;

  void _flash(LightningLook lightning, LightStrength strength) {
    if (!ThunderRules.mayStrike(_lastBolt, _clock)) {
      // Too soon after the last bolt: it strikes once the gap has passed (not dropped), and a
      // later one waiting replaces it.
      _waitingBolt?.removeFromParent();
      final wait = TimerComponent(
          period: ThunderRules.boltGapSeconds - (_clock - _lastBolt!) + 0.01,
          removeOnFinish: true,
          onTick: () {
            _waitingBolt = null;
            _flash(lightning, strength);
          });
      _waitingBolt = wait;
      front.add(wait);
      return;
    }
    _lastBolt = _clock;
    late final ThunderFlash flash;
    flash = ThunderFlash(
      strength: strength,
      reduceMotion: reduceMotion,
      lightning: lightning,
      picture: grade.picture,
      detail: effects.detail,
      seed: _seed++,
      onShake: _onShake,
      onFlash: (value) {
        // The brightest flash playing lights the stage (two may overlap at their ends).
        _boltFlashes[flash] = value;
        if (value <= 0) _boltFlashes.remove(flash);
        grade.boltFlash = _boltFlashes.values.fold(0.0, math.max);
      },
    );
    front.add(flash);
  }

  final Map<ThunderFlash, double> _boltFlashes = {};
  TimerComponent? _waitingBolt;

  void _cancelWaitingBolt() {
    _waitingBolt?.removeFromParent();
    _waitingBolt = null;
  }

  static LightStrength _strengthOf(double intensity) => intensity < 0.45
      ? LightStrength.soft
      : intensity < 0.8
          ? LightStrength.normal
          : LightStrength.strong;

  /// The thunder flashes playing now (for tests and the probe).
  Iterable<ThunderFlash> get flashes =>
      front.children.whereType<ThunderFlash>();

  /// The storm parts of the scene now (for tests).
  List<Component> get parts => List.unmodifiable(_parts);

  /// The bow of light playing now (for tests).
  LightBow? get shownRainbow => _rainbow;

  /// The drawn rainbow's raised glow playing now (for tests).
  double? get rainbowBoost => _boost?.value;
}

/// Runs the layer's stage clock (the bolts' gap).
class _LayerClock extends Component {
  _LayerClock(this.onTick);

  final void Function(double dt) onTick;

  @override
  void update(double dt) => onTick(dt);
}

/// A drawn rainbow's glow raised while a story's rainbow plays (plan weather-renderers,
/// Decision 11): 1.6 times, swelling with the look's bloom as a bow would (to 2.4 times with
/// the default 1.5) and settling, with the slow shimmer; after [stop] it eases back to 1 over
/// 2.5 s and removes itself. Under [reduceMotion]: a plain rise, no swell, no shimmer.
class _RainbowBoost extends Component {
  _RainbowBoost(this.look, {required this.reduceMotion, required this.onBoost});

  final BowLook look;
  final bool reduceMotion;
  final void Function(double boost) onBoost;

  /// The factor on the glow now.
  double value = 1;
  double _t = 0, _out = 0, _from = 1;
  bool stopping = false;

  void stop() {
    stopping = true;
    _from = value;
  }

  @override
  void update(double dt) {
    _t += dt;
    if (stopping) {
      _out += dt;
      final k = (_out / bowFadeOutSeconds).clamp(0.0, 1.0);
      value = _from + (1 - _from) * k;
      onBoost(value);
      if (k >= 1) removeFromParent();
      return;
    }
    // The rise to 1.6 over the bow's fade-in, times the bloom's swell (1.5 → 2.4 at its top).
    final fade = bowAppear(_t, bloom: 1);
    final swell = reduceMotion || fade <= 0
        ? 1.0
        : bowAppear(_t, bloom: look.bloom) / fade;
    final shimmer = reduceMotion
        ? 1.0
        : bowShimmer(0.5, _t, depth: look.shimmer * 0.5) / 0.82;
    value = (1 + 0.6 * fade) * swell * shimmer;
    onBoost(value);
  }

  @override
  void onRemove() {
    onBoost(1);
    super.onRemove();
  }
}
