// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../particles/particles_model.dart';
import 'fire.dart' show flameHeight, flameTongues, flameWidth;
import 'material_recipes.dart';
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

  /// Whether it hangs about its place, or is thrown out at once.
  bool get stays => this == lasting || this == once;
  bool get throws => this == burst || this == impact;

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

  /// All over the box.
  over,

  /// Above the box and in its upper part: what falls.
  above,
}

/// One layer of a cell: a recipe of light ([light]) or of paper ([paper]), where it starts
/// ([start]; a patch [wide] × [high] stage units, at the ground at least as wide as who), in
/// which [colours] (empty: the kind's own), at which [intensity] (null: as strong as the effect
/// is played, `MaterialField`), after which [delay] (seconds)
/// and, when the story names no direction, along which [heading] (degrees; null: upward).
final class MaterialLayer {
  const MaterialLayer.light(LitRecipe this.light,
      {this.start = LayerStart.over,
      this.wide = 28,
      this.high = 10,
      this.colours = const [],
      this.intensity,
      this.delay = 0,
      this.ofWho = 1.1,
      this.heading,
      this.fromPoint = false})
      : paper = null;

  const MaterialLayer.paper(PaperRecipe this.paper, this.colours,
      {this.start = LayerStart.middle,
      this.wide = 60,
      this.high = 24,
      this.intensity,
      this.heading = -90})
      : light = null,
        delay = 0,
        ofWho = 1.1,
        fromPoint = false;

  final LitRecipe? light;
  final PaperRecipe? paper;
  final LayerStart start;
  final double wide, high;
  final List<int> colours;
  final double? intensity;
  final double delay;

  /// How much of who's width a start at the ground takes.
  final double ofWho;
  final double? heading;

  /// Whether every piece starts at the very middle (sparks fly from one point).
  final bool fromPoint;
}

/// The light a cell gives the stage: its [colour] (null: the source `fire`'s) and how strong it
/// gets at most; null for a material the scene's light falls on. Stars and sparkles only shimmer:
/// a light takes a share of the dark (ADR-0036), and a small strength takes a good part of it.
({int? colour, double strongest})? materialGlow(
        EffectMaterial material, EffectForm form) =>
    switch (material) {
      EffectMaterial.fire => (
          colour: null,
          strongest: const [0.9, 0.5, 0.9, 0.7, 0.9][form.index]
        ),
      EffectMaterial.sparks => (
          colour: 0xFFFFB262,
          strongest: const [0.3, 0.3, 0.8, 0.8, 0.4][form.index]
        ),
      EffectMaterial.stars => (
          colour: 0xFFFFE27A,
          strongest: const [0.06, 0.06, 0.1, 0.09, 0.06][form.index]
        ),
      EffectMaterial.sparkles => (
          colour: 0xFFFFD36B,
          strongest: const [0.045, 0.045, 0.09, 0.09, 0.045][form.index]
        ),
      _ => null,
    };

/// The colour [material] lights its surroundings in when it is played in [colour] (null: its own):
/// stars and sparkles in a pale tone of it, or a gold one turns the night's blue to mustard.
int? materialShine(EffectMaterial material, EffectForm form, int? colour) {
  final shine = colour ?? materialGlow(material, form)?.colour;
  if (shine == null ||
      material != EffectMaterial.stars && material != EffectMaterial.sparkles) {
    return shine;
  }
  int pale(int shift) {
    final c = (shine >> shift) & 0xFF;
    return (c + (255 - c) * 0.7).round() << shift;
  }

  return 0xFF000000 | pale(16) | pale(8) | pale(0);
}

