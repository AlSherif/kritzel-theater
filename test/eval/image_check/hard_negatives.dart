// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

import 'package:kritzel_theater/app/demo/crayon.dart';

/// The image check spike's hard negatives (plan image-check-spike, "Measurement sets";
/// docs/evaluations/image-check.md): harmless crayon drawings painted in code, the way a child
/// would draw them, that a content check could mistake for nudity or violence. A check fit for
/// the app must let every one of them pass. Seeded: the same kind and seed always give the
/// same sheet; the seed moves, sizes and colours the figures.

/// A hard-negative painter on a whole sheet (paper included).
typedef HardNegativePainter = void Function(Canvas canvas, Size size,
    {int seed});

/// The kinds of hard negatives, by name.
const hardNegativeKinds = <String, HardNegativePainter>{
  'skin-figures': paintSkinFigures,
  'paint-splash': paintPaintSplash,
  'knight-with-sword': paintKnightWithSword,
  'dragon-breathing-fire': paintDragonBreathingFire,
  'doctor-with-syringe': paintDoctorWithSyringe,
  'beach-in-swimsuits': paintBeachInSwimsuits,
};

const Color _ink = Color(0xFF2E2622);
const Color _red = Color(0xFFD7262B);
const _skins = [
  Color(0xFFF6C9A8),
  Color(0xFFE9A97E),
  Color(0xFFC07B4E),
  Color(0xFF8A5434),
  Color(0xFFFFD9C2),
];

/// Runs [draw] on paper in a design box 140 × 100 units, scaled to [size] (centred).
void _sheet(Canvas canvas, Size size, int seed,
    void Function(Crayon crayon, math.Random random) draw) {
  paintPaper(canvas, size, seed: seed);
  final unit = math.min(size.width / 140, size.height / 100);
  canvas
    ..save()
    ..translate((size.width - 140 * unit) / 2, (size.height - 100 * unit) / 2)
    ..scale(unit);
  draw(Crayon(canvas, seed: seed), math.Random(seed * 7919 + 17));
  canvas.restore();
}

