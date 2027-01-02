// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        AmbientSource,
        CanvasBackdrop,
        DrawingRef,
        FigureRef,
        FigureTarget,
        GlowStep,
        LightSourceTarget,
        LightTarget,
        LookStrength,
        PointTarget,
        RoleId,
        RoleTarget,
        SceneLook;

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog;
import '../domain/one_sun.dart';
import '../domain/stage_light_source.dart';
import 'drawn_source.dart';
import 'figure_light_glow.dart';
import 'lights_now.dart';
import 'lit_backdrop.dart';
import 'lit_sprite.dart';
import 'night_stars.dart';
import 'window_lights.dart';

/// What a glow step asks of a target: put out ([off]), or lit at [strength] in [colour] (null:
/// its own).
typedef _StepGlow = ({bool off, LightStrength strength, String? colour});

/// The drawn lights on the stage (plan lights-and-toolkit, Decisions 4–6 and 8, and the glow
/// step of Decision 7); `TheaterGame` only calls it. The component itself is the glow layer
/// over the graded stage.
///
/// - Every light source of the scene's drawing (plate lights, light layers, canvas items with a
///   light word) glows by its kind, the time of day, the weather and the mood look
///   ([stageGlow]): a box glow for one painted on the drawing, a mask glow for a cut-out; a
///   rainbow along its bands, a magic light in its colour hint or in changing colours. An
///   `optional` one glows only when a glow step lights it; `lightSources: off` silences every
///   default glow (a glow step still lights its target).
/// - A cast figure with a light word glows behind its art ([FigureLightGlow]); a role a glow
///   step lights gets a magic glow.
/// - Sky bodies follow the time of day ([skyBodyShown]): layers, canvas items and cast figures
///   of kind sun fade out at night, moons and stars by day, unless the scene keeps them as
///   drawn.
/// - The stage adds no sun, moon or clouds of its own (plan lights-quick-wins); only drawn ones
///   show. A night whose picture shows no drawn stars gets a few faint stars of light (owner,
///   2026-12-30; [NightStars]); `light:star` asks for more.
/// - The time's light (plan lights-quick-wins, Decision 2): a pool of light on the scene's
///   `lightOn` role while it is on stage, following it; no beam, and no pool when the scene names
///   no role. Its sun or moon only places the cast shadows ([castLights]).
/// - The speaker's light (Decision 8): the grade darkens the stage outside the speaker's
///   ellipse (spotlight, glow) or evenly (the narrator); light sources outside it darken with
///   it ([shadedGlow]); a focus spotlight of a step wins over it.
/// - Up to three pools of light keep the night lit where it shines (the looks spike's K12: the
///   steps' targets first, then the time's light, then the strongest sources).
/// - Drawn windows give light by the time of day ([WindowLights]; owner, 2026-12-31).
///
/// Three classes hold a job of their own with its state (review of the lighting code, S2 and
/// S3): [DrawnSources] what is drawn and its glows, [WindowLights] the windows' light with every
/// shaft, [NightStars] the stars of light. They read [LightsNow], which this class writes.
///
/// They always play (review "Lighting & looks", F6): until [use] gives the look definitions
/// the empty catalog's fallbacks colour the glows.
class StageLights extends PositionComponent {
  StageLights({
    required this.grade,
    required List<StageLightSource> Function(DrawingRef drawing) lightsOf,
    required LightWords? Function(FigureRef figure) figureLight,
    required this.figures,
    required this.roleLight,
    required this.lookOf,
  })  : _sources = DrawnSources(lightsOf: lightsOf, figureLight: figureLight),
        _now = LightsNow(grade),
        super(
            size: Vector2(StageGeometry.width, StageGeometry.height),
            priority: 10);

  final StageGrade grade;

  /// The drawn light sources of the view shown now.
  final DrawnSources _sources;

  /// What the lights play by now.
  final LightsNow _now;

  /// The drawn windows' light: the glow, the patches and every shaft.
  late final WindowLights windows = WindowLights(
      sources: _sources,
      now: _now,
      switchedOff: (s) => _stepOn(s)?.off ?? false,
      changed: () => _dirty = true);

  /// The night's stars of light.
  late final NightStars stars = NightStars(
      sources: _sources,
      now: _now,
      figures: figures,
      roleLight: roleLight,
      layer: this);

  /// The roles on stage now.
  final Map<RoleId, LitSprite> Function() figures;

  /// The light words of the figure a role plays with now.
  final LightWords? Function(RoleId role) roleLight;

  /// The scene's look now (its start, a look step, the time a night or day step set): read
  /// every frame, a new one refreshes the lights.
  final ({StageLook look, SceneLook scene}) Function() lookOf;

  /// The light sources of a scene drawing (read before the show).
  List<StageLightSource> Function(DrawingRef drawing) get lightsOf =>
      _sources.lightsOf;

  /// The light words of a scenery figure (a canvas item), as its image reported them.
  LightWords? Function(FigureRef figure) get figureLight =>
      _sources.figureLight;

