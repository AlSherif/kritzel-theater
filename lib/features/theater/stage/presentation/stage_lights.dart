// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show
        AmbientSource,
        CanvasBackdrop,
        DrawingRef,
        FigureRef,
        FigureTarget,
        GlowStep,
        ImageBackdrop,
        LightSourceTarget,
        LightSources,
        LightTarget,
        LookStrength,
        PointTarget,
        RoleId,
        RoleTarget,
        SceneLook,
        SkyBodies;

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog;
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';
import 'backdrop_component.dart';
import 'figure_component.dart';
import 'figure_light_glow.dart';

/// A drawn light source of the scene: what it is, where it stands in its view (stage units,
/// relative to the view), the layer or canvas item that shows it (null: painted on the drawing),
/// and the glow drawn for it now.
class _Source {
  _Source(this.light, this.box,
      {this.item, this.figure, this.stepOnly = false});

  final LightWords light;

  /// A scenery figure without a light word: it glows only while a glow step lights it.
  final bool stepOnly;
  final ui.Rect box;
  final SpriteComponent? item;
  final FigureRef? figure;
  Component? glow;
  GlowLook? base;
  String? glowKey;

  LightSourceKind get kind => lightKindOf(light.kind);
  LightWordKind get wordKind => lightWordKind(light.kind);

  /// The kind a light source target names it by (`otherLight` for `other_light` and words
  /// outside the list; `rainbow` and `magic` as they are).
  String get targetKind => switch (wordKind) {
        LightWordKind.source =>
          kind == LightSourceKind.otherLight ? 'otherLight' : kind.name,
        _ => light.kind,
      };
}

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
/// - The corner sky adds a small sun by day and a moon by night only when the scene has none
///   drawn (effects finding E1), in the other top corner when a drawn light sits in the first;
///   no corner sun in snow, rain or storm and no corner moon where the weather hides the stars.
/// - The time's directed light: the low sun of a sunrise or sunset across the stage (onto the
///   scene's `lightOn` role or the figure farthest from the sun), the moonlight of a moonlit
///   night onto its `lightOn` role.
/// - The speaker's light (Decision 8): the grade darkens the stage outside the speaker's
///   ellipse (spotlight, glow) or evenly (the narrator); light sources outside it darken with
///   it ([shadedGlow]); a focus spotlight of a step wins over it.
/// - Up to three pools of light keep the night lit where it shines (the looks spike's K12: the
///   steps' targets first, then the time's light, then the strongest sources).
///
/// They always play (review "Lighting & looks", F6): until [use] gives the look definitions
/// the empty catalog's fallbacks colour the glows.
class StageLights extends PositionComponent {
  StageLights({
    required this.grade,
    required this.lightsOf,
    required this.figureLight,
    required this.figures,
    required this.roleLight,
    required this.lookOf,
  }) : super(
            size: Vector2(StageGeometry.width, StageGeometry.height),
            priority: 10);

  final StageGrade grade;

  /// The light sources of a scene drawing (read before the show).
  final List<StageLightSource> Function(DrawingRef drawing) lightsOf;

  /// The light words of a scenery figure (a canvas item), as its image reported them.
  final LightWords? Function(FigureRef figure) figureLight;

  /// The roles on stage now.
  final Map<RoleId, FigureComponent> Function() figures;

  /// The light words of the figure a role plays with now.
  final LightWords? Function(RoleId role) roleLight;

  /// The scene's look now (its start, a look step, the time a night or day step set): read
  /// every frame, a new one refreshes the lights.
  final ({StageLook look, SceneLook scene}) Function() lookOf;