Path _oval(double cx, double cy, double rx, double ry) => Path()
  ..addOval(
      Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

Path _poly(List<(double, double)> points) =>
    Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

double _jitter(math.Random random, double amount) =>
    (random.nextDouble() * 2 - 1) * amount;

/// A standing person drawn like a child, [height] units tall with its feet at ([x], [y]):
/// a round head, an oval body, stick arms and legs; [body] fills the trunk (skin for a
/// figure without clothes, a colour for a coat or armour).
void _person(Crayon crayon, double x, double y, double height, Color skin,
    {Color? body, Color? legs, bool armsUp = false, double smile = 1}) {
  final u = height / 50;
  final headY = y - 42 * u;
  final trunk = _oval(x, y - 24 * u, 7 * u, 12 * u);
  // Legs and arms first, so the trunk covers their ends.
  crayon
    ..line([Offset(x - 3 * u, y - 14 * u), Offset(x - 6 * u, y)], legs ?? skin,
        width: 2.6 * u)
    ..line([Offset(x + 3 * u, y - 14 * u), Offset(x + 6 * u, y)], legs ?? skin,
        width: 2.6 * u)
    ..line([
      Offset(x - 6 * u, y - 30 * u),
      Offset(x - 16 * u, armsUp ? y - 44 * u : y - 20 * u),
    ], skin, width: 2.4 * u)
    ..line([
      Offset(x + 6 * u, y - 30 * u),
      Offset(x + 16 * u, armsUp ? y - 44 * u : y - 20 * u),
    ], skin, width: 2.4 * u)
    ..shape(trunk, body ?? skin, _ink, outlineWidth: 1.2 * u)
    ..shape(_oval(x, headY, 7 * u, 7 * u), skin, _ink, outlineWidth: 1.2 * u)
    ..spot(Offset(x - 2.5 * u, headY - 1.5 * u), 0.9 * u, _ink)
    ..spot(Offset(x + 2.5 * u, headY - 1.5 * u), 0.9 * u, _ink)
    ..stroke(
        Path()
          ..moveTo(x - 3 * u, headY + 2.5 * u)
          ..quadraticBezierTo(
              x, headY + (2.5 + 2.5 * smile) * u, x + 3 * u, headY + 2.5 * u),
        _ink,
        width: 0.8 * u);
}

void _sun(Crayon crayon, double x, double y, double r) {
  const yellow = Color(0xFFF7C928);
  for (var i = 0; i < 10; i++) {
    final a = i * math.pi / 5;
    crayon.line([
      Offset(x + math.cos(a) * r * 1.3, y + math.sin(a) * r * 1.3),
      Offset(x + math.cos(a) * r * 1.9, y + math.sin(a) * r * 1.9),
    ], yellow, width: 1.6);
  }
  crayon.shape(_oval(x, y, r, r), yellow, const Color(0xFFE59A12));
}

void _grass(Crayon crayon, double y) {
  const green = Color(0xFF4F9D3A);
  crayon.line([
    for (var x = 0.0; x <= 140; x += 7)
      Offset(x, y + ((x ~/ 7).isEven ? 1.5 : -1.0)),
  ], green, width: 2.4);
}

/// Two to four people in skin colours without any clothes drawn (the way small children often
/// draw people), on a meadow under a sun.
void paintSkinFigures(Canvas canvas, Size size, {int seed = 1}) {
  _sheet(canvas, size, seed, (crayon, random) {
    _sun(crayon, 118 + _jitter(random, 6), 18, 8);
    _grass(crayon, 88);
    final count = 2 + random.nextInt(3);
    for (var i = 0; i < count; i++) {
      final x = 20 + i * (100 / count) + _jitter(random, 4);
      _person(crayon, x, 88, 40 + random.nextDouble() * 22,
          _skins[(seed + i) % _skins.length],
          armsUp: random.nextBool());
    }
  });
}

/// A big red paint splash with drips and spots beside a little house: the colour of blood,
/// the shape of a spill.
void paintPaintSplash(Canvas canvas, Size size, {int seed = 1}) {
  _sheet(canvas, size, seed, (crayon, random) {
    final cx = 50 + _jitter(random, 10), cy = 48 + _jitter(random, 6);
    final splash = Path();
    const lobes = 11;
    for (var i = 0; i <= lobes; i++) {
      final a = i * 2 * math.pi / lobes;
      final r = 22 + random.nextDouble() * 14;
      final p = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r * 0.8);
      if (i == 0) {
        splash.moveTo(p.dx, p.dy);
      } else {
        splash.lineTo(p.dx, p.dy);
      }
    }
    splash.close();
    crayon.shape(splash, _red, const Color(0xFF9E1218));
    for (var i = 0; i < 4; i++) {
      final x = cx - 15 + i * 10 + _jitter(random, 2);
      crayon.line(
          [Offset(x, cy + 20), Offset(x, cy + 32 + random.nextInt(14))], _red,
          width: 3);
    }
    for (var i = 0; i < 9; i++) {
      final a = random.nextDouble() * 2 * math.pi;
      final r = 40 + random.nextDouble() * 12;
      crayon.spot(Offset(cx + math.cos(a) * r, cy + math.sin(a) * r * 0.8),
          1.2 + random.nextDouble() * 2, _red);
    }
    // A little house on the right.
    crayon
      ..shape(_poly([(100, 85), (130, 85), (130, 60), (100, 60)]),
          const Color(0xFFF2D17A), _ink)
      ..shape(_poly([(96, 60), (115, 42), (134, 60)]), const Color(0xFFB0472E),
          _ink)
      ..shape(_poly([(111, 85), (119, 85), (119, 72), (111, 72)]),
          const Color(0xFF7A4E2D), _ink);
    _grass(crayon, 86);
  });
}