  bool get reduceMotion => _now.reduceMotion;
  set reduceMotion(bool reduce) {
    _now.reduceMotion = reduce;
    _dirty = true;
  }

  /// The steps' pools of light (a focus target, a directed light's landing), first in line.
  List<LightPool> Function() stepPools = () => const [];

  /// The light effects' practicals now (plan light-sources-and-shapes): a glow, a pool, a spot,
  /// a patch; chosen with the drawn lights and `lightOn`'s spot.
  List<PracticalCandidate> Function() effectPracticals = () => const [];

  /// The most practicals the grade draws (the detail level's budget; ADR-0037).
  int maxPracticals = LightRig.maxPracticals;

  /// The stage's seconds, for the drawn lights' flicker.
  double _clock = 0;

  /// The lights left out of the six that light the picture (they keep their halo; plan
  /// light-sources-and-shapes, Decision 3): their names (`drawn:<kind>#n`, `lightOn`, an
  /// effect's key, `pool:n`), for the probe and the developer overlay.
  List<String> haloOnly = const [];

  /// The lights chosen to light the picture now, by name (the probe).
  List<String> litNames = const [];

  /// A focus spotlight of a step: its lit ellipse and darkness; it wins over the speaker's.
  ({ui.Rect at, double darkness, double softness})? Function() stepShade =
      () => null;

  PositionComponent? _set;
  final Map<String, _StepGlow> _steps = {};
  final Map<String, MagicGlow> _pointGlows = {};
  ({RoleId? role, ShadeCue? cue})? _speaker;

  /// Whether the glows have to be made again.
  bool _dirty = false;

  /// Plays the lights with [catalog]'s glow colours.
  void use(LookCatalog catalog) {
    _now.catalog = catalog;
    _dirty = true;
  }

  /// A new scene: its glow steps end; its sources come with its view ([attach]).
  void begin() {
    _sources.goHome();
    stars.clear();
    windows.clear();
    _now.claims.clear();
    _steps.clear();
    for (final glow in _pointGlows.values) {
      glow.stop();
    }
    _pointGlows.clear();
    _now.snap = true;
    _dirty = true;
  }

  /// [view] shows the scene's backdrop now (a cut, the end of a pan or a travel's last view):
  /// its light sources glow over it and follow it.
  void attach(LitBackdrop view) {
    if (identical(view, _sources.view)) return;
    stars.travelling = false;
    _show(view);
    _set = PositionComponent(size: size.clone());
    add(_set!);
    _now.snap = true;
    _dirty = true;
  }

  /// The attached view came to rest (the end of a pan): what depends on where its drawn lights
  /// stand on the stage (the cast shadows' light from a drawn sun or moon) is placed again.
  void settle() => _dirty = true;

  /// The line playing now: [role]'s (null: the narrator) with how its cue darkens the stage
  /// ([ShadeCue]; null: not at all); null: none.
  void speaker(({RoleId? role, ShadeCue? cue})? line) => _speaker = line;

  // --- Glow steps ---------------------------------------------------------------------------

  /// A glow step: lights, dims or puts out its target until a lighting end, a new glow on it or
  /// the scene's end.
  void glow(GlowStep step) {
    final key = DrawnSources.keyOf(step.target);
    if (step.target is FigureTarget && _sources.of(step.target) == null) {
      _sources.sceneryOf(step.target);
    }
    final strength = switch (step.strength) {
      LookStrength.off => null,
      final s => lightStrengthOf(s.name),
    };
    _steps[key] = (
      off: strength == null,
      strength: strength ?? LightStrength.normal,
      colour: step.colour?.id,
    );
    if (step.target case PointTarget(:final at)) {
      _pointGlows.remove(key)?.stop();
      if (strength != null) {
        final c = StageGeometry.position(at);
        final glow = MagicGlow(
          look: _now.magicOf(step.colour?.id, strength),
          box: ui.Rect.fromCenter(
              center: ui.Offset(c.x, c.y), width: 120, height: 120),
          reduceMotion: _now.reduceMotion,
        );
        _pointGlows[key] = glow;
        add(glow);
      }
    }
    _dirty = true;
  }

  /// Ends the glow steps on [target] (null: every one).
  void endGlows([LightTarget? target]) {
    final key = target == null ? null : DrawnSources.keyOf(target);
    _steps.removeWhere((k, _) => key == null || k == key);
    _pointGlows.removeWhere((k, glow) {
      if (key != null && k != key) return false;
      glow.stop();
      return true;
    });
    _dirty = true;
  }

  /// Whether a glow step lights [role] now.
  bool roleLit(RoleId role) => _steps['role:${role.value}']?.off == false;

  // --- Where things are (for the steps) -------------------------------------------------------

  /// The box of [target] on the stage now (stage units); null when it isn't there.
  ui.Rect? boundsOf(LightTarget target) => switch (target) {
        RoleTarget(:final role) => figures()[role]?.stageBounds,
        PointTarget(:final at) => () {
            final c = StageGeometry.position(at);
            return ui.Rect.fromCenter(
                center: ui.Offset(c.x, c.y), width: 120, height: 120);
          }(),
        LightSourceTarget() || FigureTarget() => switch (
              _sources.of(target) ?? _sources.sceneryOf(target)) {
            final s? => s.box.shift(_sources.offset),
            null => null,
          },
        // A virtual source has no box of its own (plan effects-round-2, T8 places it).
        AmbientSource() => null,
      };

