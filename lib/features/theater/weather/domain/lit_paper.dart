// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';
import 'weather_recipes.dart';

// Lit paper (plan effect-looks, T2; FIRST_DRAFT.md, "Lit paper for the remaining effects"):
// hearts, confetti, leaves and scraps as shaded pieces of paper that turn in the air on
// pre-drawn frames, lit by the scene's light. This file is what a piece shows: which frame, which
// side, how bright, where its edge shines and when it glints. Pure Dart; `LitPaper` draws it.

/// The pieces of paper drawn in code.
enum PaperPiece { heart, leaf, scrap, star, dot }

/// How one kind's pieces are born and move (stage units, seconds).
///
/// [count] the pieces alive at intensity 1; [speed] along the field's direction, fanned out by
/// [spreadDeg]; [gravity] (negative: they rise) and [drag] (per second); [sway] sideways at
/// [swayHz]; [spin] the turn in the picture (radians a second, ±) and [turnHz] the turns in the
/// air about the piece's own axis; [burst] all at once instead of a stream.
final class PaperRecipe {
  const PaperRecipe({
    required this.pieces,
    required this.count,
    required this.life,
    required this.size,
    this.speed = (0, 0),
    this.spreadDeg = 0,
    this.gravity = 0,
    this.drag = 0,
    this.sway = 0,
    this.swayHz = 0,
    this.spin = 0,
    this.turnHz = (0.2, 0.5),
    this.burst = false,
    this.nightGlow = false,
  });

  final List<PaperPiece> pieces;
  final int count;
  final (double, double) life;
  final (double, double) size;
  final (double, double) speed;
  final double spreadDeg;
  final double gravity;
  final double drag;
  final double sway;
  final double swayHz;
  final double spin;
  final (double, double) turnHz;
  final bool burst;

  /// Whether the pieces glow softly in the dark (hearts), where the detail level blurs glows.
  final bool nightGlow;

  /// The pieces alive at [intensity] (0..1), within the per-effect cap.
  int countAt(double intensity) => math.min(ParticleBudget.perEffect,
      math.max(1, (count * (0.25 + 0.75 * intensity)).round()));
}

/// The recipes of the stage's own paper kinds (the toolkit's come from their specs).
abstract final class PaperRecipes {
  /// Wind's leaves and scraps, blown across the stage.
  static const PaperRecipe wind = PaperRecipe(
    pieces: [PaperPiece.leaf, PaperPiece.scrap, PaperPiece.leaf],
    count: 36,
    life: (3, 4.5),
    size: (24, 44),
    speed: (360, 680),
    spreadDeg: 14,
    sway: 30,
    swayHz: 1.1,
    spin: 1.6,
    turnHz: (0.5, 1.1),
  );

