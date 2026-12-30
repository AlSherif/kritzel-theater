// SPDX-License-Identifier: AGPL-3.0-or-later

// The light sources of a drawing the stage stands on (plan lights-and-toolkit, Decision 3; plan
// lighting-part, Decision 2: they describe lights, `stage`'s `TheaterImages` only delivers them).
// Pure Dart.

import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show DrawingRef, Facing, FigureRef;

import '../../effects/effects_model.dart' show SpriteBox;

/// What kind of light something is (plan lights-and-toolkit, Decision 3): `resources`' one
/// reading of the light and glow words ([LightTags], review "Lighting & looks" F2), named for
/// the stage: its light word `kind` (`sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`,
/// `rainbow`, `magic`, `other_light`, or a word outside the list) and its `glow` words
/// (`optional`: it glows only when the story says so; a colour hint: `warm`, `golden`, …,
/// `changing`). How a kind glows stays the theater's rule (`lightKindOf`).
typedef LightWords = LightTags;

/// A light source of a drawing the stage stands on (plan lights-and-toolkit, Decision 3).
sealed class StageLightSource {
  const StageLightSource(this.light);

  final LightWords light;
}

/// A light source painted on the drawing (a lamp on a background plate): its [box] as
/// fractions of the drawing's width and height. The stage lights it where the drawing shows.
final class PlateLight extends StageLightSource {
  const PlateLight(this.box, super.light);

  final SpriteBox box;
}

/// A light source cut as a figure and played as a layer over the drawing (a sun the stage
/// hides at night): the [figure] standing with its centre at [x] and its feet at [y] (0..1 of
/// the drawing), [scale] × the base figure height, looking to [facing], as a canvas item
/// stands.
final class LayerLight extends StageLightSource {
  const LayerLight(
    this.figure,
    super.light, {
    required this.x,
    required this.y,
    this.scale = 1,
    this.facing = Facing.right,
  });

  final FigureRef figure;
  final double x, y, scale;
  final Facing facing;
}

/// Where the lights read the light sources of a drawing the stage stands on (plan
/// lighting-part): the stage's image port `TheaterImages` is one, so the part `lighting` reads
/// them without knowing it.
abstract interface class StageLightReader {
  /// The light sources of [drawing]; empty when it has none (or is unknown).
  Future<List<StageLightSource>> lights(DrawingRef drawing);
}