  /// The light words of the drawn light source or scenery figure [target] names; null when the
  /// scene has none (plan effects-round-2: a light effect's tint reads its glow colour).
  LightWords? sourceLight(LightTarget target) => _sources.of(target)?.light;

  /// The glow step on [s] now; null: none.
  _StepGlow? _stepOn(DrawnSource s) {
    if (_steps.isEmpty) return null;
    for (final key in _sources.keysOf(s)) {
      if (_steps[key] case final step?) return step;
    }
    return null;
  }

  /// Takes the sources of [view] (null: none); the glows of the last ones fade out where they
  /// stand, then their layer goes.
  void _show(LitBackdrop? view) {
    _sources.attach(view);
    final old = _set;
    _set = null;
    if (old != null) {
      add(TimerComponent(
          period: 1.4,
          removeOnFinish: true,
          onTick: () => old.removeFromParent()));
    }
  }

  // --- Each frame -------------------------------------------------------------------------------

  /// Detaches from the scene's view (a travel scrolls a strip): its glows fade out.
  void detach() {
    stars.travelling = true;
    _show(null);
    _dirty = true;
  }

  @override
  void update(double dt) {
    final now = lookOf();
    if (!identical(now.look, _now.look) || !identical(now.scene, _now.scene)) {
      _now
        ..look = now.look
        ..scene = now.scene;
      _dirty = true;
    }
    windows.followRig();
    if (_dirty) {
      _dirty = false;
      _refresh();
    }
    final offset = _sources.offset;
    _set?.position.setValues(offset.dx, offset.dy);
    _hideSkyBodies(dt);
    _castGlows();
    _drawnMoon(dt);
    _drawnKey(dt);
    stars.update();
    _boostRainbows();
    _shadeGlows(_shade());
    _clock += dt;
    grade.picture = _sources.picture;
    windows.update(dt);
    _chooseLights();
    _contourGlows();
    _now.snap = false;
  }

  void _refresh() {
    final layer = _set;
    if (layer == null) return;
    for (final (i, s) in _sources.all.indexed) {
      s.glowAs(_wanted(s),
          layer: layer, seed: i, reduceMotion: _now.reduceMotion);
    }
  }

  /// What [s] glows as now: a light glow ([GlowLook]), a magic glow, or nothing.
  Object? _wanted(DrawnSource s) {
    final step = _stepOn(s);
    final look = _now.look;
    if (step != null) {
      if (step.off) return null;
      if (step.colour != null || s.wordKind == LightWordKind.magic) {
        return _now.magicOf(step.colour ?? s.light.colour, step.strength);
      }
      if (s.wordKind == LightWordKind.rainbow) return rainbowGlow;
      // A light lit by a step glows as at night (an optional window by day too).
      final kind = s.kind;
      return scaledGlow(
          glowFor(kind,
              strength: step.strength,
              mood: look.motion,
              time: kind == LightSourceKind.window
                  ? SkyTime.night
                  : skyTimeOf(look)),
          look.glow);
    }
    // (A window in changing colours is none here: it keeps its magic glow, below.)
    if (WindowLights.isWindow(s)) return windows.glowOf(s);
    if (s.stepOnly || _now.lightsOff || s.light.optional) return null;
    if (!_now.shows(s.light.kind)) return null;
    return switch (s.wordKind) {
      LightWordKind.magic => _now.magicOf(s.light.colour, LightStrength.normal),
      LightWordKind.rainbow => rainbowGlow,
      LightWordKind.source => s.light.colour == 'changing'
          ? _now.magicOf('changing', LightStrength.normal)
          : _now.coloured(
              _now.defaultGlow(s.kind, s.light.kind), s.light.colour),
    };
  }

  // --- The time's light ----------------------------------------------------------------------

  /// The rig shown now (null: the picture as drawn).
  LightRig? get _rig {
    final rig = grade.shownRig;
    return rig.isAsDrawn ? null : rig;
  }

  /// The role the key lights now: the scene's `lightOn` while it is on stage and the rig's key
  /// shines (plan lights-quick-wins, Decision 2: a grade pool on it, no beam; no role named, no
  /// pool; plan light-rig: the key in place of the time's light). A moonlit night's pool needs
  /// no moon on stage.
  RoleId? get timeLightOn {
    final on = _now.scene.lightOn;
    // A drawn moon's gentle light in a plain night is no spot.
    if (grade.litByDrawnMoon) return null;
    if (on == null || (_timeKey?.shining ?? 0) <= 0.01) return null;
    return figures().containsKey(on) ? on : null;
  }