/// The layers of [material] in [form], [scale] times the normal size, as strong as [strength]
/// (0..1); [directed] when the story says where it flies to. On a figure ([who]) flames burn
/// [height] units high. A trail's [scale] is the figure's height against the normal one's.
/// Empty: a cell played by a renderer of its own (flames, the toolkit's presets, a sparkle).
List<MaterialLayer> materialLayers(EffectMaterial material, EffectForm form,
    {double scale = 1,
    double strength = 0.6,
    bool directed = false,
    bool who = false,
    double height = flameHeight}) {
  final s = form == EffectForm.trail ? trailScale(scale) : scale;
  // How a cell that throws its pieces fans them out.
  final fan = form == EffectForm.burst
      ? 360.0
      : directed
          ? 100.0
          : 176.0;
  final stays = form.stays;
  LitRecipe lot(LitRecipe lasting) =>
      form == EffectForm.once ? lasting.once(onceWindow) : lasting;
  PaperRecipe pieces(PaperRecipe lasting) =>
      form == EffectForm.once ? lasting.once(onceWindow) : lasting;

  switch (material) {
    case EffectMaterial.fire:
      return switch (form) {
        EffectForm.once => [
            MaterialLayer.light(flameTongues(height).once(onceWindow),
                start: LayerStart.ground,
                wide: flameWidth * 0.5 * s,
                high: 8,
                ofWho: 0.45,
                intensity: 1),
            MaterialLayer.light(
                LitRecipes.embers(count: 12, speed: height).once(onceWindow),
                start: LayerStart.ground,
                wide: flameWidth * 0.5 * s,
                high: 60,
                ofWho: 0.4),
          ],
        EffectForm.impact => [
            MaterialLayer.light(MaterialRecipes.tongues(s, fan),
                start: LayerStart.middle, intensity: 1),
            MaterialLayer.light(
                MaterialRecipes.hotSparks(scale: 0.35, spread: fan),
                fromPoint: true,
                intensity: 1),
            MaterialLayer.light(
                MaterialRecipes.smoke(scale: 0.8 * s, burst: true, count: 8),
                start: LayerStart.middle,
                wide: 50 * s,
                high: 20 * s,
                colours: const [0xFF77716F],
                delay: 0.2),
          ],
        EffectForm.trail => [
            MaterialLayer.light(trailRecipe(material, s), intensity: 1),
            MaterialLayer.light(groundFlames(s),
                start: LayerStart.ground, intensity: 1),
            MaterialLayer.light(groundEmbers(s),
                start: LayerStart.ground, intensity: 1),
          ],
        _ => const [],
      };
    case EffectMaterial.smoke:
      return switch (form) {
        EffectForm.trail => [
            MaterialLayer.light(trailRecipe(material, s), intensity: 1)
          ],
        EffectForm.burst => [
            MaterialLayer.light(MaterialRecipes.smokeBall(s),
                start: LayerStart.middle, wide: 60 * s, high: 50 * s),
          ],
        EffectForm.impact => [
            MaterialLayer.light(MaterialRecipes.smoke(scale: s, burst: true),
                start: LayerStart.middle, wide: 56 * s, high: 20 * s),
          ],
        _ => [
            MaterialLayer.light(lot(MaterialRecipes.smoke(scale: s)),
                start: LayerStart.column, intensity: 0.4 + 0.6 * strength),
          ],
      };
    case EffectMaterial.sparks:
      return [
        switch (form) {
          EffectForm.trail =>
            MaterialLayer.light(trailRecipe(material, s), intensity: 1),
          EffectForm.burst || EffectForm.impact => MaterialLayer.light(
              MaterialRecipes.hotSparks(
                  scale: 0.6 + 0.4 * strength, size: s, casing: true),
              fromPoint: true,
              intensity: 1),
          _ => MaterialLayer.light(lot(MaterialRecipes.sprayOfSparks(s)),
              start: LayerStart.middle),
        }
      ];
    case EffectMaterial.dust:
      final recipe = MaterialRecipes.dust(form, scale: s, directed: directed);
      return [
        if (form == EffectForm.trail)
          MaterialLayer.light(recipe, intensity: 1)
        else if (stays)
          MaterialLayer.light(recipe,
              start: LayerStart.ground, wide: 210 * s, high: 28 * s)
        else
          MaterialLayer.light(recipe,
              start: LayerStart.ground,
              wide: (form == EffectForm.burst ? 310 : 240) * s,
              high: 34 * s),
      ];
    case EffectMaterial.hearts:
      return [
        if (form != EffectForm.once)
          MaterialLayer.paper(
              MaterialRecipes.paper(material, form, s, fan), heartColours,
              start: stays ? LayerStart.over : LayerStart.middle),
      ];
    case EffectMaterial.stars:
      return switch (form) {
        EffectForm.lasting => const [],
        EffectForm.impact => [
            MaterialLayer.paper(
                MaterialRecipes.paper(material, form, s, fan), starColours),
            MaterialLayer.light(
                MaterialRecipes.pieces(
                    EffectMaterial.sparkles, form, s * 0.8, fan,
                    count: 9),
                start: LayerStart.middle,
                colours: starColours),
          ],
        _ => [
            MaterialLayer.light(
                lot(form.stays
                    ? LitRecipes.risingStars(
                        count: 26, size: 26 * s, speed: 90, life: 2.4)
                    : MaterialRecipes.pieces(material, form, s, fan)),
                start: form == EffectForm.burst
                    ? LayerStart.middle
                    : LayerStart.over,
                colours: starColours),
          ],
      };
    case EffectMaterial.sparkles:
      return [
        if (form != EffectForm.once)
          MaterialLayer.light(MaterialRecipes.pieces(material, form, s, fan),
              start: stays ? LayerStart.over : LayerStart.middle,
              colours: sparkleColours),
      ];
    case EffectMaterial.paper:
      return [
        if (form == EffectForm.impact)
          MaterialLayer.paper(
              MaterialRecipes.scraps(strength, size: s), _impactPaper,
              wide: 33.6, high: 12, intensity: 1)
        else if (form != EffectForm.burst)
          MaterialLayer.paper(
              pieces(MaterialRecipes.paper(material, form, s, fan)),
              confettiColours,
              start: LayerStart.above,
              heading: stays ? 90 : -90),
      ];
    case EffectMaterial.leaves:
      return [
        MaterialLayer.paper(
            pieces(MaterialRecipes.paper(material, form, s, fan)), leafColours,
            start: stays ? LayerStart.above : LayerStart.middle,
            wide: 130 * s,
            heading: stays ? 90 : -90),
      ];
    case EffectMaterial.water:
      // Who drips; at a place a fountain springs up.
      return [
        MaterialLayer.light(
            lot(MaterialRecipes.pieces(material, form, s, fan, drips: who)),
            start: who && stays && form == EffectForm.lasting
                ? LayerStart.over
                : LayerStart.middle,
            wide: form == EffectForm.impact ? 90 * s : 40),
        if (form == EffectForm.impact)
          MaterialLayer.light(MaterialRecipes.rings(s),
              start: LayerStart.ground, wide: 30, high: 4, intensity: 1),
      ];
    case EffectMaterial.snow:
      return [
        MaterialLayer.light(lot(MaterialRecipes.snow(form, s, fan)),
            intensity: form == EffectForm.trail ? 1 : null,
            start: stays ? LayerStart.above : LayerStart.middle,
            heading: stays ? 90 : null),
      ];
    case EffectMaterial.bubbles:
      return [
        MaterialLayer.light(lot(MaterialRecipes.pieces(material, form, s, fan)),
            start: stays ? LayerStart.over : LayerStart.middle,
            wide: 60,
            high: 40),
      ];
  }
}

/// How long a material that comes once keeps starting pieces (seconds).
const double onceWindow = 0.5;

/// The colours of the paper an impact throws out, without a palette.
const List<int> _impactPaper = [
  0xFFFFF6D8, 0xFFFFC94D, 0xFFB9C2D0, //
];