  /// The scraps an impact throws out ([strength] 0..1).
  static PaperRecipe impact(double strength) => PaperRecipe(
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

/// The turning frames baked for half a turn.
const int paperFrames = 8;

/// The frame of a piece turned by [phase] (radians; 0 = facing us) at [level]: 0..7, the first
/// four its front, the others its back. At full it shows all eight, at lean four, at minimal two
/// of them (the detail table of plan effect-looks).
int paperFrameAt(double phase, StageDetail level) {
  final half = math.acos(math.cos(phase).clamp(-1.0, 1.0)); // 0..π
  final steps = switch (level) {
    StageDetail.full => const [0, 1, 2, 3, 4, 5, 6, 7],
    StageDetail.lean => const [0, 2, 5, 7],
    StageDetail.minimal => const [1, 6],
  };
  final k = (half / math.pi * steps.length).floor().clamp(0, steps.length - 1);
  return steps[k];
}

/// The turn a piece shows at [turn] (radians, evenly growing): it lingers on its faces and
/// flicks past its edge, so it reads as a leaf or a scrap most of the time (T5's reading).
double paperTurn(double turn) => turn - 0.35 * math.sin(2 * turn);

/// How wide frame [frame] is, as a share of the piece's width.
double paperSqueeze(int frame) =>
    math.cos((frame + 0.5) * math.pi / paperFrames).abs();

/// Whether [frame] shows the piece's back.
bool paperBack(int frame) => frame >= paperFrames ~/ 2;

/// How the scene lights one piece: its body's colour ([body], opaque ARGB), how much of the
/// bright edge toward the light shows on each side of the piece ([right] −1..1: right or left;
/// [down] −1..1: below or above; in the piece's own axes), the edge's colour ([edge]) and
/// strength ([edgeAlpha]) and the glint's strength now ([glint], 0..1).
typedef PaperShade = ({
  int body,
  double right,
  double down,
  int edge,
  double edgeAlpha,
  double glint,
});

/// How far the light stands in front of the picture (the z of its direction): enough that a
/// piece facing us is lit, too.
const double _lightZ = 0.62;

/// The shade of a piece of [colour] turned by [phase] about an axis at [angle] (radians, the
/// piece's turn in the picture) in [light]. Without a key (night, "as drawn") a weak light from
/// above stands in: the sky's by day, the moon's cool one in the dark.
PaperShade paperShade(
    int colour, double phase, double angle, ParticleLight light) {
  final keyed = light.keyStrength > 0.02;
  final arc = (keyed ? light.arc : 70.0) * math.pi / 180;
  final flat = math.sqrt(1 - _lightZ * _lightZ);
  final lx = -math.cos(arc) * flat, ly = -math.sin(arc) * flat;
  // The light in the piece's own axes.
  final c = math.cos(angle), s = math.sin(angle);
  final px = lx * c + ly * s, py = -lx * s + ly * c;
  // The visible side's normal: it turns about the piece's upright axis.
  final cos = math.cos(phase);
  final nx = math.sin(phase) * (cos < 0 ? -1 : 1), nz = cos.abs();
  final facing = nx * px + nz * _lightZ;
  final lit = facing.clamp(0.0, 1.0);
  final dark = light.darkness.clamp(0.0, 1.0);
  // The paper's back is a little paler than its front.
  final side = cos < 0 ? mixPaper(colour, 0xFFFFFFFF, 0.28) : colour;
  // The sky's light lifted (paper is bright), then the key's on the side that faces it.
  // At night the moon still shows its colour (T5's reading: confetti and leaves were lost in
  // the dark).
  final sky = mixPaper(light.sky, 0xFFFFFFFF, 0.8 - 0.25 * dark);
  final relief = (0.8 + 0.28 * lit) * light.inTheDark;
  final key = light.keyStrength * 0.7 * lit;
  int channel(int shift) {
    final p = ((side >> shift) & 0xFF) / 255;
    final a = ((sky >> shift) & 0xFF) / 255;
    final k = ((light.key >> shift) & 0xFF) / 255;
    final v = p * (a * relief + k * key) + 0.35 * light.flash * p;
    return (v * 255).round().clamp(0, 255);
  }

  final edge = dark > 0.5 && !keyed
      ? 0xFFC4D8FF
      : mixPaper(keyed ? light.key : 0xFFFFFFFF, 0xFFFFFFFF, 0.45);
  final near = ((facing - 0.9) / 0.06).clamp(0.0, 1.0);
  return (
    body: 0xFF000000 | channel(16) << 16 | channel(8) << 8 | channel(0),
    right: (px / flat).clamp(-1.0, 1.0),
    down: (py / flat).clamp(-1.0, 1.0),
    edge: edge,
    edgeAlpha: 0.5 + math.max(0.5 * light.keyStrength, 0.25 * dark),
    glint: near * near * (3 - 2 * near) * (1 - 0.6 * dark),
  );
}

/// Between [a] and [b] (ARGB, [t] 0..1), opaque.
int mixPaper(int a, int b, double t) {
  int ch(int shift) {
    final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}