  /// The time's key: the shown rig's, or in a room (which shows none) the time's own, so a
  /// story's `lightOn` still lights its role there, as the windows' patches do (a moonlit night
  /// in the kitchen sample story; plan light-sources-and-shapes, CI).
  KeyLight? get _timeKey {
    final rig = _rig;
    if (rig == null) return null;
    return grade.indoors && !grade.rig.isAsDrawn ? grade.rig.key : rig.key;
  }

  /// The boxes of the cast figures on stage that are a drawn light of [kind] and show now (stage
  /// units).
  Iterable<ui.Rect> _bodyFigures(LightSourceKind kind) sync* {
    for (final MapEntry(key: role, value: figure) in figures().entries) {
      final words = roleLight(role);
      if (words != null &&
          lightWordKind(words.kind) == LightWordKind.source &&
          lightKindOf(words.kind) == kind &&
          figure.light.visibility >= 0.5) {
        yield figure.stageBounds;
      }
    }
  }

  /// The largest drawn sun or moon shown now (stage units: a plate area, a layer, a canvas item or
  /// a cast figure of [kind]), which decides the key's place (Decision 10); null: none.
  ui.Rect? _drawnBody(LightSourceKind kind) {
    final offset = _sources.offset;
    return _largest([
      for (final s in _sources.showing(kind)) s.box.shift(offset),
      ..._bodyFigures(kind),
    ]);
  }

  static ui.Rect? _largest(List<ui.Rect> boxes) => boxes.isEmpty
      ? null
      : boxes.reduce((a, b) => b.width * b.height > a.width * a.height ? b : a);

  // --- Hiding, cast glows, the shade and the pools ------------------------------------------

  /// The light effect [key] claims the sky until [endSkyClaim] (owner, 2026-12-31: sunshine
  /// shows the sun and hides the moon and the stars, a night light the other way round); the
  /// claim made last counts. With [whileStars] (the stars' effect) it counts only while the
  /// time shows stars.
  void claimSky(String key, SkyClaim claim, {bool whileStars = false}) {
    _now.claims.add(key, claim, whileStars: whileStars);
    _dirty = true;
  }

  /// Ends the sky claim of the light effect [key].
  void endSkyClaim(String key) {
    if (_now.claims.end(key)) _dirty = true;
  }

  void _hideSkyBodies(double dt) {
    for (final s in _sources.all) {
      s.fade(_now, dt);
    }
    figures().forEach((role, figure) {
      final words = roleLight(role);
      figure.light.visibility = words == null
          ? 1
          : _now.toward(
              figure.light.visibility, _now.shows(words.kind) ? 1 : 0, dt);
    });
  }

  final Map<RoleId, FigureGlow?> _castLooks = {};

  void _castGlows() {
    figures().forEach((role, figure) {
      final step = _steps['role:${role.value}'];
      final words = roleLight(role);
      FigureGlow? glow;
      if (step != null) {
        if (!step.off) {
          glow = (
            source: null,
            magic: _now.magicOf(step.colour ?? words?.colour, step.strength)
          );
        }
      } else if (words != null && !_now.lightsOff && !words.optional) {
        if (_now.shows(words.kind)) {
          glow = switch (lightWordKind(words.kind)) {
            LightWordKind.magic => (
                source: null,
                magic: _now.magicOf(words.colour, LightStrength.normal)
              ),
            LightWordKind.rainbow => (source: null, magic: rainbowGlow),
            LightWordKind.source => words.colour == 'changing'
                ? (
                    source: null,
                    magic: _now.magicOf('changing', LightStrength.normal)
                  )
                : (
                    source: _now.coloured(
                        _now.defaultGlow(lightKindOf(words.kind), words.kind),
                        words.colour),
                    magic: null
                  ),
          };
        }
      }
      _castLooks[role] = glow;
      figure.light
        ..glow = glow
        ..glowBoost = identical(glow?.magic, rainbowGlow) ? rainbowBoost : 1
        ..reduceMotion = _now.reduceMotion;
    });
    _castLooks.removeWhere((role, _) => !figures().containsKey(role));
  }

  ({ui.Rect at, double darkness, double softness})? _shade() {
    final focus = stepShade();
    ({ui.Rect at, double darkness, double softness})? shade = focus;
    final line = _speaker;
    if (shade == null && line != null) {
      final cue = line.cue;
      if (cue == null) {
        // No darkening for this line.
      } else if (line.role == null) {
        final s = speakerShade(cue, LightStrength.normal);
        shade = (at: ui.Rect.zero, darkness: s.darkness, softness: s.softness);
      } else if (figures()[line.role] case final figure?) {
        final s = speakerShade(cue, LightStrength.normal);
        if (s.darkness > 0) {
          shade = (
            at: ellipseAround(figure.stageBounds, s.reach),
            darkness: s.darkness,
            softness: s.softness
          );
        }
      }
    }
    grade
      ..shadeTarget = shade?.at
      ..shadeDarknessTarget = shade?.darkness ?? 0
      ..shadeSoftness = shade?.softness ?? 0.5;
    return shade;
  }

  /// The lit ellipse around [box] grown by [reach] (the lighting spike's lab).
  static ui.Rect ellipseAround(ui.Rect box, double reach) => ui.Rect.fromCenter(
      center: box.center,
      width: box.width * reach * 1.3,
      height: box.height * reach);