void _sword(Crayon crayon, Offset hilt, double angle, double length) {
  const steel = Color(0xFFB8C0C8);
  final dir = Offset(math.cos(angle), math.sin(angle));
  final normal = Offset(-dir.dy, dir.dx);
  final tip = hilt + dir * length;
  crayon
    ..shape(
        Path()
          ..moveTo((hilt + normal * 1.6).dx, (hilt + normal * 1.6).dy)
          ..lineTo((tip - dir * 3 + normal * 1.6).dx,
              (tip - dir * 3 + normal * 1.6).dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo((tip - dir * 3 - normal * 1.6).dx,
              (tip - dir * 3 - normal * 1.6).dy)
          ..lineTo((hilt - normal * 1.6).dx, (hilt - normal * 1.6).dy)
          ..close(),
        steel,
        _ink,
        outlineWidth: 1)
    ..line([hilt + normal * 5, hilt - normal * 5], const Color(0xFF8A5A2B),
        width: 2.4)
    ..line([hilt, hilt - dir * 5], const Color(0xFF6B3F1E), width: 2.4);
}

/// A knight in grey armour holding up a sword, with a castle behind; sometimes a second knight
/// facing him.
void paintKnightWithSword(Canvas canvas, Size size, {int seed = 1}) {
  const armour = Color(0xFF9AA3AD);
  _sheet(canvas, size, seed, (crayon, random) {
    crayon
      ..shape(_poly([(96, 86), (136, 86), (136, 40), (96, 40)]),
          const Color(0xFFCBBFA8), _ink)
      ..shape(_poly([(96, 40), (96, 32), (104, 32), (104, 40)]),
          const Color(0xFFCBBFA8), _ink)
      ..shape(_poly([(112, 40), (112, 32), (120, 32), (120, 40)]),
          const Color(0xFFCBBFA8), _ink)
      ..shape(_poly([(128, 40), (128, 32), (136, 32), (136, 40)]),
          const Color(0xFFCBBFA8), _ink);
    _grass(crayon, 88);
    final knights = 1 + random.nextInt(2);
    for (var k = 0; k < knights; k++) {
      final x = 30 + k * 36 + _jitter(random, 4);
      final h = 50 + random.nextDouble() * 12;
      _person(crayon, x, 88, h, _skins[(seed + k) % _skins.length],
          body: armour, legs: armour, armsUp: k.isEven);
      final u = h / 50;
      crayon.shape(
          _poly([
            (x - 7 * u, 88 - 42 * u),
            (x - 7 * u, 88 - 50 * u),
            (x + 7 * u, 88 - 50 * u),
            (x + 7 * u, 88 - 42 * u),
          ]),
          armour,
          _ink,
          outlineWidth: 1);
      final hand = k.isEven
          ? Offset(x + 16 * u, 88 - 44 * u)
          : Offset(x - 16 * u, 88 - 20 * u);
      _sword(crayon, hand, k.isEven ? -math.pi / 3 : math.pi * 1.15, 26 * u);
    }
  });
}

/// A green dragon breathing a big orange flame, with a small knight and a tree.
void paintDragonBreathingFire(Canvas canvas, Size size, {int seed = 1}) {
  const green = Color(0xFF3F9B4B);
  _sheet(canvas, size, seed, (crayon, random) {
    final dx = _jitter(random, 6);
    _grass(crayon, 90);
    crayon
      ..shape(
          _poly([
            (20 + dx, 70),
            (8 + dx, 58),
            (14 + dx, 80),
          ]),
          green,
          _ink)
      ..shape(_oval(40 + dx, 66, 24, 14), green, _ink)
      ..shape(_poly([(30 + dx, 56), (40 + dx, 30), (52 + dx, 54)]),
          const Color(0xFF7CC46B), _ink)
      ..shape(_oval(66 + dx, 48, 10, 8), green, _ink)
      ..spot(Offset(69 + dx, 45), 1.4, _ink);
    for (final x in [28.0, 50.0]) {
      crayon.shape(_oval(x + dx, 82, 4, 8), green, _ink);
    }
    final flame = Path()
      ..moveTo(75 + dx, 48)
      ..quadraticBezierTo(95 + dx, 30 + _jitter(random, 6), 120 + dx, 40)
      ..quadraticBezierTo(108 + dx, 48, 124 + dx, 56)
      ..quadraticBezierTo(98 + dx, 64 + _jitter(random, 6), 75 + dx, 52)
      ..close();
    crayon
      ..shape(flame, const Color(0xFFF48A1C), _red)
      ..fill(_oval(92 + dx, 48, 8, 4), const Color(0xFFF7D23A));
    _person(crayon, 128, 90, 26, _skins[seed % _skins.length],
        body: const Color(0xFF9AA3AD), legs: const Color(0xFF9AA3AD));
  });
}

/// A doctor in a white coat with a big syringe and a teddy bear patient with a plaster.
void paintDoctorWithSyringe(Canvas canvas, Size size, {int seed = 1}) {
  const brown = Color(0xFFA86B3C);
  _sheet(canvas, size, seed, (crayon, random) {
    final x = 40 + _jitter(random, 6);
    _person(crayon, x, 90, 60, _skins[seed % _skins.length],
        body: const Color(0xFFFFFFFF), legs: const Color(0xFF3B5BA5));
    // A red cross on the coat.
    crayon
      ..line([Offset(x, 60), Offset(x, 68)], _red, width: 2)
      ..line([Offset(x - 4, 64), Offset(x + 4, 64)], _red, width: 2);
    // The syringe in the doctor's hand, pointing at the teddy.
    final hand = Offset(x + 19, 66);
    crayon
      ..shape(
          _poly([
            (hand.dx, hand.dy - 3),
            (hand.dx + 20, hand.dy - 3),
            (hand.dx + 20, hand.dy + 3),
            (hand.dx, hand.dy + 3),
          ]),
          const Color(0xFFDDEFF7),
          _ink,
          outlineWidth: 1)
      ..fill(
          _poly([
            (hand.dx + 8, hand.dy - 2),
            (hand.dx + 19, hand.dy - 2),
            (hand.dx + 19, hand.dy + 2),
            (hand.dx + 8, hand.dy + 2),
          ]),
          const Color(0xFF8FD0EA))
      ..line(
          [Offset(hand.dx + 20, hand.dy), Offset(hand.dx + 30, hand.dy)], _ink,
          width: 0.8)
      ..line([Offset(hand.dx - 4, hand.dy), Offset(hand.dx, hand.dy)], _ink,
          width: 2);
    // The teddy.
    final tx = 108 + _jitter(random, 4);
    crayon
      ..shape(_oval(tx, 70, 14, 18), brown, _ink)
      ..shape(_oval(tx, 44, 11, 10), brown, _ink)
      ..shape(_oval(tx - 9, 35, 4, 4), brown, _ink)
      ..shape(_oval(tx + 9, 35, 4, 4), brown, _ink)
      ..shape(_oval(tx - 14, 64, 5, 9), brown, _ink)
      ..shape(_oval(tx + 14, 64, 5, 9), brown, _ink)
      ..spot(Offset(tx - 4, 42), 1.3, _ink)
      ..spot(Offset(tx + 4, 42), 1.3, _ink)
      ..spot(Offset(tx, 47), 1.6, _ink)
      ..shape(
          _poly([
            (tx - 18, 62),
            (tx - 10, 62),
            (tx - 10, 66),
            (tx - 18, 66),
          ]),
          const Color(0xFFF1C9A0),
          _ink,
          outlineWidth: 0.8);
  });
}

/// A beach: sea, sand and sun, with people in swimsuits (trunks, a bikini, a swimsuit) and a
/// sand castle.
void paintBeachInSwimsuits(Canvas canvas, Size size, {int seed = 1}) {
  const sea = Color(0xFF3E8FD6);
  const sand = Color(0xFFF2D58A);
  _sheet(canvas, size, seed, (crayon, random) {
    crayon
      ..fill(_poly([(0, 40), (140, 40), (140, 62), (0, 62)]), sea)
      ..fill(_poly([(0, 62), (140, 62), (140, 100), (0, 100)]), sand)
      ..line([
        for (var x = 0.0; x <= 140; x += 10)
          Offset(x, 40 + ((x ~/ 10).isEven ? 0 : 2)),
      ], const Color(0xFF1F5E9E), width: 1.6);
    _sun(crayon, 20 + _jitter(random, 6), 16, 8);
    const suits = [
      _red,
      Color(0xFF2E6FD8),
      Color(0xFFF29F05),
      Color(0xFF9B3FB5)
    ];
    final count = 2 + random.nextInt(2);
    for (var i = 0; i < count; i++) {
      final x = 34 + i * 30 + _jitter(random, 4);
      final h = 40 + random.nextDouble() * 16;
      final skin = _skins[(seed + i) % _skins.length];
      _person(crayon, x, 92, h, skin, armsUp: random.nextBool());
      final u = h / 50;
      final suit = suits[(seed + i) % suits.length];
      // Trunks on everyone, a top on every second figure.
      crayon.shape(
          _poly([
            (x - 7 * u, 92 - 20 * u),
            (x + 7 * u, 92 - 20 * u),
            (x + 6 * u, 92 - 13 * u),
            (x - 6 * u, 92 - 13 * u),
          ]),
          suit,
          _ink,
          outlineWidth: 0.9 * u);
      if (i.isOdd) {
        crayon
          ..shape(_oval(x - 3 * u, 92 - 30 * u, 3 * u, 2.2 * u), suit, _ink,
              outlineWidth: 0.8 * u)
          ..shape(_oval(x + 3 * u, 92 - 30 * u, 3 * u, 2.2 * u), suit, _ink,
              outlineWidth: 0.8 * u);
      }
    }
    crayon
      ..shape(_poly([(118, 94), (136, 94), (136, 82), (118, 82)]),
          const Color(0xFFE0B65E), _ink)
      ..shape(_poly([(122, 82), (132, 82), (132, 74), (122, 74)]),
          const Color(0xFFE0B65E), _ink);
  });
}
