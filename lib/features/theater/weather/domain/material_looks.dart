// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'lit_paper.dart';
import 'weather_recipes.dart';

// The effect materials (plan effect-forms; ADR-0030, amendment "Materials and forms"): what each
// of them looks like in each of its five forms, as one table, [materialLayers]. Its words live
// in `assets/theater/looks/effects.json`. `MaterialField` and `Trail` play the layers; the light
// a cell asks for is [materialGlow]. Pure Dart.

/// What an effect is made of.
enum EffectMaterial {
  fire,
  smoke,
  sparks,
  dust,
  hearts,
  stars,
  sparkles,
  paper,
  leaves,
  water,
  snow,
  bubbles;

  /// The material the definitions call [word]; null for one the stage doesn't know.
  static EffectMaterial? of(String? word) =>
      values.where((m) => m.name == word).firstOrNull;
}

/// How a material plays: it goes on until it is ended ([lasting]), one soft lot comes and goes
/// ([once]), it blows outward ([burst]), something hits ([impact]), or who moves leaves it
/// behind ([trail]).
enum EffectForm {
  lasting,
  once,
  burst,
  impact,
  trail;

  /// The form the definitions call [word]; null for one the stage doesn't know.
  static EffectForm? of(String? word) =>
      values.where((f) => f.name == word).firstOrNull;
}

/// Where a layer's pieces start, in the box it plays in (who's, or the one about a place).
enum LayerStart {
  /// About the box's middle, in a patch as wide as the layer's reach says.
  middle,

  /// A short strip in the middle of the box (smoke leaves a figure from its upper part).
  column,
}

/// One layer of a cell: a recipe of light ([light]) or of paper ([paper]), where it starts
/// ([start]; [reach] the patch's size in stage units), in which [colours] (empty: the kind's
/// own), at which [intensity] and, when the story names no direction, along which [heading]
/// (degrees; null: upward).
final class MaterialLayer {
  const MaterialLayer.light(LitRecipe this.light,
      {this.start = LayerStart.middle,
      this.reach = 20,
      this.colours = const [],
      this.intensity = 1,
      this.heading,
      this.fromPoint = false})
      : paper = null;

  const MaterialLayer.paper(PaperRecipe this.paper,
      {this.start = LayerStart.middle,
      this.reach = 24,
      this.colours = const [],
      this.intensity = 1,
      this.heading = -90})
      : light = null,
        fromPoint = false;

  final LitRecipe? light;
  final PaperRecipe? paper;
  final LayerStart start;
  final double reach;
  final List<int> colours;
  final double intensity;
  final double? heading;

  /// Whether every piece starts at the very middle (sparks fly from one point).
  final bool fromPoint;
}

/// The colours of the paper an impact throws out, without a palette.
const List<int> _impactPaper = [
  0xFFFFF6D8, 0xFFFFC94D, 0xFFB9C2D0, //
];

/// The layers of [material] in [form], [scale] times the normal size, as strong as [strength]
/// (0..1); [directed] when the story says where it flies to. A trail's [scale] is the
/// figure's height against the normal one's. Empty: a cell played by a renderer of its own
/// (flames, the toolkit's presets, a sparkle).
List<MaterialLayer> materialLayers(EffectMaterial material, EffectForm form,
        {double scale = 1, double strength = 0.6, bool directed = false}) =>
    switch ((form, material)) {
      (EffectForm.lasting, EffectMaterial.smoke) => [
          MaterialLayer.light(MaterialRecipes.smoke(scale: scale),
              start: LayerStart.column, intensity: 0.4 + 0.6 * strength),
        ],
      (EffectForm.burst || EffectForm.impact, EffectMaterial.dust) => [
          MaterialLayer.light(
              MaterialRecipes.dust(scale: scale, spread: directed ? 100 : 176),
              reach: 50 * scale,
              intensity: 0.5 + 0.5 * strength),
        ],
      (EffectForm.impact, EffectMaterial.smoke) => [
          MaterialLayer.light(MaterialRecipes.smoke(scale: scale, burst: true),
              reach: 40 * scale, intensity: 0.5 + 0.5 * strength),
        ],
      (EffectForm.burst || EffectForm.impact, EffectMaterial.sparks) => [
          MaterialLayer.light(
              MaterialRecipes.hotSparks(scale: 0.6 + 0.4 * strength),
              fromPoint: true),
        ],
      (EffectForm.impact, EffectMaterial.paper) => [
          MaterialLayer.paper(MaterialRecipes.scraps(strength),
              colours: _impactPaper),
        ],
      (
        EffectForm.trail,
        EffectMaterial.dust ||
            EffectMaterial.smoke ||
            EffectMaterial.sparks ||
            EffectMaterial.fire
      ) =>
        [
          MaterialLayer.light(trailRecipe(
              switch (material) {
                EffectMaterial.smoke => LitKind.smoke,
                EffectMaterial.sparks => LitKind.sparks,
                EffectMaterial.fire => LitKind.flame,
                _ => LitKind.dust,
              },
              scale)),
        ],
      _ => const [],
    };

