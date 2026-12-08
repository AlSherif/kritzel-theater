// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

import 'crayon.dart';

/// Crayon-style demo drawings: the figures and the meadow of the sample show, also usable as
/// synthetic children's drawings in tests.
///
/// Each painter fills [Size] at any resolution; figures stand on the bottom edge, face right and
/// leave the background transparent, the meadow covers everything with paper. A size with
/// another aspect than the subject's natural one centres the subject horizontally. The same
/// seed gives the same picture.
typedef DemoPainter = void Function(Canvas canvas, Size size, {int seed});

/// Natural width / height of each subject.
const double foxAspectRatio = 1.3;
const double hedgehogAspectRatio = 1.35;
const double owlAspectRatio = 0.8;
const double treeAspectRatio = 0.7;
const double oakAspectRatio = 1.0;
const double meadowAspectRatio = 16 / 9;

const Color _ink = Color(0xFF3A2A1E);
const Color _white = Color(0xFFFFFFFF);

/// Runs [draw] with a [Crayon] in a design box 100 units high (width: [aspectRatio] × 100),
/// scaled to [size] and centred horizontally.
void _inDesignBox(Canvas canvas, Size size, double aspectRatio, int seed,
    void Function(Crayon crayon, double width) draw) {
  final unit = size.height / 100;
  final width = 100 * aspectRatio;
  canvas
    ..save()
    ..scale(unit)
    ..translate((size.width / unit - width) / 2, 0);
  draw(Crayon(canvas, seed: seed), width);
  canvas.restore();
}

Path _oval(double left, double top, double right, double bottom) =>
    Path()..addOval(Rect.fromLTRB(left, top, right, bottom));

Path _circle(double x, double y, double radius) =>
    Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: radius));

Path _polygon(List<(double, double)> points) =>
    Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);

/// The outline of the union of [parts] (a cloud-shaped crown, for example).
Path _union(List<Path> parts) => parts
    .skip(1)
    .fold(parts.first, (a, b) => Path.combine(PathOperation.union, a, b));

/// A fox standing on four legs, with a bushy white-tipped tail.
void paintFox(Canvas canvas, Size size, {int seed = 1}) {
  const orange = Color(0xFFEF7A24);
  _inDesignBox(canvas, size, foxAspectRatio, seed, (crayon, _) {
    crayon.shape(
        Path()
          ..moveTo(38, 62)
          ..cubicTo(18, 66, 4, 48, 12, 24)
          ..cubicTo(22, 30, 32, 42, 46, 52)
          ..close(),
        orange,
        _ink);
    crayon.shape(
        Path()
          ..moveTo(12, 24)
          ..quadraticBezierTo(7, 34, 14, 42)
          ..quadraticBezierTo(21, 33, 12, 24)
          ..close(),
        _white,
        _ink);
    for (final x in [38.0, 50.0]) {
      crayon.shape(_oval(x, 68, x + 8, 97), orange, _ink);
    }
    crayon.shape(_oval(30, 46, 98, 80), orange, _ink);
    for (final x in [78.0, 90.0]) {
      crayon.shape(_oval(x, 68, x + 8, 97), orange, _ink);
    }
    crayon.shape(_polygon([(88, 30), (91, 7), (101, 24)]), orange, _ink);
    crayon.shape(_polygon([(100, 24), (109, 6), (113, 30)]), orange, _ink);
    crayon.shape(_circle(100, 40, 16), orange, _ink);
    crayon.shape(_polygon([(108, 32), (126, 46), (106, 53)]), orange, _ink);
    crayon.shape(_oval(98, 44, 114, 54), _white, _ink, outlineWidth: 1.4);
    crayon.spot(const Offset(104, 35), 2.2, _ink);
    crayon.spot(const Offset(125, 46), 2.4, _ink);
  });
}

/// A hedgehog with a spiky back, a pointed face to the right and two little feet.
void paintHedgehog(Canvas canvas, Size size, {int seed = 1}) {
  const spikes = Color(0xFF7A5230);
  const skin = Color(0xFFE9C58F);
  _inDesignBox(canvas, size, hedgehogAspectRatio, seed, (crayon, _) {
    for (final x in [40.0, 86.0]) {
      crayon.shape(_oval(x - 8, 89, x + 8, 97), spikes, _ink);
    }
    // Spike tips (odd points) at 1.22 × the radius stay inside the box: 66 − 48 × 1.22 ≈ 7.
    const count = 28;
    final back = <(double, double)>[
      for (var i = 0; i <= count; i++)
        (
          66 +
              math.cos(math.pi + i / count * math.pi * 0.95) *
                  48 *
                  (i.isOdd ? 1.22 : 1.0),
          68 +
              math.sin(math.pi + i / count * math.pi * 0.95) *
                  40 *
                  (i.isOdd ? 1.22 : 1.0),
        ),
      (113, 88),
      (18, 88),
    ];
    crayon.shape(_polygon(back), spikes, _ink);
    crayon.shape(_oval(24, 74, 106, 93), skin, _ink);
    crayon.shape(
        Path()
          ..moveTo(96, 50)
          ..quadraticBezierTo(118, 56, 131, 78)
          ..quadraticBezierTo(116, 92, 94, 88)
          ..close(),
        skin,
        _ink);
    crayon.shape(_circle(104, 56, 4), skin, _ink, outlineWidth: 1.4);
    crayon.spot(const Offset(113, 66), 2.2, _ink);
    crayon.spot(const Offset(130, 78), 3, _ink);
  });
}

