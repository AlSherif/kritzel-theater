// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../effects/effects.dart'
    show FigureLight, FigureLightDetail, SpriteView;
import 'figure_light_glow.dart';

/// What a light needs to know about a figure standing on the stage (plan lighting-part, port
/// `LitSprite`): the members the lights, the shadows and the lighting read today, no more. The
/// stage's `FigureComponent` implements it; the part `lighting` never sees the component.
/// Flame-facing (an art component, a glow component), so it lives in `presentation/`.
abstract interface class LitSprite {
  /// The role the figure plays.
  RoleId get role;

  /// Whether it stands in the stage's tree now.
  bool get isMounted;

  /// Its box on the stage as drawn now (stage units).
  ui.Rect get stageBounds;

  /// Its foot point on the stage now (stage units; a pan or a travel moves it).
  Vector2 get absolutePosition;

  /// Its width and height at its current size (stage units).
  double get currentWidth;
  double get currentHeight;

  /// How far it is lifted above its foot line (stage units, ≥ 0 while in the air).
  double get lift;

  /// How its sprite is drawn (side, top, front), for its shadow.
  SpriteView get view;

  /// Its horizontal mirror factor now: 1 as drawn, -1 mirrored (a looming shadow follows it).
  double get mirror;

  /// Its art as drawn (a sprite or a placeholder) and the art's size at size 1: the shadows bake
  /// their silhouettes from it and follow its transform.
  PositionComponent get artComponent;
  Vector2 get artSize;

  /// How much of it shows (0..1): a sky body fades by the time of day.
  double get visibility;
  set visibility(double value);

  /// The glow drawn behind its art (a figure with a light word).
  FigureLightGlow get lightGlow;

  /// The rig's key on it (plan lit-figures-and-shadows): a lit edge on the key's side, a
  /// brighter and a darker half; null: none (no key, dull weather, a sky body).
  FigureLight? get light;
  set light(FigureLight? light);

  /// How much of [light] it draws at the stage's detail level (the light map's size and
  /// passes; none: no map).
  set lightDetail(FigureLightDetail detail);

  /// How much brighter than the backdrop it is drawn (1 by day, up to 1.08 from blue hour
  /// on): a scale on its art's paint, no extra draw.
  set nightLift(double lift);

  /// The soft glow along its contour in the dark (plan light-sources-and-shapes, pitch black):
  /// its strength (0..1; the lighting part sets it each frame), null: none.
  double? get contourGlow;
  set contourGlow(double? strength);
}