  LookCatalog _catalog = LookCatalog.empty();
  EffectStyle style = EffectStyle.paper;
  bool _reduceMotion = false;

  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool reduce) {
    _reduceMotion = reduce;
    _dirty = true;
  }

  /// The steps' pools of light (a focus target, a directed light's landing), first in line.
  List<LightPool> Function() stepPools = () => const [];

  /// A focus spotlight of a step: its lit ellipse and darkness; it wins over the speaker's.
  ({ui.Rect at, double darkness, double softness})? Function() stepShade =
      () => null;

  StageLook _look = StageLook.plain;
  SceneLook _scene = SceneLook.plain;
  BackdropComponent? _view;
  PositionComponent? _set;
  final List<_Source> _sources = [];
  final Map<String, _StepGlow> _steps = {};
  final Map<String, MagicGlow> _pointGlows = {};
  CornerSky? _corner;
  String? _cornerKey;
  DirectedLight? _timeLight;
  ({RoleId? role, SpeakerCueStyle style})? _speaker;
  bool _dirty = false;
  bool _snap = true;
  int _figureCount = 0;

  /// Plays the lights with [catalog]'s glow colours.
  void use(LookCatalog catalog) {
    _catalog = catalog;
    _dirty = true;
  }

  /// A new scene: its glow steps end; its sources come with its view ([attach]).
  void begin() {
    _steps.clear();
    for (final glow in _pointGlows.values) {
      glow.stop();
    }
    _pointGlows.clear();
    _snap = true;
    _dirty = true;
  }

  /// [view] shows the scene's backdrop now (a cut, the end of a pan or a travel's last view):
  /// its light sources glow over it and follow it.
  void attach(BackdropComponent view) {
    if (identical(view, _view)) return;
    _view = view;
    _clearSources();
    _sources.addAll(_sourcesOf(view));
    _set = PositionComponent(size: size.clone());
    add(_set!);
    _snap = true;
    _dirty = true;
  }

  /// The attached view came to rest (the end of a pan): what depends on where its drawn lights
  /// stand on the stage (the time's light from a drawn sun or moon) is placed again.
  void settle() => _dirty = true;

  /// The line playing now: [role]'s (null: the narrator) with the cue [style]; null: none.
  void speaker(({RoleId? role, SpeakerCueStyle style})? line) =>
      _speaker = line;

  // --- Glow steps ---------------------------------------------------------------------------

  /// A glow step: lights, dims or puts out its target until a lighting end, a new glow on it or
  /// the scene's end.
  void glow(GlowStep step) {
    final key = _keyOf(step.target);
    if (key == null) return;
    if (step.target is FigureTarget && _sourceOf(step.target) == null) {
      _sceneryOf(step.target);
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
          look: _magicOf(step.colour?.id, strength),
          box: ui.Rect.fromCenter(
              center: ui.Offset(c.x, c.y), width: 120, height: 120),
          style: style,
          reduceMotion: _reduceMotion,
        );
        _pointGlows[key] = glow;
        add(glow);
      }
    }
    _dirty = true;
  }

  /// Ends the glow steps on [target] (null: every one).
  void endGlows([LightTarget? target]) {
    final key = target == null ? null : _keyOf(target);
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
              _sourceOf(target) ?? _sceneryOf(target)) {
            final s? => s.box.shift(_offset),
            null => target is LightSourceTarget && target.kind.id == 'moon'
                ? _cornerBody(moon: true)
                : target is LightSourceTarget && target.kind.id == 'sun'
                    ? _cornerBody(moon: false)
                    : null,
          },
        // A virtual source has no box of its own (plan effects-round-2, T8 places it).
        AmbientSource() => null,
      };

  /// A scenery figure of the view without a light word, as a source a glow step can light (a
  /// magic glow in the step's colour, as a role gets): kept with the view's sources once found.
  _Source? _sceneryOf(LightTarget target) {
    if (target is! FigureTarget) return null;
    final view = _view;
    if (view == null) return null;
    if (view.backdrop case CanvasBackdrop(:final items)) {
      for (final (i, item) in items.indexed) {
        if (item.figure != target.figure || i >= view.items.length) continue;
        final shown = view.items[i];
        final source = _Source(LightWords('magic'), _localBox(shown),
            item: shown is SpriteComponent ? shown : null,
            figure: item.figure,
            stepOnly: true);
        _sources.add(source);
        return source;
      }
    }
    return null;
  }

  ui.Rect? _cornerBody({required bool moon}) {
    final corner = _corner;
    if (corner == null || corner.sky.moon != moon) return null;
    return ui.Rect.fromCircle(
        center: corner.bodyAt, radius: corner.bodyDrawn / 2);
  }

  /// The light words of the drawn light source or scenery figure [target] names; null when the
  /// scene has none (plan effects-round-2: a light effect's tint reads its glow colour).
  LightWords? sourceLight(LightTarget target) => _sourceOf(target)?.light;

  _Source? _sourceOf(LightTarget target) {
    switch (target) {
      case LightSourceTarget(:final kind, :final index):
        final matching =
            _sources.where((s) => s.targetKind == kind.id).toList();
        return index >= 0 && index < matching.length ? matching[index] : null;
      case FigureTarget(:final figure):
        return _sources.where((s) => s.figure == figure).firstOrNull;
      default:
        return null;
    }
  }

  String? _keyOf(LightTarget target) => switch (target) {
        RoleTarget(:final role) => 'role:${role.value}',
        PointTarget(:final at) => 'point:${at.x},${at.y}',
        LightSourceTarget(:final kind, :final index) =>
          'source:${kind.id}:$index',
        FigureTarget(:final figure) => 'figure:${figure.id}',
        AmbientSource(:final id) => 'ambient:${id.id}',
      };

  String? _sourceKey(_Source s) {
    if (s.figure case final f?) {
      if (_steps.containsKey('figure:${f.id}')) return 'figure:${f.id}';
    }
    final same = _sources.where((o) => o.targetKind == s.targetKind).toList();
    return 'source:${s.targetKind}:${same.indexOf(s)}';
  }

  /// The view's offset on the stage (a pan or a travel moves it).
  ui.Offset get _offset {
    final view = _view;
    if (view == null || !view.isMounted) return ui.Offset.zero;
    final p = view.absolutePosition;
    return ui.Offset(p.x, p.y);
  }

  // --- Sources --------------------------------------------------------------------------------

  List<_Source> _sourcesOf(BackdropComponent view) {
    final found = <_Source>[];
    switch (view.backdrop) {
      case ImageBackdrop(:final drawing):
        final area = view.drawingRect ??
            const ui.Rect.fromLTWH(
                0, 0, StageGeometry.width, StageGeometry.height);
        for (final light in lightsOf(drawing)) {
          if (light case PlateLight(:final box, light: final words)) {
            found.add(_Source(
                words,
                ui.Rect.fromLTRB(
                    area.left + box.left * area.width,
                    area.top + box.top * area.height,
                    area.left + box.right * area.width,
                    area.top + box.bottom * area.height)));
          }
        }
        for (final (:light, :item) in view.lightItems) {
          found.add(_Source(light.light, _localBox(item),
              item: item, figure: light.figure));
        }
      case CanvasBackdrop(:final items):
        for (final (i, item) in items.indexed) {
          final words = figureLight(item.figure);
          if (words == null || i >= view.items.length) continue;
          final shown = view.items[i];
          found.add(_Source(words, _localBox(shown),
              item: shown is SpriteComponent ? shown : null,
              figure: item.figure));
        }
      default:
        break;
    }
    return found;
  }

  static ui.Rect _localBox(PositionComponent c) {
    final w = c.size.x * c.scale.x.abs(), h = c.size.y * c.scale.y.abs();
    return ui.Rect.fromLTWH(
        c.position.x - w * c.anchor.x, c.position.y - h * c.anchor.y, w, h);
  }

  void _clearSources() {
    for (final s in _sources) {
      if (s.glow case final Fading glow) glow.stop();
    }
    _sources.clear();
    final old = _set;
    _set = null;
    if (old != null) {
      // Its glows fade out where they stand, then it goes.
      add(TimerComponent(
          period: 1.4,
          removeOnFinish: true,
          onTick: () => old.removeFromParent()));
    }
  }

  // --- Each frame -------------------------------------------------------------------------------

  /// Detaches from the scene's view (a travel scrolls a strip): its glows fade out.
  void detach() {
    _view = null;
    _clearSources();
    _dirty = true;
  }

  @override
  void update(double dt) {
    final now = lookOf();
    if (!identical(now.look, _look) || !identical(now.scene, _scene)) {
      _look = now.look;
      _scene = now.scene;
      _dirty = true;
    }
    final count = figures().length;
    if (_dirty) {
      _dirty = false;
      _refresh();
    } else if (count != _figureCount) {
      // A role entered or left: the corner sky counts a cast sun or moon, and a time's light
      // without a figure to land on finds one now.
      _refreshCorner();
      if (_timeLight == null) _refreshTimeLight();
    }
    _figureCount = count;
    final offset = _offset;
    _set?.position.setValues(offset.dx, offset.dy);
    _hideSkyBodies(dt);
    _castGlows();
    final shade = _shade();
    _shadeGlows(shade, offset);
    _followTimeLight();
    grade.pools = _pools(offset);
    _snap = false;
  }

  void _refresh() {
    final lightsOff = _scene.lightSources == LightSources.off;
    for (final s in _sources) {
      final key = _sourceKey(s);
      final step = key == null ? null : _steps[key];
      _setGlow(s, _wanted(s, step, lightsOff: lightsOff));
    }
    _refreshCorner();
    _refreshTimeLight();
  }

  /// What [s] glows as now: a light glow ([GlowLook]), a magic glow, or nothing.
  Object? _wanted(_Source s, _StepGlow? step, {required bool lightsOff}) {
    if (step != null) {
      if (step.off) return null;
      if (step.colour != null || s.wordKind == LightWordKind.magic) {
        return _magicOf(step.colour ?? s.light.colour, step.strength);
      }
      if (s.wordKind == LightWordKind.rainbow) return rainbowGlow;
      // A light lit by a step glows as at night (an optional window by day too).
      final kind = s.kind;
      return scaledGlow(
          glowFor(kind,
              strength: step.strength,
              mood: _look.motion,
              time: kind == LightSourceKind.window
                  ? SkyTime.night
                  : skyTimeOf(_look)),
          _look.glow);
    }
    if (s.stepOnly || lightsOff || s.light.optional) return null;
    if (!skyBodyShown(s.light.kind, _look.time,
        asDrawn: _scene.skyBodies == SkyBodies.asDrawn)) {
      return null;
    }
    return switch (s.wordKind) {
      LightWordKind.magic => _magicOf(s.light.colour, LightStrength.normal),
      LightWordKind.rainbow => rainbowGlow,
      LightWordKind.source => s.light.colour == 'changing'
          ? _magicOf('changing', LightStrength.normal)
          : _coloured(stageGlow(s.kind, _look), s.light.colour),
    };
  }

  /// [glow] in the colour of the hint [colour] (its glow variant's first colour).
  GlowLook _coloured(GlowLook glow, String? colour) {
    final variant = glowVariantOf(colour);
    if (variant == null) return glow;
    final colours = _catalog.glowOf(_catalog.variant('glow', variant)).colours;
    if (colours.isEmpty) return glow;
    return GlowLook(
      kind: glow.kind,
      colour: colours.first,
      reach: glow.reach,
      core: glow.core,
      strength: glow.strength,
      twinkleHz: glow.twinkleHz,
      flickerHz: glow.flickerHz,
      rays: glow.rays,
      rayCount: glow.rayCount,
      droop: glow.droop,
    );
  }

  /// The magic glow of the colour hint [hint] (`glow.warm` without one) at [strength].
  MagicGlowLook _magicOf(String? hint, LightStrength strength) {
    final base = _catalog
        .glowOf(_catalog.variant('glow', glowVariantOf(hint) ?? 'glow.warm'));
    final scale = _look.glow.strength;
    return MagicGlowLook(
      colours: base.colours,
      cycleHz: base.cycleHz,
      strength: (base.strength * (0.55 + 0.75 * strength.value) * scale)
          .clamp(0.0, 1.0),
      reach: base.reach * _look.glow.reach.clamp(0.3, 2.0),
      pulseHz: base.pulseHz,
      sparkles: base.sparkles * _look.glow.twinkle.clamp(0.0, 1.0),
    );
  }

  void _setGlow(_Source s, Object? wanted) {
    final set = _set;
    if (set == null) return;
    switch (wanted) {
      case null:
        if (s.glow case final Fading glow) glow.stop();
        s
          ..glow = null
          ..base = null
          ..glowKey = null;
      case final GlowLook look:
        if (s.glow case final LightGlow glow when !glow.stopping) {
          glow.look = look;
        } else {
          if (s.glow case final Fading old) old.stop();
          // Its own handle on the item's image: the scene's drawings may dispose theirs while
          // this glow still fades out.
          final image = s.item?.sprite?.image.clone();
          s.glow = LightGlow(
            look: look,
            box: s.box,
            mask: image,
            mirrored: (s.item?.scale.x ?? 1) < 0,
            style: style,
            reduceMotion: _reduceMotion,
            seed: _sources.indexOf(s),
          );
          set.add(s.glow!);
        }
        s
          ..base = look
          ..glowKey = null;
      case final MagicGlowLook look:
        final key = '${look.colours.join(',')}/${look.strength}/${look.reach}';
        if (s.glowKey == key && s.glow is MagicGlow) return;
        if (s.glow case final Fading old) old.stop();
        s.glow = MagicGlow(
            look: look,
            box: s.box,
            style: style,
            reduceMotion: _reduceMotion,
            seed: _sources.indexOf(s));
        set.add(s.glow!);
        s
          ..base = null
          ..glowKey = key;
    }
  }

  // --- The corner sky and the time's light --------------------------------------------------

  /// The drawn sky bodies' kinds (shown or hidden: a hidden drawn sun still keeps the corner
  /// sun away).
  Set<LightSourceKind> get _drawnKinds => {
        for (final s in _sources)
          if (!s.stepOnly) s.kind,
        for (final role in figures().keys)
          if (roleLight(role) case final words?) lightKindOf(words.kind),
      };

  void _refreshCorner() {
    final look = _look;
    final night = look.night;
    final wants = (night
            ? look.timeLook.cornerMoon
            : look.timeLook.cornerSun) &&
        // No sun added to snow, rain or storm, no moon where the weather hides the stars.
        (night ? look.stars > 0 : look.weatherSunGlow >= 0.5);
    final time = skyTimeOf(look);
    final sky = cornerSky(
      time: time,
      drawn: _drawnKinds,
      busyLeft: _sources.any((s) =>
          !s.stepOnly &&
          s.box.center.dx < 0.25 * size.x &&
          s.box.center.dy < 0.3 * size.y),
      busyRight: _sources.any((s) =>
          !s.stepOnly &&
          s.box.center.dx > 0.75 * size.x &&
          s.box.center.dy < 0.3 * size.y),
    );
    final drawnSun = _sources
        .where((s) =>
            s.kind == LightSourceKind.sun && s.wordKind == LightWordKind.source)
        .firstOrNull;
    final low = lowSunAt(look.timeLook,
        drawnSun: drawnSun == null
            ? null
            : (
                x: drawnSun.box.center.dx / size.x,
                y: drawnSun.box.center.dy / size.y
              ));
    final bodies = look.bodies.clamped();
    final stars = (sky.stars * look.stars * bodies.starCount).round();
    final key = wants && (sky.sun || sky.moon || stars > 0)
        ? [
            sky.sun,
            sky.moon,
            stars,
            sky.right,
            time,
            style,
            look.motion,
            bodies.sunScale,
            bodies.moonScale,
            bodies.moonFull,
            bodies.rays,
            bodies.droop,
            look.glow.strength,
            look.glow.reach,
            low?.x,
            look.weatherGlow,
            _reduceMotion,
          ].join('/')
        : null;
    if (key == _cornerKey) return;
    _cornerKey = key;
    _corner?.stop();
    _corner = null;
    if (key == null) return;
    final weatherGlow = math.min(1.0, look.weatherGlow);
    _corner = CornerSky(
      time: time,
      sky: (sun: sky.sun, moon: sky.moon, stars: stars, right: sky.right),
      style: style,
      mood: look.motion,
      reduceMotion: _reduceMotion,
      bodies: look.bodies,
      glowScale: look.glow,
      glowFactor: (sky.sun
              ? look.timeLook.sun * look.weatherSunGlow
              : look.timeLook.moon) *
          weatherGlow,
      bodyPosition: sky.sun && low != null && drawnSun == null
          ? ui.Offset(low.x * size.x, low.y * size.y)
          : null,
      priority: -1,
    );
    add(_corner!);
  }

  RoleId? _timeLightOn;
  String? _timeLightKey;

  /// Shines the time's light, or keeps the one shining when nothing about it changed (a glow
  /// step or a lighting end must not make it fade out and in again).
  void _refreshTimeLight() {
    final light = _look.timeLook.light;
    final moon = light.side == TimeLightSide.moon;
    final shines = light.shines &&
        (!moon || _scene.lightOn != null) &&
        figures().isNotEmpty;
    final from = shines ? _timeLightFrom(moon: moon) : null;
    final target = from == null
        ? null
        : _scene.lightOn != null && figures().containsKey(_scene.lightOn)
            ? _scene.lightOn!
            : moon
                ? null
                : _farthestFrom(from);
    final strength = light.strength * math.min(1, _look.weatherGlow);
    final level = strength > 0.6
        ? LightStrength.strong
        : strength > 0.35
            ? LightStrength.normal
            : LightStrength.soft;
    final key = target == null
        ? null
        : [
            from!.dx.round(),
            from.dy.round(),
            target.value,
            light.colour,
            light.spreadDeg,
            level,
            style,
            _reduceMotion,
          ].join('/');
    if (key != null && key == _timeLightKey && _timeLight?.stopping == false) {
      return;
    }
    _timeLightKey = key;
    _timeLight?.stop();
    _timeLight = null;
    _timeLightOn = null;
    if (target == null) return;
    _timeLightOn = target;
    _timeLight = DirectedLight(
      origin: from!,
      target: figures()[target]!.stageBounds,
      colour: light.colour,
      spreadDeg: light.spreadDeg,
      strength: level,
      style: style,
      reduceMotion: _reduceMotion,
      priority: -2,
    );
    add(_timeLight!);
  }

  ui.Offset? _timeLightFrom({required bool moon}) {
    if (moon) {
      final drawn =
          _sources.where((s) => s.kind == LightSourceKind.moon).firstOrNull;
      if (drawn != null) return drawn.box.center + _offset;
      final corner = _corner;
      return corner != null && corner.sky.moon ? corner.bodyAt : null;
    }
    final drawn =
        _sources.where((s) => s.kind == LightSourceKind.sun).firstOrNull;
    final low = lowSunAt(_look.timeLook,
        drawnSun: drawn == null
            ? null
            : (
                x: (drawn.box.center.dx + _offset.dx) / size.x,
                y: (drawn.box.center.dy + _offset.dy) / size.y
              ));
    return low == null ? null : ui.Offset(low.x * size.x, low.y * size.y);
  }

  RoleId? _farthestFrom(ui.Offset from) {
    RoleId? far;
    var best = -1.0;
    figures().forEach((role, figure) {
      final d = (figure.stageBounds.center - from).distance;
      if (d > best) {
        best = d;
        far = role;
      }
    });
    return far;
  }

  void _followTimeLight() {
    final light = _timeLight, role = _timeLightOn;
    if (light == null || role == null) return;
    final figure = figures()[role];
    if (figure == null) {
      _dirty = true;
      return;
    }
    light.target = figure.stageBounds;
  }

  // --- Hiding, cast glows, the shade and the pools ------------------------------------------

  double _target(String word) => skyBodyShown(word, _look.time,
          asDrawn: _scene.skyBodies == SkyBodies.asDrawn)
      ? 1
      : 0;

  double _toward(double now, double target, double dt) {
    if (_snap || _reduceMotion) return target;
    final step = dt / 1.2;
    return now < target
        ? math.min(target, now + step)
        : math.max(target, now - step);
  }

  void _hideSkyBodies(double dt) {
    for (final s in _sources) {
      final item = s.item;
      if (item == null) continue;
      item.opacity = _toward(item.opacity, _target(s.light.kind), dt);
    }
    figures().forEach((role, figure) {
      final words = roleLight(role);
      figure.visibility = words == null
          ? 1
          : _toward(figure.visibility, _target(words.kind), dt);
    });
  }

  final Map<RoleId, FigureGlow?> _castLooks = {};

  void _castGlows() {
    final lightsOff = _scene.lightSources == LightSources.off;
    figures().forEach((role, figure) {
      final step = _steps['role:${role.value}'];
      final words = roleLight(role);
      FigureGlow? glow;
      if (step != null) {
        if (!step.off) {
          glow = (
            source: null,
            magic: _magicOf(step.colour ?? words?.colour, step.strength)
          );
        }
      } else if (words != null && !lightsOff && !words.optional) {
        if (skyBodyShown(words.kind, _look.time,
            asDrawn: _scene.skyBodies == SkyBodies.asDrawn)) {
          glow = switch (lightWordKind(words.kind)) {
            LightWordKind.magic => (
                source: null,
                magic: _magicOf(words.colour, LightStrength.normal)
              ),
            LightWordKind.rainbow => (source: null, magic: rainbowGlow),
            LightWordKind.source => words.colour == 'changing'
                ? (
                    source: null,
                    magic: _magicOf('changing', LightStrength.normal)
                  )
                : (
                    source: _coloured(stageGlow(lightKindOf(words.kind), _look),
                        words.colour),
                    magic: null
                  ),
          };
        }
      }
      _castLooks[role] = glow;
      figure.lightGlow.glow = glow;
    });
    _castLooks.removeWhere((role, _) => !figures().containsKey(role));
  }

  ({ui.Rect at, double darkness, double softness})? _shade() {
    final focus = stepShade();
    ({ui.Rect at, double darkness, double softness})? shade = focus;
    final line = _speaker;
    if (shade == null && line != null) {
      final style = line.style;
      if (line.role == null) {
        if (style.narratorVignette) {
          final s = speakerShade(ShadeCue.narrator, LightStrength.normal);
          shade =
              (at: ui.Rect.zero, darkness: s.darkness, softness: s.softness);
        }
      } else if (figures()[line.role] case final figure?) {
        final cue = switch (style) {
          SpeakerCueStyle.spotlight => ShadeCue.spotlight,
          SpeakerCueStyle.glow => ShadeCue.glow,
          _ => ShadeCue.motion,
        };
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

  void _shadeGlows(({ui.Rect at, double darkness, double softness})? shade,
      ui.Offset offset) {
    for (final s in _sources) {
      final base = s.base;
      if (base == null) continue;
      if (s.glow case final LightGlow glow when !glow.stopping) {
        final lit =
            shade == null || _inEllipse(shade.at, s.box.center + offset);
        final look = lit ? base : shadedGlow(base, shade.darkness);
        if (glow.look.strength != look.strength) glow.look = look;
      }
    }
  }

  List<LightPool> _pools(ui.Offset offset) {
    final pools = <LightPool>[...stepPools()];
    // A role a glow step lights or a glowing cast figure keeps its light at night (K4).
    figures().forEach((role, figure) {
      final glow = _castLooks[role];
      if (glow == null) return;
      final box = figure.stageBounds;
      final strength = glow.magic != null ? 0.8 : glow.source!.strength;
      if (glow.magic == null && !keepsPool(glow.source!, night: _look.night)) {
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
    if (_timeLight case final light? when !light.stopping) {
      final box = light.target;
      pools.add((
        at: box.center,
        radius: box.height * 0.8,
        strength: _look.timeLook.light.pool * math.min(1, _look.weatherGlow),
      ));
    }
    if (_corner case final corner? when corner.sky.moon && !corner.stopping) {
      pools.add((
        at: corner.bodyAt,
        radius: 160 * _look.bodies.clamped().moonScale,
        strength: math.min(0.9, 0.6 * _look.timeLook.moon * _look.weatherGlow),
      ));
    }
    final lit = <LightPool>[
      for (final s in _sources)
        if (s.glow case final LightGlow glow
            when !glow.stopping && keepsPool(glow.look, night: _look.night))
          (
            at: s.box.center + offset,
            radius: math.max(s.box.width, s.box.height) /
                2 *
                (1 + glow.look.reach) *
                0.9,
            strength: math.min(0.9, glow.look.strength * 1.1),
          )
        else if (s.glow case final MagicGlow glow when !glow.stopping)
          (
            at: s.box.center + offset,
            radius: math.max(s.box.width, s.box.height) * 0.75,
            strength: 0.7,
          ),
    ]..sort((a, b) => b.strength.compareTo(a.strength));
    return [...pools, ...lit].take(3).toList();
  }

  // --- For the cast shadows (plan shadows) ---------------------------------------------------

  /// The drawn lights that cast shadows now (plan shadows, Decision 1): the time's light (the
  /// low sun of a sunrise or sunset, the moonlight of a moonlit night where a moon shows), each
  /// drawn lamp, candle, fire or window and each glowing cast figure keeping a pool in the dark,
  /// and the mild level's sun when a drawn or corner sun shows or the weather is sunny by day.
  List<CastLight> castLights() {
    final lights = <CastLight>[];
    final time = _look.timeLook.light;
    if (time.shines) {
      final moon = time.side == TimeLightSide.moon;
      if (_timeLightFrom(moon: moon) case final from?) {
        lights.add(castLight(moon ? CastLightKind.moon : CastLightKind.lowSun,
            x: from.dx,
            y: from.dy,
            strength: time.strength * math.min(1, _look.weatherGlow)));
      }
    }
    final offset = _offset;
    if (_look.night) {
      for (final s in _sources) {
        if (s.glow case final LightGlow glow
            when !glow.stopping && keepsPool(glow.look, night: true)) {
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
    if (_mildSun(offset) case final sun?) lights.add(sun);
    return lights;
  }

  /// The mild level's sun (plan shadows, Outcome 1): a drawn sun shown, the corner sun shown,
  /// or the weather `sunny` by day; null for none.
  CastLight? _mildSun(ui.Offset offset) {
    if (_look.night) return null;
    final time = _look.time;
    final asDrawn = _scene.skyBodies == SkyBodies.asDrawn;
    ui.Offset? at;
    var drawn = false;
    for (final s in _sources) {
      if (s.stepOnly ||
          s.kind != LightSourceKind.sun ||
          s.wordKind != LightWordKind.source ||
          !skyBodyShown('sun', time, asDrawn: asDrawn) ||
          (s.item?.opacity ?? 1) < 0.5) {
        continue;
      }
      drawn = true;
      at = s.box.center + offset;
      break;
    }
    if (!drawn) {
      figures().forEach((role, figure) {
        final words = roleLight(role);
        if (drawn ||
            words == null ||
            lightKindOf(words.kind) != LightSourceKind.sun) {
          return;
        }
        if (figure.visibility < 0.5) return;
        drawn = true;
        at = figure.stageBounds.center;
      });
    }
    final corner = this.corner;
    // The corner sun counts while the weather doesn't dim it (a cloudy or foggy day still shows
    // it, dimmed: no shadows there).
    final cornerSun = corner != null &&
        corner.sky.sun &&
        _look.weatherSunGlow >= ShadowTuning.minCornerSunGlow;
    if (!drawn && cornerSun) at = corner.bodyAt;
    final sunny = _scene.weather.id == 'sunny';
    return mildSunOf((
      drawnSun: drawn,
      cornerSun: cornerSun,
      sunEffect: false,
      sunnyWeather: sunny,
    ), x: at?.dx ?? double.nan, y: at?.dy ?? double.nan);
  }

  // --- For tests and the probe ----------------------------------------------------------------

  /// The glows drawn for the scene's light sources now (not fading out).
  List<Component> get sourceGlows => [
        for (final s in _sources)
          if (s.glow case final g? when g is! Fading || !g.stopping) g,
      ];

  /// The corner sky shown now; null for none.
  CornerSky? get corner => _corner?.stopping == false ? _corner : null;

  /// The time's directed light now; null for none.
  DirectedLight? get timeLight =>
      _timeLight?.stopping == false ? _timeLight : null;

  /// The scene's light sources: their light words, and whether a layer or item shows them.
  List<({LightWords light, double shown, bool glows})> get sources => [
        for (final s in _sources.where((s) => !s.stepOnly))
          (
            light: s.light,
            shown: s.item?.opacity ?? 1,
            glows: s.glow != null &&
                (s.glow is! Fading || !(s.glow! as Fading).stopping),
          ),
      ];
}
