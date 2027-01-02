// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../particles/particles_model.dart';
import 'material_looks.dart' show EffectForm, EffectMaterial, onceWindow;

// The recipes of the effect materials (plan effect-forms): how the pieces of each cell of
// `materialLayers` are born and move. `s` is the size against the normal one, `spread` how far
// a cell that throws its pieces fans them out (degrees). Pure Dart.

/// The materials' recipes.
abstract final class MaterialRecipes {
  /// Hot streaks that show by day as well, [size] times the normal size; with a dark [casing]
  /// for the material sparks, without one inside fire (a burst, a breath's landing), where the
  /// flames carry them.
  static LitRecipe hotSparks(
          {double scale = 1,
          double size = 1,
          double spread = 0,
          bool casing = false}) =>
      LitRecipe(
        kind: LitKind.sparks,
        count: (64 * scale).round(),
        speed: (185 * size, 780 * size),
        size: (2 * size, 4 * size),
        streak: 0.045,
        life: (0.4, 1),
        gravity: 900,
        drag: (0.9, 0.5),
        burst: true,
        blend: LitBlend.glow,
        spread: spread,
        casing: casing,
      );

  /// A steady spray of sparks (a sparkler, a grinding wheel).
  static LitRecipe sprayOfSparks(double s) => LitRecipe(
        kind: LitKind.sparks,
        count: 40,
        speed: (260 * s, 680 * s),
        size: (2.4 * s, 4.4 * s),
        streak: 0.045,
        life: (0.3, 0.75),
        gravity: 900,
        drag: (0.9, 0.5),
        blend: LitBlend.glow,
        spread: 70,
        casing: true,
      );

  /// Dust in every [form], [scale] times the normal one (owner, 2027-01-01: more yellow, beige,
  /// brown, "like multiple tiny clouds that disperse faster"): many small puffs of sand, beige
  /// and brown that come up from the ground apart from each other, grow fast while they thin out
  /// and stay low. [directed] when it flies somewhere.
  static LitRecipe dust(EffectForm form,
      {double scale = 1, bool directed = false}) {
    final s = scale;
    final thrown = form.throws;
    final (count, speed, size, life) = switch (form) {
      EffectForm.lasting => (40, (30.0, 76.0), (10 * s, 18 * s), (0.7, 1.1)),
      EffectForm.once => (22, (30.0, 76.0), (10 * s, 18 * s), (0.7, 1.1)),
      EffectForm.burst => (36, (90 * s, 440 * s), (10 * s, 19 * s), (.66, .88)),
      EffectForm.impact => (
          28,
          (90 * s, 440 * s),
          (10 * s, 19 * s),
          (.66, .88)
        ),
      EffectForm.trail => (52, (20 * s, 90 * s), (8 * s, 15 * s), (0.45, 0.8)),
    };
    return LitRecipe(
      kind: LitKind.dust,
      count: count,
      // The last clouds linger low over the ground (owner, 2027-01-02).
      layers: const [
        LitLayer(share: 0.68),
        LitLayer(share: 0.32, speed: 0.35, life: 1.24),
      ],
      speed: speed,
      spread: directed
          ? 100
          : thrown
              ? 176
              : 140,
      lift: thrown ? 0.34 : 1,
      gravity: thrown ? 30 : 22,
      drag: thrown ? (3.4, 3.4) : (1.6, 1.6),
      size: size,
      life: life,
      alpha: 1,
      grow: 1.5,
      growsFor: 0.45,
      apart: 1.2,
      puff: dustLook,
      burst: thrown || form == EffectForm.once,
      window: form == EffectForm.once
          ? onceWindow
          : thrown
              ? 0.08
              : 0,
      blend: LitBlend.over,
    );
  }

  /// Sand, beige and brown, with a little warm light on the bright side; at night a puff keeps
  /// a third of its own colour, so it stays brown.
  static const PuffLook dustLook = PuffLook(
      [0xFFE3C27A, 0xFFC9A565, 0xFFA48452],
      edge: 0xFFFFE9B8,
      edgeShare: 0.25,
      keeps: 0.5,
      dense: true,
      rim: 0xFF8A6A3A);