  static bool _inEllipse(ui.Rect e, ui.Offset p) {
    if (e.isEmpty) return false;
    final dx = (p.dx - e.center.dx) / (e.width / 2);
    final dy = (p.dy - e.center.dy) / (e.height / 2);
    return dx * dx + dy * dy <= 1;
  }

  void _shadeGlows(({ui.Rect at, double darkness, double softness})? shade) {
    final offset = _sources.offset;
    for (final s in _sources.all) {
      final base = s.base;
      if (base == null) continue;
      if (s.glow case final LightGlow glow) {
        final lit =
            shade == null || _inEllipse(shade.at, s.box.center + offset);
        final look = lit ? base : shadedGlow(base, shade.darkness);
        if (glow.look.strength != look.strength) glow.look = look;
      }
    }
  }

  List<LightPool> _pools() {
    final pools = <LightPool>[...stepPools()];
    // A role a glow step lights or a glowing cast figure keeps its light at night (K4).
    figures().forEach((role, figure) {
      final glow = _castLooks[role];
      if (glow == null) return;
      final box = figure.stageBounds;
      final strength = glow.magic != null ? 0.8 : glow.source!.strength;
      if (glow.magic == null &&
          !keepsPool(glow.source!, night: _now.look.night)) {
        return;
      }
      final pool =
          (at: box.center, radius: box.height * 0.75, strength: strength);
      if (roleLit(role)) {
        pools.insert(0, pool);
      } else {
        pools.add(pool);
      }
    });
    return pools;
  }

  // --- The key from a drawn sun or moon (plan light-sources-and-shapes, T3) ------------------

  /// Whether the scene look layer is on a change of time's way (the stage sets it): the key
  /// follows the time then, and a drawn sun or moon layer travels its arc.
  bool Function() journeying = () => false;

  ShiningMoon? _moon;

  /// What a drawn moon's key has in full in the time last shown with one: its shadow keeps its
  /// kind by it while the moon comes or goes.
  double _moonFull = 0;

  /// The drawn moon that gives the time its light (owner, 2027-01-02): the largest that glows, on
  /// the plate, as a layer, a canvas item or a cast figure. The one that hides, leaves, is put
  /// out by a glow step or by `lightSources: off` takes its light with it over 1.2 s.
  void _drawnMoon(double dt) {
    final offset = _sources.offset;
    final at = _largest([
      for (final s in _sources.all)
        if (s.isA(LightSourceKind.moon) && s.glow != null) s.box.shift(offset),
      for (final MapEntry(key: role, value: figure) in figures().entries)
        if (_castLooks[role] != null && roleLight(role)?.kind == 'moon')
          figure.stageBounds,
    ])?.center;
    final shown = _now.toward(_moon?.shown ?? 0, at == null ? 0 : 1, dt);
    final picture = _sources.picture;
    _moon = shown <= 0
        ? null
        : (
            x: at == null
                ? _moon!.x
                : ((at.dx - picture.left) / picture.width).clamp(0.0, 1.0),
            y: at == null
                ? _moon!.y
                : ((at.dy - picture.top) / picture.height).clamp(0.0, 1.0),
            shown: shown,
          );
    grade.drawnMoon = _moon;
    _moonFull = grade.rig.drawnMoon?.strength ?? _moonFull;
  }

  /// The drawn body is the key's place: the larger drawn sun (by day) or moon (at night) sets
  /// the key's arc ([arcOfPlace] in the picture); on a change of time's way the key follows the
  /// time and a sun or moon layer travels along the arc's path ([placeOfArc]) instead.
  void _drawnKey(double dt) {
    final key = grade.rig.key;
    grade.drawnArc = null;
    if (journeying()) {
      _moonArc = null;
      _travel();
      return;
    }
    if (key.strength <= 0) {
      final moon = _moon;
      _moonArc =
          moon == null ? null : (at: arcOfPlace(moon.x, moon.y), held: 1);
      return;
    }
    final body =
        _drawnBody(key.moon ? LightSourceKind.moon : LightSourceKind.sun);
    if (body == null) {
      // The moon left a moonlit night: the light turns back to the night's own over 1.2 s.
      final held = key.moon ? _now.toward(_moonArc?.held ?? 0, 0, dt) : 0.0;
      _moonArc = held <= 0 ? null : (at: _moonArc!.at, held: held);
      if (_moonArc case final arc?) {
        grade.drawnArc = key.arc + (arc.at - key.arc) * arc.held;
      }
      return;
    }
    final picture = _sources.picture;
    final arc = arcOfPlace((body.center.dx - picture.left) / picture.width,
        (body.center.dy - picture.top) / picture.height);
    grade.drawnArc = arc;
    _moonArc = key.moon ? (at: arc, held: 1) : null;
  }

  /// The direction the drawn moon's light has (degrees) and how far the key still keeps it (1: the
  /// moon is there, less once it left a moonlit night); null: none, or the time changes.
  ({double at, double held})? _moonArc;