/// An owl with ear tufts, big eyes looking right, wings and a light belly.
void paintOwl(Canvas canvas, Size size, {int seed = 1}) {
  const brown = Color(0xFF9A6B3F);
  const belly = Color(0xFFE8D2A6);
  const beak = Color(0xFFF2A51A);
  _inDesignBox(canvas, size, owlAspectRatio, seed, (crayon, _) {
    crayon.shape(_polygon([(18, 26), (13, 5), (32, 18)]), brown, _ink);
    crayon.shape(_polygon([(48, 18), (67, 5), (62, 26)]), brown, _ink);
    crayon.shape(_oval(10, 12, 70, 93), brown, _ink);
    crayon.shape(_oval(22, 46, 58, 89), belly, _ink, outlineWidth: 1.6);
    for (final (x, y) in [(34.0, 60.0), (46.0, 60.0), (40.0, 72.0)]) {
      crayon.line([Offset(x - 3, y), Offset(x, y + 3), Offset(x + 3, y)], brown,
          width: 1.4);
    }
    crayon.shape(_oval(5, 44, 20, 80), brown, _ink);
    crayon.shape(_oval(60, 44, 75, 80), brown, _ink);
    for (final x in [32.0, 52.0]) {
      crayon.shape(_circle(x, 34, 9), _white, _ink, outlineWidth: 1.6);
      crayon.spot(Offset(x + 4, 35), 4, _ink);
    }
    crayon.shape(_polygon([(39, 42), (48, 42), (45, 52)]), beak, _ink,
        outlineWidth: 1.4);
    for (final x in [32.0, 48.0]) {
      for (final dx in [-3.0, 0.0, 3.0]) {
        crayon.line([Offset(x, 92), Offset(x + dx, 97)], beak, width: 1.8);
      }
    }
  });
}

/// A round green tree with a few red apples.
void paintTree(Canvas canvas, Size size, {int seed = 1}) {
  const green = Color(0xFF4CAF50);
  const bark = Color(0xFF8D5A2B);
  _inDesignBox(canvas, size, treeAspectRatio, seed, (crayon, _) {
    crayon.shape(
        _polygon([(28, 97), (31, 50), (39, 50), (43, 97)]), bark, _ink);
    crayon.shape(
        _union([
          _circle(35, 34, 22),
          _circle(20, 46, 14),
          _circle(50, 46, 14),
          _circle(35, 56, 13),
        ]),
        green,
        _ink);
    for (final (x, y) in [(24.0, 40.0), (44.0, 30.0), (40.0, 54.0)]) {
      crayon.spot(Offset(x, y), 3, const Color(0xFFE53935));
    }
  });
}

/// A big old oak with a wide crown and a dark hole in its trunk.
void paintOak(Canvas canvas, Size size, {int seed = 1}) {
  const green = Color(0xFF2E7D32);
  const bark = Color(0xFF6D4C2F);
  _inDesignBox(canvas, size, oakAspectRatio, seed, (crayon, _) {
    crayon.shape(_polygon([(34, 97), (43, 50), (57, 50), (66, 97), (50, 93)]),
        bark, _ink);
    crayon.shape(
        _union([
          _circle(50, 30, 22),
          _circle(28, 40, 18),
          _circle(72, 40, 18),
          _circle(36, 56, 14),
          _circle(64, 56, 14),
          _circle(50, 52, 16),
        ]),
        green,
        _ink);
    crayon.spot(const Offset(51, 79), 5, _ink);
  });
}

/// A sunny meadow: paper sky with a cloud and the sun, a grassy hill with flowers.
void paintMeadow(Canvas canvas, Size size, {int seed = 1}) {
  paintPaper(canvas, size, seed: seed);
  _inDesignBox(canvas, size, meadowAspectRatio, seed, (crayon, width) {
    crayon.shape(
        _union([_circle(40, 21, 7), _circle(49, 17, 9), _circle(58, 21, 7)]),
        _white,
        const Color(0xFF5DA9DD));

    const sun = Offset(150, 20);
    for (var i = 0; i < 10; i++) {
      final direction =
          Offset(math.cos(i * math.pi / 5), math.sin(i * math.pi / 5));
      crayon.line(
          [sun + direction * 13, sun + direction * 19], const Color(0xFFF29D1A),
          width: 1.8);
    }
    crayon.shape(_circle(sun.dx, sun.dy, 10), const Color(0xFFFFD23F),
        const Color(0xFFF29D1A));

    double hill(double x) => 70 + 2.5 * math.sin(x / 18);
    // The hill reaches past the left, right and bottom edges, so its outline shows only on top.
    final top = [for (var x = -6.0; x <= width + 8; x += 2) Offset(x, hill(x))];
    crayon.shape(
        Path()
          ..addPolygon(
              [...top, Offset(top.last.dx, 106), const Offset(-6, 106)], true),
        const Color(0xFF6DBE45),
        const Color(0xFF3E8E2A));
    for (var x = 3.0; x < width; x += 5) {
      crayon.line([
        Offset(x, hill(x) + 1),
        Offset(x + 1.2, hill(x) - 3.5)
      ], const Color(0xFF3E8E2A), width: 1.2);
    }

    const petals = [
      Color(0xFFE53935),
      Color(0xFF8E44AD),
      Color(0xFF3F7FD8),
      Color(0xFFF06292),
    ];
    final xs = [24.0, 58.0, 96.0, 128.0, 160.0];
    for (var i = 0; i < xs.length; i++) {
      final x = xs[i];
      final base = hill(x) + 12 + (i.isEven ? 6 : 0);
      final head = Offset(x, base - 11);
      crayon.line([Offset(x, base), head], const Color(0xFF2F7A22), width: 1.4);
      for (var p = 0; p < 5; p++) {
        final angle = p * 2 * math.pi / 5;
        crayon.spot(head + Offset(math.cos(angle), math.sin(angle)) * 2.6, 2.1,
            petals[i % petals.length]);
      }
      crayon.spot(head, 1.6, const Color(0xFFFFD23F));
    }
  });
}