  /// Smoke rising, [scale] times the normal one; [burst] one puff (an impact, a fire burst) of
  /// [count] puffs.
  static LitRecipe smoke({double scale = 1, bool burst = false, int? count}) =>
      LitRecipe(
        kind: LitKind.smoke,
        count: count ?? (burst ? 16 : 30),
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

  /// A big round ball of smoke (a magician vanishes).
  static LitRecipe smokeBall(double s) => LitRecipe(
        kind: LitKind.smoke,
        count: 24,
        speed: (80 * s, 600 * s),
        spread: 360,
        gravity: -30,
        drag: (3.4, 3.4),
        size: (38 * s, 66 * s),
        life: (0.7, 1.3),
        alpha: 0.9,
        grow: 1.3,
        burst: true,
        blend: LitBlend.over,
      );

  /// Tongues of flame a hit throws out.
  static LitRecipe tongues(double s, double spread) => LitRecipe(
        kind: LitKind.flame,
        count: 30,
        layers: const [
          LitLayer(share: 0.62),
          LitLayer(share: 0.38, speed: 0.6, size: 0.7),
        ],
        speed: (170 * s, 980 * s),
        spread: spread,
        gravity: -60,
        drag: (4.2, 4.2),
        size: (38 * s, 66 * s),
        life: (0.25, 0.6),
        burst: true,
        blend: LitBlend.over,
        grow: 0.2,
      );

  /// The pieces of paper of [material] in [form], [s] times the normal size, fanned out by
  /// [fan] where they are thrown: a row per cell, with how many, their life, size, speed, fan,
  /// gravity, drag, sway, spin and the turns a second in the air.
  static PaperRecipe paper(
      EffectMaterial material, EffectForm form, double s, double fan) {
    final wide = math.min(fan, 120.0);
    final (n, life, size, speed, spread, gravity, drag, sway, spin, turns) =
        switch ((material, form)) {
      (EffectMaterial.hearts, EffectForm.burst) => //
        (28, (1.0, 1.6), (26, 46), (520, 1300), fan, -150, 3.4, 0, 1.2, 0.3),
      (EffectMaterial.hearts, EffectForm.impact) => //
        (12, (0.6, 1.0), (42, 64), (420, 980), fan, 260, 2.4, 0, 2.4, 0.5),
      (EffectMaterial.hearts, EffectForm.trail) => //
        (16, (0.9, 1.6), (20, 34), (20, 60), 80.0, -50, 0, 8, 0.5, 0.2),
      (EffectMaterial.hearts, _) => //
        (16, (1.9, 2.8), (26, 46), (95, 160), 36.0, -16, 0, 12, 0.3, 0.18),
      // The stars one sees after a bump on the head.
      (EffectMaterial.stars, _) => //
        (9, (0.8, 1.2), (38, 58), (320, 760), fan, 480, 1.9, 0, 4, 0.5),
      (EffectMaterial.leaves, EffectForm.burst) => //
        (34, (1.0, 1.7), (28, 50), (700, 2100), wide, 420, 2.4, 14, 3, 0.5),
      (EffectMaterial.leaves, EffectForm.impact) => //
        (22, (0.7, 1.2), (28, 50), (600, 1500), wide, 420, 2.4, 14, 3, 0.5),
      (EffectMaterial.leaves, EffectForm.trail) => //
        (18, (0.8, 1.4), (22, 38), (70, 220), 120.0, 140, 1.2, 16, 2.4, 0.4),
      (EffectMaterial.leaves, _) => //
        (16, (2.2, 3.4), (26, 44), (70, 125), 30.0, 0, 0, 42, 1.1, 0.25),
      // Scraps that whirl up behind who walks, or rain down.
      (_, EffectForm.trail) => //
        (26, (0.7, 1.3), (18, 31), (70, 230), 130.0, 170, 1.3, 10, 4, 0.6),
      _ => //
        (34, (1.9, 2.9), (22, 36), (110, 185), 30.0, 15, 0, 14, 2, 0.5),
    };
    final k = form.throws ? s : 1;
    return PaperRecipe(
      pieces: [
        switch (material) {
          EffectMaterial.hearts => PaperPiece.heart,
          EffectMaterial.stars => PaperPiece.star,
          EffectMaterial.leaves => PaperPiece.leaf,
          _ => PaperPiece.scrap,
        }
      ],
      count: n,
      life: life,
      size: (size.$1 * s, size.$2 * s),
      speed: (speed.$1 * k.toDouble(), speed.$2 * k.toDouble()),
      spreadDeg: spread,
      gravity: gravity.toDouble(),
      drag: drag.toDouble(),
      sway: sway.toDouble(),
      swayHz: form.stays ? 0.5 : 0.9,
      spin: spin.toDouble(),
      turnHz: (turns, turns * 2.3),
      burst: form.throws,
      nightGlow:
          material == EffectMaterial.hearts || material == EffectMaterial.stars,
    );
  }

  /// The points, drops and bubbles of [material] in [form], as [paper]: how many, their
  /// speed, fan, gravity, drag, size and life. Water [drips] from who, or is a fountain.
  static LitRecipe pieces(
      EffectMaterial material, EffectForm form, double s, double fan,
      {bool drips = false, int? count}) {
    final wide = math.min(fan, 140.0);
    final (n, speed, spread, gravity, drag, size, life) =
        switch ((material, form)) {
      (EffectMaterial.stars, EffectForm.burst) => //
        (36, (420, 1300), fan, 60, 3.0, (24, 48), (0.8, 1.3)),
      (EffectMaterial.stars, _) => // a comet's tail
        (36, (6, 40), 360.0, 12, 0.0, (14, 32), (0.5, 1.1)),
      (EffectMaterial.sparkles, EffectForm.burst) => //
        (46, (420, 1400), fan, 60, 3.4, (22, 50), (0.6, 1.1)),
      (EffectMaterial.sparkles, EffectForm.trail) => // fairy dust
        (44, (8, 46), 360.0, 70, 0.0, (16, 36), (0.6, 1.1)),
      (EffectMaterial.sparkles, EffectForm.impact) => //
        (36, (420, 1500), fan, 60, 3.4, (22, 50), (0.45, 0.85)),
      (EffectMaterial.sparkles || EffectMaterial.stars, _) => //
        (34, (0, 20), fan, 0, 0.0, (22, 50), (0.8, 1.6)),
      (EffectMaterial.water, EffectForm.lasting) when drips => //
        (26, (0, 24), 24.0, 1150, 0.0, (13, 24), (1.7, 1.8)),
      (EffectMaterial.water, EffectForm.lasting) => //
        (40, (700, 900), 24.0, 1150, 0.0, (13, 24), (1.7, 1.8)),
      (EffectMaterial.water, EffectForm.once) => //
        (20, (280, 460), 60.0, 1150, 0.0, (13, 24), (1.7, 1.8)),
      (EffectMaterial.water, EffectForm.burst) => //
        (50, (260, 760), fan, 1150, 0.0, (13, 24), (1.7, 1.8)),
      (EffectMaterial.water, EffectForm.impact) => // a puddle's crown
        (46, (380, 820), wide, 1150, 0.0, (13, 24), (1.7, 1.8)),
      (EffectMaterial.water, _) => //
        (30, (220, 460), 100.0, 1150, 0.0, (13, 24), (1.7, 1.8)),
      (_, EffectForm.burst) => //
        (34, (320, 1200), fan, -170, 2.8, (24, 58), (0.8, 1.7)),
      (_, EffectForm.impact) => // most pop at once
        (11, (260, 860), fan, -70, 2.8, (40, 74), (0.25, 1.1)),
      (_, EffectForm.trail) => //
        (24, (16, 60), 90.0, -70, 0.0, (16, 40), (0.8, 1.6)),
      _ => //
        (20, (60, 120), 36.0, -12, 0.0, (24, 58), (1.5, 2.8)),
    };
    final k = form.throws || material == EffectMaterial.water ? s : 1;
    return LitRecipe(
      kind: switch (material) {
        EffectMaterial.stars => LitKind.risingStars,
        EffectMaterial.sparkles => LitKind.sparkle,
        EffectMaterial.water => LitKind.drop,
        _ => LitKind.bubble,
      },
      count: count ?? n,
      speed: (speed.$1 * k.toDouble(), speed.$2 * k.toDouble()),
      spread: spread,
      gravity: gravity.toDouble(),
      drag: (drag, drag),
      size: (size.$1 * s, size.$2 * s),
      life: life,
      // Sparkles' glints and the rings of drops; every bubble pops.
      glint: switch (material) {
        EffectMaterial.bubbles => 1,
        EffectMaterial.water when form == EffectForm.once => 0.3,
        EffectMaterial.water || EffectMaterial.sparkles => 0.6,
        _ => 0,
      },
      sway: switch (material) {
        EffectMaterial.bubbles => (6, 20),
        _ => (0, 0),
      },
      swayHz: (0.28, 0.65),
      burst: form.throws,
      blend: material == EffectMaterial.stars ||
              material == EffectMaterial.sparkles
          ? LitBlend.glow
          : LitBlend.over,
    );
  }

  /// The scraps an impact throws out ([strength] 0..1), [size] times the normal size.
  static PaperRecipe scraps(double strength, {double size = 1}) => PaperRecipe(
        pieces: const [PaperPiece.scrap, PaperPiece.star, PaperPiece.scrap],
        count: (14 + 26 * strength).round(),
        life: (0.5, 0.8),
        size: (22 * size, (34 + 20 * strength) * size),
        speed: (420 * size, 1100 * size),
        spreadDeg: 80,
        gravity: 420,
        drag: 2.6,
        spin: 5,
        turnHz: (1, 2.2),
        burst: true,
      );

  /// The wide rings of a puddle that was hit.
  static LitRecipe rings(double s) => LitRecipe(
        kind: LitKind.drop,
        count: 3,
        size: (120 * s, 230 * s),
        life: (0.5, 0.7),
        glint: 1,
        burst: true,
        blend: LitBlend.over,
      );

  /// White snow in [form] (owner, 2027-01-02: "use white snow maybe a few more particles and i
  /// little sparkle"): a few clumps among many fine grains. Thrown, it flies up as a spray of
  /// powder, falls softly and lies on the ground for a moment; else it falls as flakes of
  /// several sizes.
  static LitRecipe snow(EffectForm form, double s, double fan) {
    final (n, speed, spread, gravity, drag, size, life) = switch (form) {
      EffectForm.burst => //
        (112, (160, 1000), fan, 420, 2.9, (15, 28), (1.0, 1.6)),
      EffectForm.impact => //
        (100, (160, 940), fan, 460, 2.9, (15, 28), (0.9, 1.4)),
      EffectForm.trail => //
        (64, (50, 260), 120.0, 420, 2.2, (11, 20), (0.6, 1.1)),
      _ => //
        (64, (60, 120), 50.0, 0, 0.0, (14, 23), (1.9, 2.9)),
    };
    final k = form.stays ? 1.0 : s;
    return LitRecipe(
      kind: LitKind.clump,
      count: n,
      layers: form.stays
          ? const [
              LitLayer(share: 0.4, size: 0.36, speed: 0.8),
              LitLayer(share: 0.35, size: 0.62),
              LitLayer(share: 0.25),
            ]
          : const [
              LitLayer(share: 0.66, size: 0.28, speed: 1.4),
              LitLayer(share: 0.24, size: 0.48),
              LitLayer(share: 0.1, speed: 0.8),
            ],
      speed: (speed.$1 * k, speed.$2 * k),
      spread: spread,
      gravity: gravity.toDouble(),
      drag: (drag, drag),
      size: (size.$1 * s, size.$2 * s),
      life: life,
      sway: form.stays ? (16, 42) : (0, 0),
      swayHz: (0.28, 0.65),
      glint: 0.22,
      settles: form.stays ? 0 : 0.7,
      burst: form.throws,
      blend: LitBlend.over,
    );
  }
}

/// The materials' own colours (the toolkit's presets have the same).
const List<int> heartColours = [0xFFFF6FA0, 0xFFFF4D6A, 0xFFFFB0D0];
const List<int> starColours = [0xFFFFE27A, 0xFFFFCB3A];
const List<int> sparkleColours = [0xFFFFD36B, 0xFFFFF0B0, 0xFFBFE4FF];
const List<int> leafColours = [0xFFE0862A, 0xFFC8502A, 0xFFE8B83A, 0xFF8A5A2A];
const List<int> confettiColours = [
  0xFFFF6B6B, 0xFFFFD35A, 0xFF6BD38B, 0xFF6BB8FF, 0xFFC38BFF, //
];

/// The size of what a figure [scale] times the normal height leaves behind.
double trailScale(double scale) => scale.clamp(0.45, 1.7).toDouble();

/// How long a flame a trail of fire left on the ground burns on (seconds), and how far apart
/// they stand (stage units at the normal size).
const (double, double) groundFlameLife = (1.5, 2);
const double groundFlameGap = 24;

/// The small flames a trail of fire leaves standing on the ground, and the embers that rise from
/// them as they go out, [s] times the normal size.
LitRecipe groundFlames(double s) => LitRecipe(
      kind: LitKind.flame,
      count: 42,
      size: (25 * s, 40 * s),
      life: groundFlameLife,
      blend: LitBlend.over,
      grow: -0.62,
      stands: true,
    );
LitRecipe groundEmbers(double s) => LitRecipe(
      kind: LitKind.ember,
      count: 9,
      speed: (30 * s, 75 * s),
      spread: 50,
      size: (6 * s, 10 * s),
      life: (0.5, 1),
      sway: (4, 10),
      swayHz: (0.4, 0.9),
      blend: LitBlend.glow,
    );

/// What a trail of smoke, flames (behind who flies) or sparks leaves behind, [s] times the
/// normal size.
LitRecipe trailRecipe(EffectMaterial material, double s) => switch (material) {
      EffectMaterial.smoke => LitRecipe(
          kind: LitKind.smoke,
          count: 32,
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