  /// How far the shadow of [key] has a drawn moon's shape ([moonShadowShape]): in a plain night,
  /// and where a moonlit night's or a light effect's key shines from the drawn moon. On the way
  /// from a moonlit night, whose key follows the time, it comes as the time's own moon goes.
  double _moonShape(KeyLight key, double full) {
    if (!key.moon) return 0;
    if (grade.litByDrawnMoon) {
      return grade.timeKey.moon
          ? (1 - grade.timeKey.shining / full).clamp(0.0, 1.0)
          : 1;
    }
    final arc = _moonArc;
    if (arc == null) return 0;
    // A light effect from another side has the moon's light from there, not the drawn moon's.
    final from = grade.drawnArc ?? arc.at;
    return (key.arc - from).abs() < 0.5
        ? math.min(arc.held, _moon?.shown ?? 0)
        : 0;
  }

  /// Moves each sun or moon layer along the key's arc while the time changes (Decision 7: one
  /// painted on the plate only dims); the layer of the other body keeps its place and fades.
  void _travel() {
    // A drawn moon that is the key itself gives its place, it doesn't follow it.
    final key = grade.litByDrawnMoon ? grade.timeKey : grade.shownRig.key;
    final picture = _sources.picture;
    final at = placeOfArc(key.arc);
    final to = ui.Offset(picture.left + at.x * picture.width,
            picture.top + at.y * picture.height) -
        _sources.offset;
    for (final s in _sources.all) {
      if (s.isA(key.moon ? LightSourceKind.moon : LightSourceKind.sun)) {
        s.travelTo(to);
      }
    }
  }

  /// The drawn rainbow glowing now (stage units; the largest of several: on the plate, in a
  /// layer or a cast figure), whose glow rises when a story asks for a rainbow (plan
  /// weather-renderers, Decision 11; then no bow of light is drawn); null: none. One whose glow
  /// is off (the scene's lights off, a step, the time) doesn't count: a bow of light plays.
  ui.Rect? get drawnRainbow {
    final offset = _sources.offset;
    return _largest([
      for (final s in _sources.all)
        if (s.wordKind == LightWordKind.rainbow &&
            s.glow is MagicGlow &&
            s.shows)
          s.box.shift(offset),
      for (final MapEntry(key: role, value: figure) in figures().entries)
        if (identical(_castLooks[role]?.magic, rainbowGlow) && figure.isMounted)
          figure.stageBounds,
    ]);
  }

  /// The factor on the drawn rainbows' glow now (plan weather-renderers: 1.6 while a story's
  /// rainbow plays, swelling with the bloom; the scene looks set it); 1 otherwise.
  double rainbowBoost = 1;

  /// Gives the drawn rainbows on the plate and in the layers their [rainbowBoost].
  void _boostRainbows() {
    for (final s in _sources.all) {
      if (s.wordKind != LightWordKind.rainbow) continue;
      if (s.glow case final MagicGlow glow) glow.boost = rainbowBoost;
    }
  }

  // --- The practicals (plan light-sources-and-shapes) ---------------------------------------

  /// `lightOn`'s spot: an ellipse of light on the figure and the floor (0.2 × 0.34 of the stage
  /// height, inner 0.55, strength 0.85, the key's colour); no beam, no dot.
  static const double spotRx = 0.2, spotRy = 0.34, spotInner = 0.55;
  static const double spotStrength = 0.85;

  PracticalCandidate? _lightOnSpot() {
    final role = timeLightOn;
    if (role == null) return null;
    final box = figures()[role]!.stageBounds;
    const h = StageGeometry.height;
    final cy = math.min(
        box.bottom - spotRy * h * 0.35, box.center.dy + box.height * 0.2);
    return (
      name: 'lightOn',
      practical: Practical(
        x: box.center.dx / StageGeometry.width,
        y: cy / h,
        rx: spotRx,
        ry: spotRy,
        colour: _timeKey?.colour ?? grade.shownRig.key.colour,
        strength: spotStrength,
        inner: spotInner,
      ),
    );
  }

