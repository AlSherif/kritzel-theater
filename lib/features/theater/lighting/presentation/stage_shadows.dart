// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show
        AmbientSource,
        EnterStep,
        LightTarget,
        RoleId,
        RoleTarget,
        StageDirection,
        TimelineStep,
        TogetherStep;

import '../../effects/effects.dart';
import 'lit_sprite.dart';

/// What a `shadow:cast` or `shadow:none` asks for one role or every figure: the [mode], the
/// placed light it casts from ([source]: null, `scene` or `sky` give a contact shadow), how
/// long the shadow lies and whether its edge is hard.
typedef _ShadowAsk = ({
  ShadowMode mode,
  LightTarget? source,
  ShadowLength length,
  bool hard,
});

/// One figure's shadow now (for drawing, tests and the probe).
typedef FigureShadow = ({RoleId role, CastShadow shadow, CastLight? light});

/// The figures' cast shadows on the stage (plan shadows, Decisions 1, 3, 5 and 7): every frame,
/// for each figure on stage, a [ShadowCaster] from its bounds, lift and view, and
/// [castShadowOf] over the lights [StageLighting] gathers; then each shadow drawn as the
/// figure's baked silhouette ([ShadowSilhouette]) with one matrix and an alpha. `shadow:cast`
/// ([force]) and `shadow:none` ([suppress]) override the rule per role or for every figure
/// until their stop, an end or the scene's end.
///
/// It sits in the grade above the scenery, the looks' back layer and the back effects, under
/// every figure, so the night darkens shadows with the stage. Its children: looming shadows on
/// the backdrop under the cast shadows, passing shadows above them (plan shadows, T5).
///
/// It owns the baked silhouettes: each is made once per figure (and edge), released once when
/// the figure leaves the stage, at the scene's end, when the detail level changes the bake's
/// size and when the layer goes.
///
/// A key's shadow (and the mild one under the feet) is drawn in the ambient's colour (plan
/// lit-figures-and-shadows, Decision 2): multiplied by [shadowTintAt] at the feet, so under the
/// grade it removes the key and leaves the ambient (blue at sunset, never grey or black). A
/// lamp's or a beam's shadow stays dark: the grade's pools light around it. The stage's
/// [detail] level bakes the silhouettes smaller (lean) and gives the figures furthest from the
/// light an oval under the feet instead (beyond four at lean, all at minimal; ADR-0037).
class StageShadows extends PositionComponent {
  StageShadows({
    required this.figures,
    required this.lights,
    required this.castsNone,
    required this.placeOf,
    required this.spriteOf,
    ({LightRig rig, ui.Rect picture}) Function()? rig,
  })  : rig = rig ?? _asDrawn,
        super(
            size: Vector2(StageGeometry.width, StageGeometry.height),
            priority: -1) {
    add(_CastLayer(this));
  }

  /// The roles on stage now.
  final Map<RoleId, LitSprite> Function() figures;

  /// The lights that may cast shadows now.
  final List<CastLight> Function() lights;

  /// Whether a role never casts a shadow (a sky body, a light figure glowing by itself).
  final bool Function(RoleId role) castsNone;

  /// Where a placed light is on the stage now (stage units); null when it isn't there.
  final ui.Rect? Function(LightTarget target) placeOf;

  /// The decoded sprite of the figure a role plays with (a looming or passing silhouette of a
  /// role off stage); null when it isn't loaded.
  final ui.Image? Function(RoleId role) spriteOf;

  /// The rig the grade shows now and the picture it is measured in (the shadows' colour).
  final ({LightRig rig, ui.Rect picture}) Function() rig;

