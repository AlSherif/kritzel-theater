// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;
import 'package:kritzel_theater/features/theater/lighting/lighting.dart';

/// The part `lighting` against its ports only (plan lighting-part, T3): the drawn lights and
/// the cast shadows play with figures that are no `FigureComponent`.

const fox = RoleId('fox');
const lamp = RoleId('lamp');

/// A figure as the lights see it: a box standing with its foot at [foot].
class _Figure implements LitSprite {
  _Figure(this.role, this.foot)
      : artComponent = RectangleComponent(
            size: Vector2(80, 160), paint: ui.Paint()..color = _ink),
        artSize = Vector2(80, 160) {
    lightGlow = FigureLightGlow(SpriteArt(artComponent, artSize));
  }

  static const _ink = ui.Color(0xFF333333);

  final Vector2 foot;

  @override
  final RoleId role;

  @override
  final PositionComponent artComponent;

  @override
  final Vector2 artSize;

  @override
  late final FigureLightGlow lightGlow;

  @override
  double visibility = 1;

  @override
  FigureLight? light;

  FigureLightDetail detail = FigureLightDetail.edgeAndHalves;

  @override
  set lightDetail(FigureLightDetail value) => detail = value;

  double brighter = 1;

  @override
  set nightLift(double value) => brighter = value;

  @override
  double? contourGlow;

  @override
  bool get isMounted => true;

  @override
  Vector2 get absolutePosition => foot;

  @override
  ui.Rect get stageBounds => ui.Rect.fromLTRB(foot.x - artSize.x / 2,
      foot.y - artSize.y, foot.x + artSize.x / 2, foot.y);

  @override
  double get currentWidth => artSize.x;

  @override
  double get currentHeight => artSize.y;

  @override
  double get lift => 0;

  @override
  double get mirror => 1;

  @override
  SpriteView get view => SpriteView.side;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final figures = <RoleId, LitSprite>{
    fox: _Figure(fox, Vector2(400, 800)),
    lamp: _Figure(lamp, Vector2(1200, 800)),
  };

  test('the lights glow a figure with a light word and shade around a speaker',
      () {
    final grade = StageGrade();
    final lights = StageLights(
      grade: grade,
      lightsOf: (_) => const [],
      figureLight: (_) => null,
      figures: () => figures,
      roleLight: (role) => role == lamp ? LightWords('lamp') : null,
      lookOf: () => (look: StageLook.plain, scene: SceneLook.plain),
    );
    lights.speaker((role: fox, cue: ShadeCue.spotlight));
    lights.update(1 / 60);
    expect(figures[lamp]!.lightGlow.glow, isNotNull,
        reason: 'a lamp glows by its light word');
    expect(figures[fox]!.lightGlow.glow, isNull);
    final shade = grade.shadeTarget;
    expect(shade, isNotNull, reason: 'the spotlight darkens around the fox');
    expect(shade!.contains(figures[fox]!.stageBounds.center), isTrue);
    expect(shade.contains(figures[lamp]!.stageBounds.center), isFalse);

    lights.speaker((role: null, cue: null));
    lights.update(1 / 60);
    expect(grade.shadeTarget, isNull, reason: 'a line without darkening');
  });

  test('the shadows fall from a low key for figures behind the port', () {
    final shadows = StageShadows(
      figures: () => figures,
      lights: () => [castLight(CastLightKind.key, strength: 0.5, arc: 6)],
      castsNone: (role) => role == lamp,
      placeOf: (_) => null,
      spriteOf: (_) => null,
    );
    shadows.update(1 / 60);
    expect([for (final s in shadows.shadows) s.role], [fox],
        reason: 'the lamp casts none');
    final [shadow] = shadows.shadows;
    expect(shadow.shadow.mild, isFalse);
    expect(shadow.light?.kind, CastLightKind.key);
    expect(shadows.silhouettes, isNotEmpty,
        reason: 'baked from the port\'s art component');
    shadows.onRemove();
    expect(shadows.silhouettes, isEmpty);
  });
}