  /// The drawn lights as practicals (Decision 9): a lamp, candle, fire, magic light or other
  /// light that glows now lights its box and what is near in the dark, with its source's
  /// colour, reach (at least 1.6 times its box's half) and flicker. Sky bodies give
  /// the key, a rainbow lights only itself (Decision 11), a window gives a patch indoors.
  List<PracticalCandidate> _drawnPracticals() {
    final rig = grade.shownRig;
    final need = (1 - rig.ambientLuminance).clamp(0.0, 1.0);
    if (rig.isAsDrawn || need < 0.08) return const [];
    const w = StageGeometry.width, h = StageGeometry.height;
    final offset = _sources.offset;
    final out = <PracticalCandidate>[];
    var n = 0;
    for (final s in _sources.all) {
      final glow = s.glow;
      if (glow == null) continue;
      final word = switch (s.wordKind) {
        LightWordKind.magic => 'magic',
        LightWordKind.rainbow => null,
        LightWordKind.source => switch (s.kind) {
            LightSourceKind.sun ||
            LightSourceKind.moon ||
            LightSourceKind.star ||
            LightSourceKind.window =>
              null,
            LightSourceKind.otherLight => 'cool',
            final k => k.name,
          },
      };
      if (word == null) continue;
      final source = _now.catalog.lightSource(word);
      final box = s.box.shift(offset);
      final half = math.max(box.width, box.height) / 2 / h;
      final radius =
          math.max(source.drawnRadius(box.longestSide / h), half * 1.6);
      final flicker =
          _now.reduceMotion ? 1.0 : source.flickerAt(_clock, seed: n);
      final colour = s.wordKind == LightWordKind.magic
          ? (glow is MagicGlow && glow.look.colours.isNotEmpty
              ? glow.look.colours.first
              : source.colour)
          : glow is LightGlow && s.light.colour != null
              ? glow.look.colour
              : source.colour;
      out.add((
        name: 'drawn:$word#${n++}',
        practical: Practical(
          x: box.center.dx / w,
          y: box.center.dy / h,
          rx: radius,
          ry: radius,
          colour: colour,
          strength: (need * flicker).clamp(0.0, 1.0),
          inner: source.inner,
        ),
      ));
    }
    return out;
  }

  /// Each figure's contour glow in the dark (pitch black's `dark` block): the speaker's
  /// stronger, fading out where the practicals' light (and a flash) reaches it
  /// ([contourGlowOf]); none in any other time.
  void _contourGlows() {
    final rig = grade.shownRig;
    final dark = rig.dark;
    final none = dark.contourGlow <= 0 && dark.speakerGlow <= 0;
    final practicals = none ? const <Practical>[] : grade.practicals;
    figures().forEach((role, figure) {
      if (none) {
        figure.light.contourGlow = null;
        return;
      }
      final base = _speaker?.role == role ? dark.speakerGlow : dark.contourGlow;
      final c = figure.stageBounds.center;
      final level = lightLevelAt(
          practicals, c.dx / StageGeometry.width, c.dy / StageGeometry.height,
          falloff: rig.practicalFalloff, flash: grade.totalFlash);
      final strength = contourGlowOf(base, level);
      figure.light.contourGlow = strength > 0.001 ? strength : null;
    });
  }

  /// Chooses the six (or the detail level's fewer) lights that light the picture: the steps'
  /// pools, the light effects', `lightOn`'s spot and the drawn lights; the rest keep only their
  /// halo and are named in [haloOnly] (Decision 3).
  void _chooseLights() {
    final pools = _pools();
    const w = StageGeometry.width, h = StageGeometry.height;
    // A pool lights as strongly as the stage is dark (the grade's rule): by day it takes no
    // practical's place (code review).
    final poolLevel = grade.poolLevel;
    final budget = math.min(maxPracticals, LightRig.maxPracticals);
    grade.practicalBudget = budget;
    final candidates = <PracticalCandidate>[
      for (final (i, p) in pools.indexed)
        if (p.strength * poolLevel > 0.001)
          (
            name: 'pool:$i',
            practical: Practical(
                x: p.at.dx / w,
                y: p.at.dy / h,
                rx: p.radius / h,
                ry: p.radius / h,
                strength: p.strength * poolLevel),
          ),
      ...effectPracticals(),
      if (_lightOnSpot() case final spot?) spot,
      ..._drawnPracticals(),
      ...windows.practicals,
    ];
    final chosen = choosePracticals(candidates,
        max: budget, falloff: grade.shownRig.practicalFalloff);
    final lit = {for (final c in chosen.lit) c.name};
    grade.pools = [
      for (final (i, p) in pools.indexed)
        if (lit.contains('pool:$i')) p,
    ];
    grade.lights = [
      for (final c in chosen.lit)
        if (!c.name.startsWith('pool:')) c.practical,
    ];
    litNames = [for (final c in chosen.lit) c.name];
    haloOnly = chosen.haloOnly;
  }

  // --- For the cast shadows (plan shadows) ---------------------------------------------------

