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
import '../domain/stage_light_source.dart';
import 'figure_light_glow.dart';
import 'lit_backdrop.dart';
import 'plate_sky_cover.dart';
import 'lit_sprite.dart';

/// A drawn light source of the scene: what it is, where it stands in its view (stage units,
/// relative to the view), the layer or canvas item that shows it (null: painted on the drawing),
/// and the glow drawn for it now.
class _Source {
  _Source(this.light, this.box,
      {this.item, this.figure, this.cover, this.stepOnly = false});

  final LightWords light;

  /// A scenery figure without a light word: it glows only while a glow step lights it.
  final bool stepOnly;

  /// Where it stands now (a sun or moon layer travels its arc in a change of time).
  ui.Rect box;
  final SpriteComponent? item;
  final FigureRef? figure;

  /// The sky over a sun, moon or star painted on the drawing, which hides it like a layer's
  /// opacity does.
  final PlateSkyCover? cover;

  /// Whether the lights have set [cover] once.
  bool coverSet = false;

  /// How far it shows now (0..1): a layer's or canvas item's opacity, a painted sky body's cover;
  /// anything else painted on the drawing always shows.
  double get shown => item?.opacity ?? (1 - (cover?.hidden ?? 0));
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

/// A drawn window of a room that gives light now: the window ([source]) with where it is
/// ([box], stage units), where its patch lies on the floor ([patch]), the patch's [strength]
/// and [colour] (ARGB), and how strongly its light shows as a shaft by itself ([beam], 0: not
/// at all).
typedef _RoomWindow = ({
  _Source source,
  ui.Rect box,
  ui.Offset patch,
  double strength,
  int colour,
  double beam,
});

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
///   2026-12-30; [defaultStarSky]); `light:star` asks for more ([addStars]).
/// - The time's light (plan lights-quick-wins, Decision 2): a pool of light on the scene's
///   `lightOn` role while it is on stage, following it; no beam, and no pool when the scene names
///   no role. Its sun or moon only places the cast shadows ([castLights]).
/// - The speaker's light (Decision 8): the grade darkens the stage outside the speaker's
///   ellipse (spotlight, glow) or evenly (the narrator); light sources outside it darken with
///   it ([shadedGlow]); a focus spotlight of a step wins over it.
/// - Up to three pools of light keep the night lit where it shines (the looks spike's K12: the
///   steps' targets first, then the time's light, then the strongest sources).
/// - Drawn windows give light by the time of day ([windowLook]; owner, 2026-12-31): a glow and
///   a little light around them outdoors, a patch on a room's floor, and in a room a shaft down
///   to each patch from the two biggest windows ([windowBeams], drawn by `LightingSteps`).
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
  final Map<RoleId, LitSprite> Function() figures;

  /// The light words of the figure a role plays with now.
  final LightWords? Function(RoleId role) roleLight;

  /// The scene's look now (its start, a look step, the time a night or day step set): read
  /// every frame, a new one refreshes the lights.
  final ({StageLook look, SceneLook scene}) Function() lookOf;