  static ({LightRig rig, ui.Rect picture}) _asDrawn() => (
        rig: LightRig.asDrawn,
        picture:
            ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height),
      );

  /// The most looming shadows at once: a third ends the oldest.
  static const maxLooming = 2;

  DetailBudget _detail = DetailBudget.full;

  /// The stage's detail level's budget: the silhouettes' bake size and how many figures cast
  /// one (the rest an oval). A new bake size releases the silhouettes (they bake again at it).
  DetailBudget get detail => _detail;
  set detail(DetailBudget budget) {
    final rebake = budget.shadowBakeScale != _detail.shadowBakeScale;
    _detail = budget;
    if (rebake) _releaseFigures();
  }

  /// The longest side a figure's silhouette is baked at now.
  int get _bakeSide => math.max(
      16, (ShadowSilhouette.maxSide * _detail.shadowBakeScale).round());

  /// The roles whose shadow is an oval now.
  Set<RoleId> get ovals => {..._ovals};
  Set<RoleId> _ovals = const {};
  Set<RoleId> _silhouetted = const {};

  /// How much nearer to its light (stage units) a figure with an oval must stand than the
  /// furthest figure with a silhouette before they swap (8 % of the stage's width).
  static const double ovalSwapMargin = StageGeometry.width * 0.08;

  ShadowSilhouette? _oval;

  /// The soft oval every oval shadow is drawn with (baked once, small).
  ShadowSilhouette get _ovalSilhouette => _oval ??= ShadowSilhouette.ofPath(
      ui.Path()..addOval(const ui.Rect.fromLTWH(0, 0, 100, 40)),
      const ui.Size(100, 40),
      blurShare: 0.18,
      side: 64);

  final List<LoomingShadow> _looming = [];
  final List<PassingShadow> _passing = [];

  bool reduceMotion = false;

  final Map<String, _ShadowAsk> _asks = {};
  final Map<LitSprite, ShadowSilhouette> _soft = {};
  final Map<LitSprite, ShadowSilhouette> _hardOnes = {};
  List<FigureShadow> _now = const [];
  List<CastLight> _lights = const [];

  static String _keyOf(RoleId? role) => role == null ? 'all' : role.value;

  /// `shadow:cast` on [role] (null: every figure) from [source]; returns its stop (it ends only
  /// what it set).
  void Function() force(RoleId? role,
          {LightTarget? source,
          ShadowLength length = ShadowLength.normal,
          bool hard = false}) =>
      _ask(role, (
        mode: ShadowMode.forced,
        source: source is AmbientSource ? null : source,
        length: length,
        hard: hard,
      ));

  /// `shadow:none` on [role] (null: every figure); returns its stop.
  void Function() suppress(RoleId? role) => _ask(role, (
        mode: ShadowMode.none,
        source: null,
        length: ShadowLength.normal,
        hard: false,
      ));

  void Function() _ask(RoleId? role, _ShadowAsk ask) {
    final key = _keyOf(role);
    _asks[key] = ask;
    return () {
      if (identical(_asks[key], ask)) _asks.remove(key);
    };
  }

  /// A new scene: the asks end, the looming and passing shadows go, and every baked
  /// silhouette with them.
  void endScene() {
    _asks.clear();
    for (final shadow in [..._looming, ..._passing]) {
      switch (shadow) {
        case LoomingShadow(:final silhouette) ||
              PassingShadow(:final silhouette):
          silhouette.dispose();
      }
      shadow.removeFromParent();
    }
    _looming.clear();
    _passing.clear();
    _releaseAll();
  }

  // --- Looming and passing shadows (T5) -------------------------------------------------------

  /// The silhouette of [role] (its figure's art on stage, else its sprite, else the
  /// placeholder's shape) at [height] (stage units), with its drawn size; null for no role.
  ({ShadowSilhouette silhouette, ui.Size size})? _roleSilhouette(RoleId? role,
      {double height = StageGeometry.figureHeight}) {
    if (role == null) return null;
    if (figures()[role] case final figure? when figure.isMounted) {
      return (
        silhouette:
            ShadowSilhouette.ofArt(figure.art.component, figure.art.size),
        size: ui.Size(figure.currentWidth, figure.currentHeight),
      );
    }
    final image = spriteOf(role);
    if (image != null && image.height > 0) {
      final size = ui.Size(height * image.width / image.height, height);
      return (
        silhouette: ShadowSilhouette.ofImage(
            image,
            ui.Rect.fromLTWH(
                0, 0, image.width.toDouble(), image.height.toDouble()),
            size),
        size: size,
      );
    }
    // The placeholder's silhouette: a rounded card.
    final size = ui.Size(height * 0.6, height);
    return (
      silhouette: ShadowSilhouette.ofPath(
          ui.Path()
            ..addRRect(ui.RRect.fromRectAndRadius(
                ui.Offset.zero & size, ui.Radius.circular(size.width * 0.3))),
          size),
      size: size,
    );
  }

  static ({ShadowSilhouette silhouette, ui.Size size}) _shapeSilhouette(
      String? shape) {
    final known =
        shape != null && passingShapes.contains(shape) ? shape : 'blob';
    final size = shapeSize(known);
    return (
      silhouette: ShadowSilhouette.ofPath(shapePath(known), size),
      size: size
    );
  }

  /// The strongest placed light now (a looming shadow stands away from it); null for none. The
  /// key counts at a drawn sun or moon's place, never the mild sun (strength 0).
  CastLight? get _placedLight {
    CastLight? best;
    for (final light in _lights) {
      if (light.x.isNaN ||
          (light.kind == CastLightKind.key && light.strength <= 0)) {
        continue;
      }
      if (best == null || light.strength > best.strength) best = light;
    }
    return best;
  }

  /// `shadow:looming`: [role]'s silhouette (or a [shape]) [size] times as big on the backdrop
  /// behind it (off stage at [atX]/[atY], else on the side it enters from ([enterFrom]), else
  /// in the middle), away from a placed light, at [alpha]. Returns its stop.
  void Function() loom(RoleId? role,
      {String? shape,
      double size = ShadowTuning.loomBig,
      double alpha = 0.45,
      double? atX,
      double? atY,
      StageDirection? enterFrom}) {
    final made =
        (shape == null || shape == 'figure' ? _roleSilhouette(role) : null) ??
            _shapeSilhouette(shape);
    final offX = atX ??
        switch (enterFrom) {
          StageDirection.left => StageGeometry.width * 0.15,
          StageDirection.right => StageGeometry.width * 0.85,
          _ => null,
        };
    final shadow = LoomingShadow(
      silhouette: made.silhouette,
      alpha: alpha,
      reduceMotion: reduceMotion,
      at: () {
        final figure = role == null ? null : figures()[role];
        final caster = figure == null ? null : _casterOf(role!, figure);
        final place = loomingOf(caster, _placedLight,
            size: size,
            atX: caster == null ? offX : null,
            atY: caster == null ? (atY ?? StageGeometry.height * 0.85) : null);
        return (
          x: place.x + place.dx,
          y: place.y,
          width: made.size.width * size,
          height: made.size.height * size,
          mirror: (figure?.mirror ?? 1) < 0 ? -1 : 1,
        );
      },
    );
    _looming.add(shadow);
    while (_looming.where((l) => !l.stopping).length > maxLooming) {
      _looming.firstWhere((l) => !l.stopping).stop();
    }
    add(shadow);
    return shadow.stop;
  }

  /// `shadow:passing`: [role]'s silhouette (or a [shape]: bird, wings, cloud, blob; anything
  /// else a blob) sweeping across from the left ([fromLeft]) or the right at [height] (`high`,
  /// `middle`, `low`) over [seconds], at [alpha].
  void pass(RoleId? role,
      {String? shape,
      String? height,
      bool fromLeft = true,
      double seconds = 2.5,
      double alpha = 0.45}) {
    final known = shape != null && passingShapes.contains(shape);
    final made =
        (!known ? _roleSilhouette(role) : null) ?? _shapeSilhouette(shape);
    final y = StageGeometry.height *
        switch (height) {
          'high' => 0.2,
          'low' => 0.75,
          _ => 0.45,
        };
    final shadow = PassingShadow(
      silhouette: made.silhouette,
      size: made.size,
      y: y,
      seconds: seconds,
      alpha: alpha,
      fromLeft: fromLeft,
      flap: shape == 'bird' || shape == 'wings',
      reduceMotion: reduceMotion,
    );
    _passing.add(shadow);
    add(shadow);
  }

  /// The looming shadows shown now (not fading out).
  List<LoomingShadow> get looming => [
        for (final l in _looming)
          if (!l.stopping && !l.isRemoved) l
      ];

  /// The passing shadows crossing now.
  List<PassingShadow> get passing => [
        for (final p in _passing)
          if (!p.isRemoved) p
      ];

  /// The side [role] first enters from in [steps] (a looming shadow off stage stands there);
  /// null when it doesn't enter.
  static StageDirection? enterSideOf(RoleId role, List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case EnterStep(role: final r, :final from) when r == role:
          return from;
        case TogetherStep(steps: final parts):
          if (enterSideOf(role, parts) case final side?) return side;
        default:
          break;
      }
    }
    return null;
  }

  /// The shadows drawn now, one per casting figure.
  List<FigureShadow> get shadows => _now;

  /// The baked silhouettes held now (for tests).
  List<ShadowSilhouette> get silhouettes =>
      [..._soft.values, ..._hardOnes.values];

  /// The mode [role] is in now (its own ask, else every figure's, else the lights').
  ShadowMode modeOf(RoleId role) =>
      (_asks[role.value] ?? _asks['all'])?.mode ?? ShadowMode.auto;

  @override
  void update(double dt) {
    _looming.removeWhere((l) => l.isRemoved);
    _passing.removeWhere((p) => p.isRemoved);
    final onStage = figures();
    // A figure that left (an exit, a transformation's old figure) releases its silhouettes.
    for (final held in [_soft, _hardOnes]) {
      held.removeWhere((figure, silhouette) {
        if (identical(onStage[figure.role], figure)) return false;
        silhouette.dispose();
        return true;
      });
    }
    final lights = this.lights();
    _lights = lights;
    final now = <FigureShadow>[];
    onStage.forEach((role, figure) {
      if (!figure.isMounted) return;
      final ask = _asks[role.value] ?? _asks['all'];
      final caster = _casterOf(role, figure);
      CastLight? from;
      if (ask?.source case final source?) {
        final box = placeOf(source);
        if (box != null) {
          from = castLight(CastLightKind.point,
              x: box.center.dx,
              y: box.center.dy,
              strength: 0.8,
              owner: source is RoleTarget ? source.role.value : null);
        }
      }
      final shadow = castShadowOf(caster, lights,
          mode: ask?.mode ?? ShadowMode.auto,
          forcedFrom: from,
          length: ask?.length ?? ShadowLength.normal,
          hardEdge: ask?.hard ?? false);
      if (shadow == null) return;
      final light = shadow.light >= 0 ? lights[shadow.light] : from;
      now.add((role: role, shadow: shadow, light: light));
    });
    _now = now;
    // The figures nearest their light keep their silhouettes, up to the level's number; the
    // others get an oval. A figure keeps its silhouette until another stands clearly nearer
    // (by [ovalSwapMargin]), so two figures walking past each other don't swap every frame.
    final limit = _detail.silhouetteShadows;
    if (limit >= now.length) {
      _ovals = const {};
      _silhouetted = {for (final s in now) s.role};
    } else {
      final far = {
        for (final s in now) s.role: _distance(onStage[s.role]!, s.light)
      };
      final ranked = [for (final s in now) s.role]
        ..sort((a, b) => far[a]!.compareTo(far[b]!));
      final chosen = [
        for (final r in ranked)
          if (_silhouetted.contains(r)) r
      ].take(limit).toList();
      for (final r in ranked) {
        if (chosen.length >= limit) break;
        if (!chosen.contains(r)) chosen.add(r);
      }
      while (chosen.isNotEmpty) {
        final others = [
          for (final r in ranked)
            if (!chosen.contains(r)) r
        ];
        if (others.isEmpty) break;
        final furthest = chosen.reduce((a, b) => far[a]! >= far[b]! ? a : b);
        if (far[others.first]! + ovalSwapMargin >= far[furthest]!) break;
        chosen
          ..remove(furthest)
          ..add(others.first);
      }
      _silhouetted = chosen.toSet();
      _ovals = {
        for (final r in ranked)
          if (!_silhouetted.contains(r)) r
      };
    }
    for (final (:role, :shadow, light: _) in now) {
      if (_ovals.contains(role)) continue;
      // Baked here, once per figure and edge, not while drawing.
      _silhouetteOf(onStage[role]!, hard: _hard(shadow, onStage[role]!));
    }
  }

  /// How far [figure]'s feet stand from [light] (stage units; for a key without a place, how
  /// far along the stage from the key's side; smaller is nearer).
  static double _distance(LitSprite figure, CastLight? light) {
    final foot = figure.absolutePosition;
    if (light == null) return 0;
    if (!light.x.isNaN && !light.y.isNaN) {
      return math
          .sqrt(math.pow(foot.x - light.x, 2) + math.pow(foot.y - light.y, 2));
    }
    if (!light.x.isNaN) return (foot.x - light.x).abs();
    final arc = light.arc.isNaN ? 90.0 : light.arc;
    final c = math.cos(arc * math.pi / 180);
    if (c.abs() < 0.2) return (foot.x - StageGeometry.width / 2).abs();
    return c > 0 ? foot.x : StageGeometry.width - foot.x;
  }

  ShadowCaster _casterOf(RoleId role, LitSprite figure) {
    final foot = figure.absolutePosition;
    return (
      role: role.value,
      footX: foot.x,
      footY: foot.y,
      width: figure.currentWidth,
      height: figure.currentHeight,
      lift: figure.lift,
      view: switch (figure.view) {
        SpriteView.side => CasterView.side,
        SpriteView.top => CasterView.top,
        _ => CasterView.front,
      },
      castsNone: castsNone(role),
    );
  }

  static bool _hard(CastShadow shadow, LitSprite figure) =>
      shadow.blur < figure.currentHeight * 0.02;

  ShadowSilhouette _silhouetteOf(LitSprite figure, {required bool hard}) {
    final held = hard ? _hardOnes : _soft;
    return held[figure] ??= ShadowSilhouette.ofArt(
        figure.art.component, figure.art.size,
        blurShare: hard ? ShadowTuning.blurHard : ShadowTuning.blurSoft,
        side: _bakeSide);
  }

  /// The colour and alpha [shadow] from [light] is drawn with at [figure]'s feet: a key's in the
  /// ambient's colour ([shadowTintAt]), at an alpha that darkens as much as the black shadow
  /// did, never past removing the key (the ambient); others black at their alpha.
  ({int? tint, double alpha}) _paintOf(
      CastShadow shadow, CastLight? light, LitSprite figure) {
    final alpha = shadow.alpha * figure.light.visibility;
    if (light?.kind != CastLightKind.key) return (tint: null, alpha: alpha);
    final (:rig, :picture) = this.rig();
    if (rig.key.shining <= 0 || picture.width <= 0 || picture.height <= 0) {
      return (tint: null, alpha: alpha);
    }
    final foot = figure.absolutePosition;
    final tint = shadowTintAt(rig, (foot.x - picture.left) / picture.width,
        (foot.y - picture.top) / picture.height);
    final c = ui.Color(tint);
    final removed = 1 - (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b);
    return (
      tint: tint,
      // Darkens by min(alpha, removed): a faint key's shadow fades with it, never cut off.
      alpha: math.min(1.0, alpha / math.max(removed, 0.02)),
    );
  }

  /// The colour (null: black) and alpha [role]'s shadow is drawn with now; null when it casts
  /// none (for tests).
  ({int? tint, double alpha})? paintOf(RoleId role) {
    final figure = figures()[role];
    for (final s in _now) {
      if (s.role == role && figure != null) {
        return _paintOf(s.shadow, s.light, figure);
      }
    }
    return null;
  }

  void _draw(ui.Canvas canvas) {
    final onStage = figures();
    for (final (:role, :shadow, :light) in _now) {
      final figure = onStage[role];
      if (figure == null || !figure.isMounted) continue;
      final (:tint, :alpha) = _paintOf(shadow, light, figure);
      if (_ovals.contains(role)) {
        _drawOval(canvas, figure, shadow, tint: tint, alpha: alpha);
        continue;
      }
      final silhouette = _silhouetteOf(figure, hard: _hard(shadow, figure));
      final art = figure.art.component;
      final w = figure.art.size.x, h = figure.art.size.y;
      if (shadow.squash >= 1) {
        // A top view: the art's own placement, offset.
        final tl = art.absolutePositionOf(Vector2.zero());
        final tr = art.absolutePositionOf(Vector2(w, 0));
        final bl = art.absolutePositionOf(Vector2(0, h));
        silhouette.draw(canvas,
            a: tr.x - tl.x,
            b: bl.x - tl.x,
            c: tl.x + shadow.dx,
            d: tr.y - tl.y,
            e: bl.y - tl.y,
            f: tl.y + shadow.dy,
            alpha: alpha,
            tint: tint);
        continue;
      }
      // On the ground: the silhouette mirrored below the foot line (toward the viewer),
      // squashed, sheared away from the light, as wide as the art's foot edge (its mirror and
      // size), widened when lifted.
      final p0 = art.absolutePositionOf(Vector2(0, h));
      final p1 = art.absolutePositionOf(Vector2(w, h));
      final footY = figure.absolutePosition.y;
      final height = figure.currentHeight;
      final cx = (p0.x + p1.x) / 2;
      final drop = shadow.squash * height;
      silhouette.draw(canvas,
          a: shadow.widen * (p1.x - p0.x),
          b: -shadow.shear * drop,
          c: cx + shadow.widen * (p0.x - cx) + shadow.shear * drop + shadow.dx,
          d: 0,
          e: -drop,
          f: footY + drop + shadow.dy,
          alpha: alpha,
          tint: tint);
    }
  }

  /// An oval under [figure]'s feet in place of its silhouette (a lean or minimal stage): as
  /// wide as the figure, reaching along its shadow's lie, centred halfway along it.
  void _drawOval(ui.Canvas canvas, LitSprite figure, CastShadow shadow,
      {required int? tint, required double alpha}) {
    final foot = figure.absolutePosition;
    final width = figure.currentWidth * shadow.widen;
    final height = figure.currentHeight;
    final double cx, cy, rx, ry;
    if (shadow.squash >= 1) {
      // A top view: an oval at the figure's middle, offset like its drop shadow.
      final box = figure.stageBounds;
      cx = box.center.dx + shadow.dx;
      cy = box.center.dy + shadow.dy;
      rx = box.width * 0.45;
      ry = box.height * 0.45;
    } else {
      final drop = shadow.squash * height;
      final reach = shadow.shear * drop;
      cx = foot.x + reach / 2 + shadow.dx;
      cy = foot.y + drop * 0.3 + shadow.dy;
      rx = (width + reach.abs()) * 0.45;
      ry = math.max(drop * 0.45, height * 0.04);
    }
    _ovalSilhouette.draw(canvas,
        a: 2 * rx,
        b: 0,
        c: cx - rx,
        d: 0,
        e: 2 * ry,
        f: cy - ry,
        alpha: alpha,
        tint: tint);
  }

  /// The lights the last frame's shadows came from (for tests).
  List<CastLight> get castLights => _lights;

  void _releaseFigures() {
    for (final silhouette in [..._soft.values, ..._hardOnes.values]) {
      silhouette.dispose();
    }
    _soft.clear();
    _hardOnes.clear();
  }

  void _releaseAll() {
    _releaseFigures();
    _oval?.dispose();
    _oval = null;
  }

  @override
  void onRemove() {
    // Safe to run twice (a removal with the parent in the same frame): each silhouette
    // releases its image once.
    _releaseAll();
    super.onRemove();
  }
}

/// The cast shadows' own layer, between the looming shadows and the passing ones.
class _CastLayer extends Component {
  _CastLayer(this._shadows) : super(priority: 0);

  final StageShadows _shadows;

  @override
  void render(ui.Canvas canvas) => _shadows._draw(canvas);
}
