// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../effects/effects.dart' show SpriteView;
import 'sprite_light.dart';

/// What a light needs to know about a figure standing on the stage (plan lighting-part, port
/// `LitSprite`; read-only since plan figure-light-owned-by-lighting): its geometry, one
/// reference to its art and the hook its light hangs on. The stage's `FigureComponent`
/// implements it; the part `lighting` never sees the component and writes only to the figure's
/// [SpriteLight], never to the figure. Flame-facing (an art component), so it lives in
/// `presentation/`.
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

  /// Its art as drawn (a sprite or a placeholder, its size at size 1 and the mouth over it):
  /// the shadows bake their silhouettes from it and follow its transform.
  SpriteArt get art;

  /// The light on it (the hook): the key's light map, the glow behind the art, the contour
  /// glow, the night lift and how much of it shows. The figure builds and mounts it; the part
  /// `lighting` writes it.
  SpriteLight get light;
}