  LookCatalog _catalog = LookCatalog.empty();
  bool _reduceMotion = false;

  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool reduce) {
    _reduceMotion = reduce;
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

  StageLook _look = StageLook.plain;
  SceneLook _scene = SceneLook.plain;
  LitBackdrop? _view;
  PositionComponent? _set;
  final List<_Source> _sources = [];
  final Map<String, _StepGlow> _steps = {};
  final Map<String, MagicGlow> _pointGlows = {};
  ({RoleId? role, ShadeCue? cue})? _speaker;
  bool _dirty = false;
  bool _snap = true;

  /// Plays the lights with [catalog]'s glow colours.
  void use(LookCatalog catalog) {
    _catalog = catalog;
    _dirty = true;
  }

  /// A new scene: its glow steps end; its sources come with its view ([attach]).
  void begin() {
    _goHome();
    _effectStars.clear();
    _windowAsks.clear();
    _skyClaims.clear();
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
  void attach(LitBackdrop view) {
    if (identical(view, _view)) return;
    _detached = false;
    _view = view;
    _clearSources();
    _sources.addAll(_sourcesOf(view));
    _set = PositionComponent(size: size.clone());
    add(_set!);
    _snap = true;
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
            null => null,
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

  List<_Source> _sourcesOf(LitBackdrop view) {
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
                    area.top + box.bottom * area.height),
                cover: _isSkyBody(words.kind)
                    ? view.skyCovers
                        .where((c) => c.box == box)
                        .firstOrNull
                        ?.cover
                    : null));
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
    _goHome();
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
    _detached = true;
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
    // The windows' glow follows the rig too (a moon's key that comes or goes on a change of
    // time's way without a new look).
    final rigKey = grade.rig.key;
    final windowRig = (
      grade.indoors,
      grade.rig.isAsDrawn,
      _moonlit,
      _moonlit ? rigKey.colour : 0
    );
    if (windowRig != _windowRig) {
      _windowRig = windowRig;
      _dirty = true;
    }
    if (_dirty) {
      _dirty = false;
      _refresh();
    }
    final offset = _offset;
    _set?.position.setValues(offset.dx, offset.dy);
    _hideSkyBodies(dt);
    _drawnKey(offset);
    _starLights(offset);
    _castGlows();
    _boostRainbows();
    final shade = _shade();
    _shadeGlows(shade, offset);
    _clock += dt;
    grade.picture = _picture(offset);
    _chooseLights(offset);
    _contourGlows();
    _snapped = _snap;
    _snap = false;
  }

  void _refresh() {
    final lightsOff = _scene.lightSources == LightSources.off;
    for (final s in _sources) {
      final key = _sourceKey(s);
      final step = key == null ? null : _steps[key];
      _setGlow(s, _wanted(s, step, lightsOff: lightsOff));
    }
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
    // (A window in changing colours is none here: it keeps its magic glow, below.)
    if (_isWindow(s)) return _windowGlowOf(s, lightsOff: lightsOff);
    if (s.stepOnly || lightsOff || s.light.optional) return null;
    if (!_shows(s.light.kind)) return null;
    return switch (s.wordKind) {
      LightWordKind.magic => _magicOf(s.light.colour, LightStrength.normal),
      LightWordKind.rainbow => rainbowGlow,
      LightWordKind.source => s.light.colour == 'changing'
          ? _magicOf('changing', LightStrength.normal)
          : _coloured(_defaultGlow(s.kind, s.light.kind), s.light.colour),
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
            reduceMotion: _reduceMotion,
            seed: _sources.indexOf(s));
        set.add(s.glow!);
        s
          ..base = null
          ..glowKey = key;
    }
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
    final on = _scene.lightOn;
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

  /// The stage opening on the stage now (the whole stage without a drawing).
  ui.Rect _picture(ui.Offset offset) {
    final rect = _view?.pictureRect;
    if (rect == null) {
      return const ui.Rect.fromLTWH(
          0, 0, StageGeometry.width, StageGeometry.height);
    }
    return rect.shift(offset);
  }

  /// The drawn sun or moon shown now (stage units), for where the key's shadows point from; null
  /// for none.
  ui.Offset? _drawnBody(LightSourceKind kind) {
    final bodies = _drawnBodies(kind, _offset);
    if (bodies.isEmpty) return null;
    return bodies
        .reduce((a, b) => b.width * b.height > a.width * a.height ? b : a)
        .center;
  }

  // --- Hiding, cast glows, the shade and the pools ------------------------------------------

  double _target(String word) => _shows(word) ? 1 : 0;

  /// Whether a sky body of the light word [word] shows now: by the time, the scene's
  /// `skyBodies` and the lights the steps added ([claimSky]).
  bool _shows(String word) => skyBodyShown(word, _look.timeLook,
      asDrawn: _scene.skyBodies == SkyBodies.asDrawn, claim: _skyClaim);

  /// The sky claim that counts now: the one made last, leaving out the stars' while the time
  /// shows no stars (`light:star` shows none by day, so it takes no sun away either).
  SkyClaim? get _skyClaim {
    final stars = skyBodyShown('star', _look.timeLook);
    for (final c in _skyClaims.values.toList().reversed) {
      if (!c.whileStars || stars) return c.claim;
    }
    return null;
  }

  /// Whether an added light alone shows a sky body of [word] now (the time would hide it):
  /// it glows as at its own time of day.
  bool _broughtOut(String word) =>
      _isSkyBody(word) &&
      _scene.skyBodies != SkyBodies.asDrawn &&
      _shows(word) &&
      !skyBodyShown(word, _look.timeLook);

  /// The default glow of a light source of [kind] with the light word [word]: the look's
  /// ([stageGlow]); a sky body an added light brought out glows as by its day or its night.
  GlowLook _defaultGlow(LightSourceKind kind, String word) => _broughtOut(word)
      ? scaledGlow(
          glowFor(kind,
              mood: _look.motion,
              time: kind == LightSourceKind.sun ? SkyTime.day : SkyTime.night),
          _look.glow)
      : stageGlow(kind, _look);

  static bool _isSkyBody(String word) =>
      lightWordKind(word) == LightWordKind.source &&
      const {
        LightSourceKind.sun,
        LightSourceKind.moon,
        LightSourceKind.star,
      }.contains(lightKindOf(word));

  final _skyClaims = <String, ({SkyClaim claim, bool whileStars})>{};

  /// The light effect [key] claims the sky until [endSkyClaim] (owner, 2026-12-31: sunshine
  /// shows the sun and hides the moon and the stars, a night light the other way round); the
  /// claim made last counts. With [whileStars] (the stars' effect) it counts only while the
  /// time shows stars.
  void claimSky(String key, SkyClaim claim, {bool whileStars = false}) {
    _skyClaims
      ..remove(key)
      ..[key] = (claim: claim, whileStars: whileStars);
    _dirty = true;
  }

  /// Ends the sky claim of the light effect [key].
  void endSkyClaim(String key) {
    if (_skyClaims.remove(key) != null) _dirty = true;
  }

  double _toward(double now, double target, double dt) {
    if (_snap || _reduceMotion) return target;
    final step = dt / 1.2;
    return now < target
        ? math.min(target, now + step)
        : math.max(target, now - step);
  }

  void _hideSkyBodies(double dt) {
    for (final s in _sources) {
      // A sun, moon or star painted on the drawing hides under its cover of sky (owner,
      // 2026-12-31: "the sun should not be visible at night even a drawn one").
      // Its patch is read after the view is built: the first time it is there, it stands as
      // the time has it at once, as a layer does at a scene's start (code review).
      if (s.cover case final cover? when cover.ready) {
        final target = _target(s.light.kind);
        cover.hidden =
            s.coverSet ? 1 - _toward(1 - cover.hidden, target, dt) : 1 - target;
        s.coverSet = true;
      }
      final item = s.item;
      if (item == null) continue;
      item.opacity = _toward(item.opacity, _target(s.light.kind), dt);
    }
    figures().forEach((role, figure) {
      final words = roleLight(role);
      figure.light.visibility = words == null
          ? 1
          : _toward(figure.light.visibility, _target(words.kind), dt);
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
        if (_shows(words.kind)) {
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
                    source: _coloured(
                        _defaultGlow(lightKindOf(words.kind), words.kind),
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
        ..reduceMotion = _reduceMotion;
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
    return pools;
  }

  // --- The key from a drawn sun or moon (plan light-sources-and-shapes, T3) ------------------

  /// Whether the scene look layer is on a change of time's way (the stage sets it): the key
  /// follows the time then, and a drawn sun or moon layer travels its arc.
  bool Function() journeying = () => false;

  /// The home places of the layers travelling now (put back at the next scene).
  final Map<_Source, ({Vector2 position, ui.Rect box})> _homes = {};

  /// The drawn suns or moons shown now (stage units): plate areas, layers, canvas items and
  /// cast figures of [kind]; the larger one decides the key's arc (Decision 10).
  List<ui.Rect> _drawnBodies(LightSourceKind kind, ui.Offset offset) {
    final found = <ui.Rect>[
      for (final s in _sources)
        if (!s.stepOnly &&
            s.kind == kind &&
            s.wordKind == LightWordKind.source &&
            (s.item?.opacity ?? 1) >= 0.5)
          s.box.shift(offset),
    ];
    figures().forEach((role, figure) {
      final words = roleLight(role);
      if (words == null ||
          lightKindOf(words.kind) != kind ||
          lightWordKind(words.kind) != LightWordKind.source ||
          figure.light.visibility < 0.5) {
        return;
      }
      found.add(figure.stageBounds);
    });
    return found;
  }

  /// The drawn body is the key's place: the larger drawn sun (by day) or moon (at night) sets
  /// the key's arc ([arcOfPlace] in the picture); on a change of time's way the key follows the
  /// time and a sun or moon layer travels along the arc's path ([placeOfArc]) instead.
  void _drawnKey(ui.Offset offset) {
    final key = grade.rig.key;
    final kind = key.moon ? LightSourceKind.moon : LightSourceKind.sun;
    if (journeying()) {
      grade.drawnArc = null;
      _travel(offset);
      return;
    }
    if (key.strength <= 0) {
      grade.drawnArc = null;
      return;
    }
    final bodies = _drawnBodies(kind, offset);
    if (bodies.isEmpty) {
      grade.drawnArc = null;
      return;
    }
    final body = bodies
        .reduce((a, b) => b.width * b.height > a.width * a.height ? b : a);
    final picture = _picture(offset);
    grade.drawnArc = arcOfPlace((body.center.dx - picture.left) / picture.width,
        (body.center.dy - picture.top) / picture.height);
  }

  /// Moves each sun or moon layer along the key's arc while the time changes (Decision 7: one
  /// painted on the plate only dims); the layer of the other body keeps its place and fades.
  void _travel(ui.Offset offset) {
    final key = grade.shownRig.key;
    final picture = _picture(offset);
    for (final s in _sources) {
      final item = s.item;
      if (item == null ||
          s.stepOnly ||
          s.wordKind != LightWordKind.source ||
          s.kind != (key.moon ? LightSourceKind.moon : LightSourceKind.sun)) {
        continue;
      }
      final home = _homes.putIfAbsent(
          s, () => (position: item.position.clone(), box: s.box));
      final at = placeOfArc(key.arc);
      final to = ui.Offset(picture.left + at.x * picture.width,
              picture.top + at.y * picture.height) -
          offset;
      final delta = to - home.box.center;
      item.position = home.position + Vector2(delta.dx, delta.dy);
      s.box = home.box.shift(delta);
      if (s.glow case final LightGlow glow) glow.box = s.box;
    }
  }

  /// Puts the travelled layers back at their drawn places (a new scene).
  void _goHome() {
    _homes.forEach((s, home) {
      s.item?.position = home.position;
      s.box = home.box;
      if (s.glow case final LightGlow glow) glow.box = home.box;
    });
    _homes.clear();
  }

  /// The drawn rainbow glowing now (stage units; the largest of several: on the plate, in a
  /// layer or a cast figure), whose glow rises when a story asks for a rainbow (plan
  /// weather-renderers, Decision 11; then no bow of light is drawn); null: none. One whose glow
  /// is off (the scene's lights off, a step, the time) doesn't count: a bow of light plays.
  ui.Rect? get drawnRainbow {
    final offset = _offset;
    ui.Rect? best;
    void take(ui.Rect box) {
      if (best == null || box.width * box.height > best!.width * best!.height) {
        best = box;
      }
    }

    for (final s in _sources) {
      if (s.wordKind != LightWordKind.rainbow ||
          s.glow is! MagicGlow ||
          (s.item?.opacity ?? 1) < 0.5) {
        continue;
      }
      take(s.box.shift(offset));
    }
    figures().forEach((role, figure) {
      if (identical(_castLooks[role]?.magic, rainbowGlow) && figure.isMounted) {
        take(figure.stageBounds);
      }
    });
    return best;
  }

  /// The factor on the drawn rainbows' glow now (plan weather-renderers: 1.6 while a story's
  /// rainbow plays, swelling with the bloom; the scene looks set it); 1 otherwise.
  double rainbowBoost = 1;

  /// Gives the drawn rainbows on the plate and in the layers their [rainbowBoost].
  void _boostRainbows() {
    for (final s in _sources) {
      if (s.wordKind == LightWordKind.rainbow && s.glow is MagicGlow) {
        (s.glow! as MagicGlow).boost = rainbowBoost;
      }
    }
  }

  // --- The windows' light (owner, 2026-12-31) ----------------------------------------------------

  /// What of the rig the windows' glow was last made from ([update]).
  (bool, bool, bool, int)? _windowRig;

  /// The window light the light effects ask for now (`light:window`), by their key.
  final Map<String, ({WindowLight light, LightTarget? only})> _windowAsks = {};

  /// Makes the scene's drawn windows give light as [light] asks, for the light effect [key]
  /// (`light:window`), until [endWindows]: all of them, or only the one [only] names. The
  /// effect asked last counts for a window.
  void askWindows(String key, WindowLight light, {LightTarget? only}) {
    _windowAsks
      ..remove(key)
      ..[key] = (light: light, only: only);
    _dirty = true;
  }

  /// What the light effects ask of the window [s] now: the ask made last that names it or
  /// every window.
  WindowLight? _askedOf(_Source s) {
    for (final ask in _windowAsks.values.toList().reversed) {
      final only = ask.only;
      if (only == null || identical(_sourceOf(only), s)) return ask.light;
    }
    return null;
  }

  /// Ends the window light of the light effect [key].
  void endWindows(String key) {
    if (_windowAsks.remove(key) != null) _dirty = true;
  }

  /// Where the drawn windows of the scene's picture are now (stage units), the biggest first;
  /// without those a glow step switched off.
  List<ui.Rect> get windowBoxes {
    final offset = _offset;
    return [
      for (final s in _sources)
        if (_isWindow(s) && !_windowOff(s)) s.box.shift(offset),
    ]..sort((a, b) => (b.width * b.height).compareTo(a.width * a.height));
  }

  /// Where the drawn window [target] names is now (stage units); null when it names none, or
  /// one a glow step switched off.
  ui.Rect? windowBoxOf(LightTarget target) {
    final s = _sourceOf(target);
    return s != null && _isWindow(s) && !_windowOff(s)
        ? s.box.shift(_offset)
        : null;
  }

  /// A drawn window that follows the windows' rule: not one in changing colours, which is a
  /// magic light like any other.
  static bool _isWindow(_Source s) =>
      !s.stepOnly &&
      s.wordKind == LightWordKind.source &&
      s.kind == LightSourceKind.window &&
      s.light.colour != 'changing';

  /// Whether a glow step switched the window [s] off.
  bool _windowOff(_Source s) => _steps[_sourceKey(s)]?.off ?? false;

  /// How the window [s] looks now ([windowLook]): by the time and the room, or as the light
  /// effect that was asked last wants it; nothing by itself while the scene's light sources
  /// are off or its rig is the picture as drawn.
  WindowLook _windowLookOf(_Source s, {required bool lightsOff}) {
    final asked = _askedOf(s);
    if (asked == null && (lightsOff || grade.rig.isAsDrawn)) return darkWindow;
    return windowLook(_look.timeLook,
        indoors: grade.indoors,
        moon: _moonlit,
        optional: s.light.optional,
        asked: asked);
  }

  /// Whether the time's key is a moon that shines (a room's window shows its light).
  bool get _moonlit {
    final key = grade.rig.key;
    return key.moon && key.shining > 0.05;
  }

  /// The colour of a shaft of light from a window now (ARGB): the key's in a room whose time
  /// has one (the moon's light; the daylight leaning toward a pale gold, [daylightShaftOf], so
  /// its shaft shows on white paper: owner, 2026-12-31, "we always want to see the beam"),
  /// else a window's own warm light.
  int get windowShaftColour {
    final key = grade.rig.key;
    final warm = _catalog.lightSource('window').colour;
    if (!grade.indoors) return warm;
    if (key.shining > 0.05) {
      return key.moon ? key.colour : daylightShaftOf(key.colour);
    }
    return darkSky(_look.timeLook) ? coldWindowColour : warm;
  }

  /// The glow of the window [s] now: its look's ([windowGlow]), in the asked colour, the
  /// scan's glow colour or, cold from outside, the moon's.
  GlowLook? _windowGlowOf(_Source s, {required bool lightsOff}) {
    final look = _windowLookOf(s, lightsOff: lightsOff);
    final colour = _askedOf(s)?.colour;
    final glow = windowGlow(_look, look,
        colour: colour, coldColour: _moonlit ? grade.rig.key.colour : null);
    if (glow == null || look.cold || colour != null) return glow;
    return _coloured(glow, s.light.colour);
  }

  // --- The night's stars (plan light-sources-and-shapes, Decision 4; owner, 2026-12-30) --------

  /// The stars the light effects ask for now, by their key.
  final Map<String, StarSky> _effectStars = {};
  StarLights? _stars;

  /// The skies that are fading out (replaced or ended), until they are gone.
  final List<StarLights> _leavingStars = [];

  /// Whether the view was taken away ([detach]: a travel's strip scrolls): no stars of the
  /// night's own then, since the pictures passing by may have drawn ones.
  bool _detached = false;

  /// The detail level's factor on the stars' number and whether they keep their halos
  /// (ADR-0037).
  double starFactor = 1;
  bool starHalos = true;

  /// The stars of light shown now (null: none).
  StarLights? get starLights => _stars;

  /// Plays the stars [sky] for the light effect [key] (`light:star`) until [endStars].
  void addStars(String key, StarSky sky) => _effectStars
    ..remove(key)
    ..[key] = sky;

  /// Ends the stars of the light effect [key].
  void endStars(String key) => _effectStars.remove(key);

  /// Whether the picture shows drawn stars: a plate light, a layer or a canvas item of the
  /// attached view, or a cast figure on stage, of kind star.
  bool get drawnStars =>
      _sources.any((s) =>
          !s.stepOnly &&
          s.wordKind == LightWordKind.source &&
          s.kind == LightSourceKind.star) ||
      figures().keys.any((role) => switch (roleLight(role)) {
            final words? => lightWordKind(words.kind) == LightWordKind.source &&
                lightKindOf(words.kind) == LightSourceKind.star,
            null => false,
          });

  /// The light the stars give the scene now (a `light:star` with `starlight yes`): its colour
  /// and how much it lifts the ambient; null for none.
  ({int colour, double strength})? get starlight {
    // A sky that fades out still lights while the next fades in, so the scene's light
    // doesn't jump when one replaces another.
    var strength = 0.0;
    for (final stars in [..._leavingStars, if (_stars case final now?) now]) {
      strength += stars.sky.starlight * stars.brightness;
    }
    strength = math.min(strength, StarSky.mostStarlight);
    return strength <= 0.005
        ? null
        : (colour: StarSky.starlightColour, strength: strength);
  }

  /// The stars wanted now and their weather's and time's dimming:
  /// - asked for (the light effect's that was asked last, else the scene's `stars` variant's:
  ///   a step is the later, named wish): while stars show at the time ([skyBodyShown]), beside
  ///   drawn stars too;
  /// - else the night's own ([defaultStarSky]): a few faint ones when the picture shows no
  ///   drawn stars, by the weather and the time.
  ({StarSky sky, double dim})? _wantedStars() {
    final time = _look.timeLook;
    final asDrawn = _scene.skyBodies == SkyBodies.asDrawn;
    final asked = _effectStars.values.lastOrNull ??
        variantStarSky(_scene.variants['stars']?.id);
    if (asked != null) {
      return _shows('star')
          ? (
              sky: asked,
              dim: math.min(1.0, _look.stars) * math.min(1.0, time.stars)
            )
          : null;
    }
    // Sunshine a step added hides the night's own stars too.
    if (_detached || !_shows('star')) return null;
    final own = defaultStarSky(
      time: time,
      weather: _look.stars,
      drawnStars: drawnStars,
      indoors: grade.indoors,
      lightsOff: _scene.lightSources == LightSources.off,
      asDrawn: asDrawn,
    );
    return own == null ? null : (sky: own, dim: 1.0);
  }

  /// Shows the stars wanted now ([_wantedStars]) in the picture's sky, behind the figures and
  /// off a canvas picture's scenery; another sky fades in while the last one fades out.
  void _starLights(ui.Offset offset) {
    final wanted = _wantedStars();
    final sky = wanted?.sky
        .withCount(math.max(1, (wanted.sky.count * starFactor).round()));
    final picture = _picture(offset);
    if (_stars case final stars? when sky == null || stars.sky != sky) {
      stars.stop();
      _leavingStars.add(stars);
      _stars = null;
    }
    // A cut takes the old skies along at once; a fading one stays in its picture.
    for (final leaving in _leavingStars) {
      if (_snap) {
        leaving.removeFromParent();
      } else {
        leaving
          ..picture = picture
          ..reduceMotion = _reduceMotion;
      }
    }
    _leavingStars.removeWhere((s) => _snap || s.gone);
    if (sky == null) return;
    final bodies = _look.bodies.clamped();
    final stars = _stars ??= () {
      final made = StarLights(
        sky: sky,
        picture: picture,
        avoid: _starAvoid(offset),
        cover: () => [
          for (final f in figures().values) f.stageBounds,
          ..._drawnInSky(_offset),
        ],
        starSize: bodies.starSize,
        halos: starHalos,
        reduceMotion: _reduceMotion,
        snap: _snap,
      );
      add(made);
      return made;
    }();
    // Another view's picture has its own scenery and sky, and a sky body the time shows or
    // hides changes it: the stars find their places again (only those that have to move).
    final placement = _starPlacement();
    if (!_same(_starsPlacedFor, placement)) {
      stars
        ..picture = picture
        ..place(_starAvoid(offset));
      _starsPlacedFor = placement;
    }
    stars
      ..picture = picture
      ..dim = wanted!.dim
      ..twinkle = _look.glow.twinkle
      ..reduceMotion = _reduceMotion;
  }

  /// What the stars were placed for ([_starPlacement]).
  List<Object?> _starsPlacedFor = const [];

  /// The view's drawn lights that show in the sky now (a sun, a moon, drawn stars, a lamp, a
  /// rainbow; on the plate, as a layer or a canvas item): not one the time hides (a sun layer
  /// at night), nor scenery that only a glow step lights.
  Iterable<_Source> get _skySources =>
      _sources.where((s) => !s.stepOnly && s.shown >= 0.5);

  /// [boxes], each with its margin ([starClearance]): no star stands on what is drawn in the
  /// sky or leans against it (owner, 2026-12-30).
  static List<ui.Rect> _withClearance(Iterable<ui.Rect> boxes) => [
        for (final box in boxes)
          box.inflate(starClearance(box.width, box.height)),
      ];

  /// What is drawn in the picture's sky where it stands now (a cloud drifts, a sun travels):
  /// the drawn lights that show and the drawn clouds. No star is drawn there.
  List<ui.Rect> _drawnInSky(ui.Offset offset) => _withClearance([
        for (final s in _skySources) s.box.shift(offset),
        ...?_view?.cloudBoxes,
      ]);

  /// Where no star is placed: a canvas picture's items and what is drawn in the sky, a sun or
  /// moon on its way (a change of time) at its drawn place, where it stands again afterwards.
  List<ui.Rect> _starAvoid(ui.Offset offset) => [
        if (_view case final view? when view.backdrop is CanvasBackdrop)
          for (final item in view.items)
            _localBox(item).shift(offset).inflate(6),
        ..._withClearance([
          for (final s in _skySources) (_homes[s]?.box ?? s.box).shift(offset),
          ...?_view?.cloudBoxes,
        ]),
      ];

  /// What the stars' places depend on: the view (once it stands on the stage, so its boxes
  /// are where they show) and the drawn lights that show, at their drawn places. A cloud's
  /// drift is not among them: the stars it passes are hidden, not moved.
  List<Object?> _starPlacement() => [
        _view,
        _view?.isMounted ?? false,
        for (final s in _skySources) ...[s, _homes[s]?.box ?? s.box],
      ];

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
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
  /// light that glows now lifts its box to "as drawn" in the dark (ambient + practical reaches
  /// 1 inside it, inner up to 0.9), with its source's colour, reach and flicker. Sky bodies give
  /// the key, a rainbow lights only itself (Decision 11), a window gives a patch indoors.
  List<PracticalCandidate> _drawnPracticals(ui.Offset offset) {
    final rig = grade.shownRig;
    final need = (1 - rig.ambientLuminance).clamp(0.0, 1.0);
    if (rig.isAsDrawn || need < 0.08) return const [];
    const w = StageGeometry.width, h = StageGeometry.height;
    final out = <PracticalCandidate>[];
    var n = 0;
    for (final s in _sources) {
      final glow = s.glow;
      final shown = switch (glow) {
        final LightGlow g => !g.stopping,
        final MagicGlow g => !g.stopping,
        _ => false,
      };
      if (!shown) continue;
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
      final source = _catalog.lightSource(word);
      final box = s.box.shift(offset);
      final half = math.max(box.width, box.height) / 2 / h;
      final radius =
          math.max(source.drawnRadius(box.longestSide / h), half * 1.2);
      final flicker = _reduceMotion ? 1.0 : source.flickerAt(_clock, seed: n);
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
          inner: (half / radius).clamp(source.inner, 0.9),
        ),
      ));
    }
    return out;
  }

  /// The most windows that give light around themselves outdoors (the biggest ones).
  static const int maxWindowLights = 3;

  /// The light of the drawn windows on the stage ([windowLook]; owner, 2026-12-31):
  /// - in a room by its setting a patch of light on the floor beside each (plan
  ///   light-sources-and-shapes, "Rooms"; the key itself is off indoors): the key's by day and
  ///   under a moon, or the one a `light:window` asks for;
  /// - outdoors, where a window glows from inside, a little of its warm light around and
  ///   below it, as strong as the stage is dark, for the biggest [maxWindowLights] windows.
  /// A window a glow step switched off gives none of its own (the key's patch stays).
  List<PracticalCandidate> _windowPatches(ui.Offset offset) {
    final rig = grade.shownRig;
    final lightsOff = _scene.lightSources == LightSources.off;
    const w = StageGeometry.width, h = StageGeometry.height;
    final window = _catalog.lightSource('window');
    final need = (1 - rig.ambientLuminance).clamp(0.0, 1.0);
    final off = _windowOff;
    final out = <PracticalCandidate>[];
    var n = 0;
    if (grade.indoors) {
      for (final r in _roomWindows(offset)) {
        out.add((
          name: 'window#${n++}',
          practical: Practical(
            x: r.patch.dx / w,
            y: r.patch.dy / h,
            rx: window.radius,
            ry: window.radiusY,
            colour: r.colour,
            strength: r.strength,
            inner: window.inner,
          ),
        ));
      }
      return out;
    }
    if (need < 0.08 || rig.isAsDrawn) return out;
    final windows = [
      for (final s in _sources)
        if (_isWindow(s) && !off(s)) s,
    ]..sort((a, b) =>
        (b.box.width * b.box.height).compareTo(a.box.width * a.box.height));
    for (final s in windows.take(maxWindowLights)) {
      final look = _windowLookOf(s, lightsOff: lightsOff);
      if (look.spill <= 0) continue;
      final box = s.box.shift(offset);
      final half = math.max(box.width, box.height) / 2 / h;
      final radius = math.max(half * 2.6, 0.09);
      out.add((
        name: 'window#${n++}',
        practical: Practical(
          x: box.center.dx / w,
          y: (box.center.dy + box.height * 0.35) / h,
          rx: radius,
          ry: radius,
          colour: _askedOf(s)?.colour ?? window.colour,
          strength: (need * look.spill).clamp(0.0, 1.0),
          inner: (half / radius).clamp(0.2, 0.6),
        ),
      ));
    }
    return out;
  }

  /// The drawn windows of a room that give light now ([_windowPatches]; none outside a room),
  /// each a [_RoomWindow]. The patch is the key's by day and under a moon, or the one a
  /// `light:window` asks for; a window a glow step switched off keeps only the key's patch and
  /// no shaft; while the scene's light sources are off or its rig is the picture as drawn,
  /// only an asked window light shows as a shaft.
  List<_RoomWindow> _roomWindows(ui.Offset offset) {
    if (!grade.indoors) return const [];
    final key = grade.rig.key;
    final lightsOff = _scene.lightSources == LightSources.off;
    const h = StageGeometry.height;
    final window = _catalog.lightSource('window');
    final daylight = key.shining > 0.05 ? math.min(0.7, key.shining) : 0.0;
    final quiet = lightsOff || grade.rig.isAsDrawn;
    final out = <_RoomWindow>[];
    for (final s in _sources) {
      if (!_isWindow(s)) continue;
      final off = _windowOff(s);
      final look = off ? darkWindow : _windowLookOf(s, lightsOff: lightsOff);
      final own = look.patch ?? 0.0;
      final strength = math.max(daylight, own);
      if (strength <= 0.05) continue;
      final box = s.box.shift(offset);
      out.add((
        source: s,
        box: box,
        patch: ui.Offset(box.center.dx,
            math.min(h * 0.92, math.max(box.bottom + h * 0.08, h * 0.75))),
        strength: strength,
        colour: (own > daylight ? _askedOf(s)?.colour : null) ??
            (key.shining > 0.05
                ? key.colour
                : look.cold
                    ? coldWindowColour
                    : window.colour),
        beam: off ? 0.0 : math.max(quiet ? 0.0 : daylight, own),
      ));
    }
    return out;
  }

  /// The most windows whose light shows as a shaft (the biggest ones): an asked one's
  /// (`light:window` with `beam: visible`) and the room's own ([windowBeams]) together.
  static const int maxWindowShafts = 2;

  /// The widest a shaft of light leaves a window (stage units): about its patch's width on the
  /// floor (a window's patch reaches 0.22 of the stage's height to each side), so a very wide
  /// window's shaft stays a shaft and lands on its patch.
  static const double maxWindowShaftWidth = StageGeometry.height * 0.45;

  /// Where a shaft of light from the window [box] comes from and where it lands (stage units):
  /// from the window's middle into the stage, away from the nearer side, down to the floor
  /// beside it, or onto [onto] (a role a `light:window` aims at); and how wide it leaves the
  /// window ([width]: the window's width, at most [maxWindowShaftWidth]; owner, 2026-12-31:
  /// "full window width without the dot"). One rule for the shafts a story asks for and the
  /// ones a room's windows give by themselves.
  static ({ui.Offset origin, ui.Rect target, double width}) windowShaft(
      ui.Rect box,
      {ui.Rect? onto}) {
    const w = StageGeometry.width, h = StageGeometry.height;
    final side = box.center.dx < w / 2 ? 1.0 : -1.0;
    return (
      origin: box.center,
      target: onto ??
          ui.Rect.fromCenter(
              center: ui.Offset(
                  (box.center.dx + side * h * 0.1).clamp(0.0, w), h * 0.82),
              width: math.max(box.width * 1.6, h * 0.22),
              height: h * 0.2),
      width: math.min(box.width, maxWindowShaftWidth),
    );
  }

  /// The shafts of light a room's windows give by themselves now (owner, 2026-12-31: "when
  /// inside and light shines in from the window, we always want to see the beam"): one from
  /// each window that lays a patch on the floor ([_roomWindows]: by day, under a moon, or as a
  /// `light:window` asks), from the biggest [maxWindowShafts], with no story step. Each has its
  /// window ([window], an identity for the stage to keep its shaft by), its place and width
  /// ([windowShaft]), its patch's strength ([strength], 0..0.7) and its colour (an asked
  /// window light's, else [windowShaftColour]). A window a `light:window` draws a shaft from
  /// has none of these, and the windows it draws them from count toward [maxWindowShafts], so
  /// no window has two shafts and no room more than two. None outdoors, on a moonless night
  /// (its faint cold glow lays no patch), in a dark room or pitch black, while the scene's
  /// light sources are off, in a rig as drawn, and from a window a glow step switched off.
  List<
      ({
        Object window,
        ui.Offset origin,
        ui.Rect target,
        double width,
        double strength,
        int colour,
      })> get windowBeams {
    final room = _roomWindows(_offset);
    if (room.isEmpty) return const [];
    final asked = _sources
        .where((s) =>
            _isWindow(s) && !_windowOff(s) && (_askedOf(s)?.shaft ?? false))
        .length;
    final free = math.max(0, maxWindowShafts - asked);
    if (free == 0) return const [];
    final lit = [
      for (final r in room)
        if (r.beam > 0.05 && !(_askedOf(r.source)?.shaft ?? false)) r,
    ]..sort((a, b) =>
        (b.box.width * b.box.height).compareTo(a.box.width * a.box.height));
    final colour = windowShaftColour;
    return [
      for (final r in lit.take(free))
        if (windowShaft(r.box) case final at)
          (
            window: r.source,
            origin: at.origin,
            target: at.target,
            width: at.width,
            strength: math.min(0.7, r.beam),
            colour: _askedOf(r.source)?.colour ?? colour,
          ),
    ];
  }

  /// Whether the last frame began a scene's light afresh (a new scene or view): what the
  /// lights show then is there at once, without fading in.
  bool get snapped => _snapped;
  bool _snapped = true;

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
  void _chooseLights(ui.Offset offset) {
    final pools = _pools(offset);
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
      ..._drawnPracticals(offset),
      ..._windowPatches(offset),
    ];
    final chosen = choosePracticals(candidates, max: budget);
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
          _drawnBody(rig.key.moon ? LightSourceKind.moon : LightSourceKind.sun);
      final strength = rig.shadows == RigShadows.soft
          ? math.min(rig.key.shining, ShadowTuning.minEffective * 0.9)
          : rig.key.shining;
      lights.add(castLight(CastLightKind.key,
          x: from?.dx ?? double.nan,
          y: from?.dy ?? double.nan,
          strength: strength,
          arc: rig.key.arc));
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

  /// The mild level's sun on a stage without a rig (plan shadows, Outcome 1): a drawn sun shown,
  /// a clear sky by day (plan lights-quick-wins, Decision 1, in place of the corner sun), or the
  /// weather `sunny` by day; null for none. With a rig its key decides.
  CastLight? _mildSun(ui.Offset offset) {
    if (_look.night || _rig != null) return null;
    ui.Offset? at;
    var drawn = false;
    for (final s in _sources) {
      if (s.stepOnly ||
          s.kind != LightSourceKind.sun ||
          s.wordKind != LightWordKind.source ||
          !_shows('sun') ||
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
        if (figure.light.visibility < 0.5) return;
        drawn = true;
        at = figure.stageBounds.center;
      });
    }
    // A clear sky by day: a weather that doesn't hide the sun (a cloudy or foggy day, sun glow
    // 0.6, casts none). Without a drawn sun the shadow lies straight under the feet.
    final clearSky = _look.weatherSunGlow >= ShadowTuning.minClearSkyGlow;
    final sunny = _scene.weather.id == 'sunny';
    return mildSunOf((
      drawnSun: drawn,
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
    final offset = _offset;
    final canvas = _view?.backdrop is CanvasBackdrop;
    final found = <({String origin, ui.Rect box})>[
      for (final s in _sources)
        if (!s.stepOnly &&
            s.kind == LightSourceKind.sun &&
            s.wordKind == LightWordKind.source &&
            (s.item?.opacity ?? 1) >= 0.5)
          (
            origin: s.item == null
                ? 'plate'
                : canvas
                    ? 'figure'
                    : 'layer',
            box: s.box.shift(offset),
          ),
    ];
    figures().forEach((role, figure) {
      final words = roleLight(role);
      if (words == null ||
          lightKindOf(words.kind) != LightSourceKind.sun ||
          lightWordKind(words.kind) != LightWordKind.source ||
          figure.light.visibility < 0.5) {
        return;
      }
      found.add((origin: 'figure', box: figure.stageBounds));
    });
    final suns = <({String origin, ui.Rect box, bool repeated})>[];
    for (final sun in found) {
      final same = suns.indexWhere((o) => _sameSun(o.box, sun.box));
      if (same < 0) {
        suns.add((origin: sun.origin, box: sun.box, repeated: false));
      } else {
        final o = suns[same];
        suns[same] = (origin: o.origin, box: o.box, repeated: true);
      }
    }
    return suns;
  }

  static bool _sameSun(ui.Rect a, ui.Rect b) {
    final overlap = a.intersect(b);
    if (overlap.width <= 0 || overlap.height <= 0) return false;
    final smaller = math.min(a.width * a.height, b.width * b.height);
    return smaller > 0 && overlap.width * overlap.height > smaller / 2;
  }

  /// The glows drawn for the scene's light sources now (not fading out).
  List<Component> get sourceGlows => [
        for (final s in _sources)
          if (s.glow case final g? when g is! Fading || !g.stopping) g,
      ];

  /// The scene's light sources: their light words, and how far each shows (a layer's or
  /// item's opacity, a painted sky body's cover).
  List<({LightWords light, double shown, bool glows})> get sources => [
        for (final s in _sources.where((s) => !s.stepOnly))
          (
            light: s.light,
            shown: s.shown,
            glows: s.glow != null &&
                (s.glow is! Fading || !(s.glow! as Fading).stopping),
          ),
      ];
}