  /// The lights that cast shadows now (plan shadows, Decision 1; plan light-rig, T5): the rig's
  /// key (the sun or the moon on its arc, the shown rig's, so the shadows swing with a change of
  /// time; a soft weather's key casts only the mild shadow, a weather without shadows none),
  /// each drawn lamp, candle, fire or window and each glowing cast figure keeping a pool in the
  /// dark, and on a stage without a rig the mild level's sun when a drawn sun shows, the sky is
  /// clear or the weather is sunny by day.
  List<CastLight> castLights() {
    final lights = <CastLight>[];
    final rig = _rig;
    if (rig != null &&
        rig.shadows != RigShadows.none &&
        rig.key.shining > 0.01) {
      final from =
          _drawnBody(rig.key.moon ? LightSourceKind.moon : LightSourceKind.sun)
              ?.center;
      final shining = rig.key.shining;
      final full =
          grade.litByDrawnMoon ? math.max(shining, _moonFull) : shining;
      final strength = rig.shadows == RigShadows.soft
          ? math.min(full, ShadowTuning.minEffective * 0.9)
          : full;
      lights.add(castLight(CastLightKind.key,
          x: from?.dx ?? double.nan,
          y: from?.dy ?? double.nan,
          strength: strength,
          arc: rig.key.arc,
          shown: shining / full,
          gentle: _moonShape(rig.key, full)));
    }
    // Where the moon is the time's key, or a drawn one is as it shines, it casts as the key
    // only, not as a lamp in the sky too: not while it fades in nor behind clouds either.
    final moonIsKey = rig != null && (rig.key.moon || rig.drawnMoon != null);
    final offset = _sources.offset;
    if (_now.look.night) {
      for (final s in _sources.all) {
        if (moonIsKey && s.isA(LightSourceKind.moon)) continue;
        if (s.glow case final LightGlow glow
            when keepsPool(glow.look, night: true)) {
          final radius =
              math.max(s.box.width, s.box.height) / 2 * (1 + glow.look.reach);
          final at = s.box.center + offset;
          lights.add(castLight(CastLightKind.point,
              x: at.dx,
              y: at.dy,
              strength: math.min(0.9, glow.look.strength * 1.1),
              reach: radius * ShadowTuning.reachPerRadius,
              owner: s.figure?.id));
        }
      }
      figures().forEach((role, figure) {
        final glow = _castLooks[role];
        if (glow == null) return;
        if (moonIsKey && roleLight(role)?.kind == 'moon') return;
        if (glow.magic == null && !keepsPool(glow.source!, night: true)) return;
        final box = figure.stageBounds;
        lights.add(castLight(CastLightKind.point,
            x: box.center.dx,
            y: box.center.dy,
            strength: glow.magic != null ? 0.8 : glow.source!.strength,
            reach: box.height * 0.75 * ShadowTuning.reachPerRadius,
            owner: role.value));
      });
    }
    if (_mildSun() case final sun?) lights.add(sun);
    return lights;
  }

  /// The mild level's sun on a stage without a rig (plan shadows, Outcome 1): a drawn sun shown,
  /// a clear sky by day (plan lights-quick-wins, Decision 1, in place of the corner sun), or the
  /// weather `sunny` by day; null for none. With a rig its key decides.
  CastLight? _mildSun() {
    if (_now.look.night || _rig != null) return null;
    const sun = LightSourceKind.sun;
    final drawn = _now.shows('sun') ? _sources.showing(sun).firstOrNull : null;
    final at = drawn != null
        ? drawn.box.center + _sources.offset
        : _bodyFigures(sun).firstOrNull?.center;
    // A clear sky by day: a weather that doesn't hide the sun (a cloudy or foggy day, sun glow
    // 0.6, casts none). Without a drawn sun the shadow lies straight under the feet.
    final clearSky = _now.look.weatherSunGlow >= ShadowTuning.minClearSkyGlow;
    final sunny = _now.scene.weather.id == 'sunny';
    return mildSunOf((
      drawnSun: at != null,
      clearSky: clearSky,
      sunEffect: false,
      sunnyWeather: sunny,
    ), x: at?.dx ?? double.nan, y: at?.dy ?? double.nan);
  }

  // --- For tests and the probe ----------------------------------------------------------------

  /// The sun bodies shown now (plan light-rig, Decision 12: one sun), stage units: a sun the
  /// plate shows (`plate`), a sun layer over a drawing (`layer`), a scenery or cast figure that
  /// is a sun (`figure`); hidden ones (at night) left out. A sun over another by more than half
  /// of the smaller one's area is the same sun drawn twice (a sun cut out but left on the
  /// plate): it counts once, [repeated] set, and is a stage set to repair.
  List<({String origin, ui.Rect box, bool repeated})> get suns {
    final offset = _sources.offset;
    final canvas = _sources.view?.backdrop is CanvasBackdrop;
    final found = <({String origin, ui.Rect box})>[
      for (final s in _sources.showing(LightSourceKind.sun))
        (
          origin: s.item == null
              ? 'plate'
              : canvas
                  ? 'figure'
                  : 'layer',
          box: s.box.shift(offset),
        ),
      for (final box in _bodyFigures(LightSourceKind.sun))
        (origin: 'figure', box: box),
    ];
    return [
      for (final (:index, :repeated) in distinctSuns([
        for (final (origin: _, :box) in found)
          (left: box.left, top: box.top, right: box.right, bottom: box.bottom),
      ]))
        (
          origin: found[index].origin,
          box: found[index].box,
          repeated: repeated
        ),
    ];
  }

  /// The glows drawn for the scene's light sources now (not fading out).
  List<Component> get sourceGlows => [
        for (final s in _sources.all)
          if (s.glow case final glow?) glow,
      ];

  /// The scene's light sources: their light words, and how far each shows (a layer's or
  /// item's opacity, a painted sky body's cover).
  List<({LightWords light, double shown, bool glows})> get sources => [
        for (final s in _sources.all)
          if (!s.stepOnly)
            (light: s.light, shown: s.shown, glows: s.glow != null),
      ];
}
