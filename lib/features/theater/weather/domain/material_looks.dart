// SPDX-License-Identifier: AGPL-3.0-or-later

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
  /// About the box's middle, in the layer's patch.
  middle,

  /// A short strip in the middle of the box (smoke leaves a figure from its upper part).
  column,

  /// Along the ground: the foot of who, or the place's height.
  ground,
}

/// One layer of a cell: a recipe of light ([light]) or of paper ([paper]), where it starts
/// ([start]; a patch [wide] × [high] stage units, at the ground at least as wide as who), in which [colours] (empty: the kind's
/// own), at which [intensity] and, when the story names no direction, along which [heading]
/// (degrees; null: upward).
final class MaterialLayer {
  const MaterialLayer.light(LitRecipe this.light,
      {this.start = LayerStart.middle,
      this.wide = 28,
      this.high = 10,
      this.colours = const [],
      this.intensity = 1,
      this.heading,
      this.fromPoint = false})
      : paper = null;

  const MaterialLayer.paper(PaperRecipe this.paper,
      {this.start = LayerStart.middle,
      this.wide = 33.6,
      this.high = 12,
      this.colours = const [],
      this.intensity = 1,
      this.heading = -90})
      : light = null,
        fromPoint = false;

  final LitRecipe? light;
  final PaperRecipe? paper;
  final LayerStart start;
  final double wide, high;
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
      (EffectForm.lasting || EffectForm.once, EffectMaterial.dust) => [
          MaterialLayer.light(
              MaterialRecipes.dust(form, scale: scale, directed: directed),
              start: LayerStart.ground,
              wide: 190 * scale,
              high: 40,
              intensity: 0.5 + 0.5 * strength),
        ],
      (EffectForm.burst || EffectForm.impact, EffectMaterial.dust) => [
          MaterialLayer.light(
              MaterialRecipes.dust(form, scale: scale, directed: directed),
              wide: (form == EffectForm.burst ? 230 : 170) * scale,
              high: 40 * scale,
              intensity: 0.5 + 0.5 * strength),
        ],
      (EffectForm.impact, EffectMaterial.smoke) => [
          MaterialLayer.light(MaterialRecipes.smoke(scale: scale, burst: true),
              wide: 56 * scale,
              high: 20 * scale,
              intensity: 0.5 + 0.5 * strength),
        ],
      (EffectForm.burst || EffectForm.impact, EffectMaterial.sparks) => [
          MaterialLayer.light(
              MaterialRecipes.hotSparks(
                  scale: 0.6 + 0.4 * strength, casing: true),
              fromPoint: true),
        ],
      (EffectForm.impact, EffectMaterial.paper) => [
          MaterialLayer.paper(MaterialRecipes.scraps(strength),
              colours: _impactPaper),
        ],
      (EffectForm.trail, EffectMaterial.dust) => [
          MaterialLayer.light(
              MaterialRecipes.dust(form, scale: trailScale(scale))),
        ],
      (
        EffectForm.trail,
        EffectMaterial.smoke || EffectMaterial.sparks || EffectMaterial.fire
      ) =>
        [MaterialLayer.light(trailRecipe(material, trailScale(scale)))],
      _ => const [],
    };

/// How long a material that comes once keeps starting pieces (seconds).
const double onceWindow = 0.5;

/// The materials' recipes.
abstract final class MaterialRecipes {
  /// Hot streaks that show by day as well; with a dark [casing] for the material sparks, without
  /// one inside fire (a burst, a breath's landing), where the flames carry them.
  static LitRecipe hotSparks(
          {double scale = 1, double spread = 0, bool casing = false}) =>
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
        casing: casing,
      );

  /// Dust in every [form], [scale] times the normal one (owner, 2027-01-01: more yellow, beige,
  /// brown, "like multiple tiny clouds that disperse faster"): many small puffs of sand, beige
  /// and brown that start apart from each other, grow fast while they thin out and stay low at
  /// the ground. [directed] when it flies somewhere.
  static LitRecipe dust(EffectForm form,
      {double scale = 1, bool directed = false}) {
    final thrown = form == EffectForm.burst || form == EffectForm.impact;
    final trail = form == EffectForm.trail;
    return LitRecipe(
      kind: LitKind.dust,
      count: switch (form) {
        EffectForm.lasting => 36,
        EffectForm.once => 22,
        EffectForm.burst => 34,
        EffectForm.impact => 26,
        EffectForm.trail => 38,
      },
      layers: const [LitLayer(share: 1)],
      speed: thrown
          ? (70 * scale, 360 * scale)
          : trail
              ? (10 * scale, 70 * scale)
              : (20, 66),
      spread: directed
          ? 100
          : thrown
              ? 176
              : 140,
      lift: thrown ? 0.3 : 0.9,
      gravity: thrown ? 70 : 45,
      drag: thrown ? (3.4, 3.4) : (1.6, 1.6),
      size: thrown
          ? (8 * scale, 16 * scale)
          : trail
              ? (7 * scale, 13 * scale)
              : (8 * scale, 14 * scale),
      life: thrown
          ? (0.35, 0.65)
          : trail
              ? (0.35, 0.7)
              : (0.7, 1.2),
      alpha: 0.95,
      grow: 1.6,
      growsFor: 0.5,
      apart: 1.2,
      puff: dustLook,
      burst: thrown || form == EffectForm.once,
      window: form == EffectForm.once ? onceWindow : 0,
      blend: LitBlend.over,
    );
  }

  /// Sand, beige and brown, with a little warm light on the bright side; at night a puff keeps
  /// a third of its own colour, so it stays brown.
  static const PuffLook dustLook = PuffLook(
      [0xFFD9B36C, 0xFFC79A57, 0xFFA67C47],
      edge: 0xFFFFE9B8, edgeShare: 0.25, keeps: 0.35, dense: true);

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

/// The size of what a figure [scale] times the normal height leaves behind.
double trailScale(double scale) => scale.clamp(0.45, 1.7).toDouble();

/// What a trail of smoke, flames or sparks leaves behind, [s] times the normal size.
LitRecipe trailRecipe(EffectMaterial material, double s) => switch (material) {
      EffectMaterial.smoke => LitRecipe(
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
      EffectMaterial.fire => LitRecipe(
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
          casing: true,
        ),
    };
