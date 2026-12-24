// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show AmbientSource, LightTarget, RoleId, RoleTarget;

import '../../effects/effects.dart';
import '../../effects/presentation/shadow_silhouette.dart';
import '../domain/theater_images.dart' show SpriteView;
import 'figure_component.dart';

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
/// the figure leaves the stage, at the scene's end and when the layer goes.
class StageShadows extends PositionComponent {
  StageShadows({
    required this.figures,
    required this.lights,
    required this.castsNone,
    required this.placeOf,
  }) : super(
            size: Vector2(StageGeometry.width, StageGeometry.height),
            priority: -1) {
    add(_CastLayer(this));
  }

  /// The roles on stage now.
  final Map<RoleId, FigureComponent> Function() figures;

  /// The lights that may cast shadows now.
  final List<CastLight> Function() lights;

  /// Whether a role never casts a shadow (a sky body, a light figure glowing by itself).
  final bool Function(RoleId role) castsNone;

  /// Where a placed light is on the stage now (stage units); null when it isn't there.
  final ui.Rect? Function(LightTarget target) placeOf;

  bool reduceMotion = false;

  final Map<String, _ShadowAsk> _asks = {};
  final Map<FigureComponent, ShadowSilhouette> _soft = {};
  final Map<FigureComponent, ShadowSilhouette> _hardOnes = {};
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

  /// A new scene: the asks end and every baked silhouette goes.
  void endScene() {
    _asks.clear();
    _releaseAll();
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
      // Baked here, once per figure and edge, not while drawing.
      _silhouetteOf(figure, hard: _hard(shadow, figure));
      final light = shadow.light >= 0 ? lights[shadow.light] : from;
      now.add((role: role, shadow: shadow, light: light));
    });
    _now = now;
  }

  ShadowCaster _casterOf(RoleId role, FigureComponent figure) {
    final foot = figure.absolutePosition;
    return (
      role: role.value,
      footX: foot.x,
      footY: foot.y,
      width: figure.currentWidth,
      height: figure.currentHeight,
      lift: figure.lift,
      view: switch (figure.orientation.view) {
        SpriteView.side => CasterView.side,
        SpriteView.top => CasterView.top,
        _ => CasterView.front,
      },
      castsNone: castsNone(role),
    );
  }

  static bool _hard(CastShadow shadow, FigureComponent figure) =>
      shadow.blur < figure.currentHeight * 0.02;

  ShadowSilhouette _silhouetteOf(FigureComponent figure, {required bool hard}) {
    final held = hard ? _hardOnes : _soft;
    return held[figure] ??= ShadowSilhouette.ofArt(
        figure.artComponent, figure.artSize,
        blurShare: hard ? ShadowTuning.blurHard : ShadowTuning.blurSoft);
  }

  void _draw(ui.Canvas canvas) {
    final onStage = figures();
    for (final (:role, :shadow, light: _) in _now) {
      final figure = onStage[role];
      if (figure == null || !figure.isMounted) continue;
      final silhouette = _silhouetteOf(figure, hard: _hard(shadow, figure));
      final art = figure.artComponent;
      final w = figure.artSize.x, h = figure.artSize.y;
      final alpha = shadow.alpha * figure.visibility;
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
            alpha: alpha);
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
          alpha: alpha);
    }
  }

  /// The lights the last frame's shadows came from (for tests).
  List<CastLight> get castLights => _lights;

  void _releaseAll() {
    for (final silhouette in [..._soft.values, ..._hardOnes.values]) {
      silhouette.dispose();
    }
    _soft.clear();
    _hardOnes.clear();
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