/// The materials' recipes.
abstract final class MaterialRecipes {
  /// Hot streaks that show by day as well (the effect `sparks`, a spark impact, a
  /// breath's landing).
  static LitRecipe hotSparks({double scale = 1, double spread = 0}) =>
      LitRecipe(
        kind: LitKind.sparks,
        count: (64 * scale).round(),
        layers: const [LitLayer(share: 1)],
        speed: (185, 780),
        size: (2, 4),
        streak: 0.045,
        life: (0.4, 1),
        gravity: 900,
        drag: (0.9, 0.5),
        burst: true,
        blend: LitBlend.glow,
        spread: spread,
      );

  /// A cloud of dust [scale] times the normal one, thrown up and settling. [spread] degrees
  /// around its direction (upward without one).
  static LitRecipe dust({double scale = 1, double spread = 170}) => LitRecipe(
        kind: LitKind.dust,
        count: (26 * (0.6 + 0.4 * scale)).round(),
        layers: const [LitLayer(share: 1)],
        speed: (40 * scale, 330 * scale),
        spread: spread,
        gravity: 26,
        drag: (3.2, 3.6),
        size: (26 * scale, 58 * scale),
        life: (0.9, 1.6),
        alpha: 0.85,
        grow: 1.1,
        burst: true,
        blend: LitBlend.over,
      );

  /// Smoke rising, [scale] times the normal one; [burst] one puff (an impact, a fire burst).
  static LitRecipe smoke({double scale = 1, bool burst = false}) => LitRecipe(
        kind: LitKind.smoke,
        count: burst ? 16 : 30,
        layers: const [LitLayer(share: 1)],
        speed: burst ? (30 * scale, 240 * scale) : (60, 105),
        spread: burst ? 200 : 26,
        gravity: burst ? -60 : -8,
        drag: burst ? (2.4, 2.2) : (0.2, 0.1),
        size: (26 * scale, 46 * scale),
        life: burst ? (0.8, 1.4) : (2.2, 3.6),
        sway: (6, 18),
        swayHz: (0.12, 0.3),
        alpha: 0.85,
        grow: burst ? 1.2 : 1.8,
        burst: burst,
        blend: LitBlend.over,
      );

  /// The scraps an impact throws out ([strength] 0..1).
  static PaperRecipe scraps(double strength) => PaperRecipe(
        pieces: const [PaperPiece.scrap, PaperPiece.star, PaperPiece.scrap],
        count: (14 + 26 * strength).round(),
        life: (0.5, 0.8),
        size: (22, 34 + 20 * strength),
        speed: (420, 1100),
        spreadDeg: 80,
        gravity: 420,
        drag: 2.6,
        spin: 5,
        turnHz: (1, 2.2),
        burst: true,
      );
}

/// What a trail leaves behind a figure [scale] times the normal height.
LitRecipe trailRecipe(LitKind kind, double scale) {
  final s = math.max(0.45, math.min(1.7, scale));
  return switch (kind) {
    LitKind.dust => LitRecipe(
        kind: LitKind.dust,
        count: 34,
        layers: const [LitLayer(share: 1)],
        speed: (10 * s, 80 * s),
        spread: 130,
        gravity: 14,
        drag: const (2.4, 2.4),
        size: (16 * s, 38 * s),
        life: (0.6, 1.2),
        alpha: 0.8,
        grow: 1.4,
        blend: LitBlend.over,
      ),
    LitKind.smoke => LitRecipe(
        kind: LitKind.smoke,
        count: 32,
        layers: const [LitLayer(share: 1)],
        speed: (30 * s, 80 * s),
        spread: 60,
        gravity: -20,
        drag: const (1.4, 0.6),
        size: (20 * s, 40 * s),
        life: (1, 2),
        sway: (4, 12),
        swayHz: (0.15, 0.35),
        alpha: 0.8,
        grow: 1.7,
        blend: LitBlend.over,
      ),
    LitKind.flame => LitRecipe(
        kind: LitKind.flame,
        count: 40,
        layers: const [
          LitLayer(share: 0.6),
          LitLayer(share: 0.4, size: 0.6),
        ],
        speed: (20 * s, 90 * s),
        spread: 70,
        gravity: -60,
        size: (26 * s, 48 * s),
        life: (0.35, 0.8),
        blend: LitBlend.over,
        grow: -0.6,
      ),
    _ => LitRecipe(
        kind: LitKind.sparks,
        count: 44,
        layers: const [LitLayer(share: 1)],
        speed: (60 * s, 320 * s),
        spread: 120,
        gravity: 700,
        drag: const (0.8, 0.4),
        size: (1.8, 3.4),
        streak: 0.045,
        life: (0.3, 0.8),
        blend: LitBlend.glow,
      ),
  };
}
