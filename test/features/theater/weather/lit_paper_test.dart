// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_recipes.dart';
import 'package:kritzel_theater/features/theater/particles/domain/lit_paper.dart';
import 'package:kritzel_theater/features/theater/weather/domain/weather_recipes.dart';
import 'package:kritzel_theater/features/theater/particles/domain/particle_light.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_paper.dart';

/// Lit paper (plan effect-looks, T2): the frames a turning piece shows at each detail level, the
/// light it takes, and the field that draws it.

const _day =
    ParticleLight(sky: 0xFFDDE6F5, key: 0xFFFFF3E9, keyStrength: 0.3, arc: 28);
const _night = ParticleLight(sky: 0xFF2B3870, darkness: 0.85);

double _luma(int c) =>
    0.2126 * ((c >> 16) & 0xFF) +
    0.7152 * ((c >> 8) & 0xFF) +
    0.0722 * (c & 0xFF);

/// The luminance of [field]'s pixels in [box], drawn on a mid grey, one per pixel.
Future<ByteData> _pixels(LitPaper field, int w, int h) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xFF808080), ui.BlendMode.src);
  field.render(canvas);
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData();
  image.dispose();
  return data!;
}

void main() {
  test('a half turn shows eight, four or two frames, front then back', () {
    for (final (level, count) in [
      (StageDetail.full, 8),
      (StageDetail.lean, 4),
      (StageDetail.minimal, 2),
    ]) {
      final seen = <int>[];
      for (var i = 0; i < 400; i++) {
        final f = paperFrameAt(i / 400 * math.pi, level);
        if (!seen.contains(f)) seen.add(f);
      }
      expect(seen, hasLength(count), reason: '$level');
      expect(seen, [...seen]..sort());
      expect(seen.where(paperBack), hasLength(count ~/ 2));
    }
    // The other half turn shows the same frames the other way round, and it repeats.
    expect(paperFrameAt(2 * math.pi - 0.1, StageDetail.full), 0);
    expect(paperFrameAt(math.pi, StageDetail.full), 7);
    // A piece is widest facing us and thin on its edge.
    expect(paperSqueeze(0), greaterThan(0.95));
    expect(paperSqueeze(3), lessThan(0.25));
    expect(paperSqueeze(4), closeTo(paperSqueeze(3), 1e-9));
  });

  test('the side that faces the key is brighter, its edge shines toward it',
      () {
    // The morning's key stands on the left.
    final toward = paperShade(0xFFFF4D6A, -0.9, 0, _day);
    final away = paperShade(0xFFFF4D6A, 0.9, 0, _day);
    expect(_luma(toward.body), greaterThan(_luma(away.body) + 12));
    expect(toward.right, lessThan(-0.5), reason: 'the edge on the left');
    expect(toward.down, lessThan(0), reason: 'and above');
    // A piece upside down has the light on its own other side.
    final turned = paperShade(0xFFFF4D6A, 0, math.pi, _day);
    expect(turned.right, greaterThan(0.5));
    // Only a piece that faces the light glints, for a part of its turn.
    var glints = 0;
    for (var i = 0; i < 360; i++) {
      if (paperShade(0xFFFFFFFF, i * math.pi / 180, 0, _day).glint > 0.02) {
        glints++;
      }
    }
    expect(glints, inExclusiveRange(5, 110));
  });

  test('a turning piece lingers on its faces and never turns back', () {
    var narrow = 0, last = -1.0;
    for (var i = 0; i < 1000; i++) {
      final turn = paperTurn(i / 1000 * math.pi);
      expect(turn, greaterThan(last));
      last = turn;
      if (paperSqueeze(paperFrameAt(turn, StageDetail.full)) < 0.25) narrow++;
    }
    expect(narrow, inInclusiveRange(100, 170), reason: 'evenly: 250');
  });

  test('paper is darker at night, with a cool edge', () {
    final day = paperShade(0xFFFF6FA0, 0.2, 0, _day);
    final night = paperShade(0xFFFF6FA0, 0.2, 0, _night);
    expect(_luma(night.body), lessThan(_luma(day.body) * 0.75));
    expect(_luma(night.body), greaterThan(_luma(day.body) * 0.5),
        reason: 'still seen');
    final pitch = paperShade(
        0xFFFF6FA0, 0.2, 0, const ParticleLight(sky: 0xFF05070D, darkness: 1));
    expect(_luma(pitch.body), lessThan(_luma(night.body) * 0.6));
    expect(night.edge & 0xFF, greaterThan((night.edge >> 16) & 0xFF),
        reason: 'bluer than red');
    // As drawn (no rig) it is still shaded: a weak light from above.
    expect(paperShade(0xFFFFFFFF, 0, 0, ParticleLight.asDrawn).down,
        lessThan(-0.8));
  });

  LitPaper field(PaperRecipe recipe,
          {ParticleLight light = _day,
          DetailBudget detail = DetailBudget.full,
          bool reduceMotion = false,
          ParticleBudget? budget,
          List<int> colours = const [0xFFFF4D6A]}) =>
      LitPaper(
        recipe: recipe,
        area: const ui.Rect.fromLTWH(700, 400, 60, 40),
        bounds: const ui.Rect.fromLTWH(0, -400, 1600, 1300),
        atlas: LitPaperAtlas.build,
        ownsAtlas: true,
        light: () => light,
        colours: colours,
        directionDeg: -90,
        budget: budget,
        detail: detail,
        reduceMotion: reduceMotion,
        seed: 3,
      );

  const burst = PaperRecipe(
      pieces: PaperPiece.values,
      count: 40,
      life: (1, 1.4),
      size: (30, 40),
      speed: (100, 200),
      spreadDeg: 80,
      burst: true,
      nightGlow: true);

  testWithFlameGame('a burst flies, turns, ends and gives its pieces back',
      (game) async {
    final budget = ParticleBudget();
    final p = field(burst, budget: budget);
    await game.ensureAdd(p);
    p.update(1 / 60);
    expect(p.alive, 40);
    expect(budget.used, 40);
    final before = p.debugTransforms;
    // Paused: the engine stops calling update, so nothing moves.
    game.render(ui.Canvas(ui.PictureRecorder()));
    expect(p.debugTransforms, before);
    p.update(0.1);
    expect(p.debugTransforms, isNot(before));
    for (var i = 0; i < 40; i++) {
      game.update(0.1);
    }
    expect(p.isMounted, isFalse);
    expect(budget.used, 0);
  });

  testWithFlameGame('a stream\'s piece stays opaque to its last moment',
      (game) async {
    // One still piece of four seconds: it is see-through only while it comes and goes.
    final p = field(
        const PaperRecipe(
            pieces: [PaperPiece.leaf], count: 1, life: (4, 4), size: (40, 40)),
        detail: DetailBudget.of(StageDetail.lean));
    await game.ensureAdd(p);
    var pale = 0, frames = 0;
    for (var i = 0; i < 480; i++) {
      p.update(1 / 60);
      if (p.debugDrawn == 0) continue;
      frames++;
      if ((p.debugColours.first >> 24) & 0xFF < 250) pale++;
    }
    expect(frames, greaterThan(300));
    expect(pale / frames, lessThan(0.2));
  });

  testWithFlameGame('glints play at full only, the night glow not at minimal',
      (game) async {
    Future<Set<(double, double)>> cells(
        DetailBudget detail, ParticleLight light) async {
      final p = field(burst, detail: detail, light: light);
      await game.ensureAdd(p);
      final seen = <(double, double)>{};
      for (var i = 0; i < 40; i++) {
        p.update(1 / 60);
        final r = p.debugRects;
        for (var k = 0; k < r.length; k += 4) {
          seen.add((r[k], r[k + 1]));
        }
      }
      p.removeFromParent();
      await game.ready();
      return seen;
    }

    // The last row holds the glint, then the glow.
    final row = PaperPiece.values.length * LitPaperAtlas.cell;
    final glint = (0.0, row), glow = (LitPaperAtlas.cell, row);
    expect(await cells(DetailBudget.full, _day), contains(glint));
    expect(await cells(DetailBudget.full, _day), isNot(contains(glow)));
    expect(await cells(DetailBudget.full, _night), contains(glow));
    expect(await cells(DetailBudget.lean, _night),
        allOf(contains(glow), isNot(contains(glint))));
    expect(await cells(DetailBudget.minimal, _night),
        allOf(isNot(contains(glow)), isNot(contains(glint))));
  });

  testWithFlameGame('under reduced motion a few pieces stand still',
      (game) async {
    final p = field(burst, reduceMotion: true);
    await game.ensureAdd(p);
    for (var i = 0; i < 30; i++) {
      p.update(1 / 60);
    }
    expect(p.alive, LitPaper.stillCount);
    final before = p.debugTransforms;
    p.update(0.2);
    expect(p.debugTransforms, before);
  });

  testWithFlameGame('a stream starts on its way and stops when told',
      (game) async {
    final p = field(PaperRecipes.wind);
    await game.ensureAdd(p);
    p.update(1 / 60);
    expect(p.alive, greaterThan(15));
    for (var i = 0; i < 300; i++) {
      p.update(1 / 60);
      expect(p.alive, lessThanOrEqualTo(36));
    }
    p.stop();
    for (var i = 0; i < 30; i++) {
      game.update(1 / 30);
    }
    expect(p.isMounted, isFalse);
  });

  testWithFlameGame('the piece drawn is lit on its side toward the key',
      (game) async {
    // One big scrap facing us, still: left of it and above it stands the key.
    final p = LitPaper(
      recipe: const PaperRecipe(
          pieces: [PaperPiece.scrap],
          count: 1,
          life: (9, 9),
          size: (150, 150),
          burst: true),
      area: const ui.Rect.fromLTWH(100, 100, 0, 0),
      bounds: const ui.Rect.fromLTWH(0, 0, 200, 200),
      atlas: LitPaperAtlas.build,
      ownsAtlas: true,
      light: () => _day,
      colours: const [0xFFFF4D6A],
      reduceMotion: true,
      seed: 5,
    );
    await game.ensureAdd(p);
    p.update(1);
    final data = await _pixels(p, 200, 200);
    double brightest(Iterable<int> xs) => xs.map((x) {
          final o = (100 * 200 + x) * 4;
          return _luma(data.getUint8(o) << 16 |
              data.getUint8(o + 1) << 8 |
              data.getUint8(o + 2));
        }).reduce(math.max);
    // Along the middle row: the edge zone on the left is brighter than the one on the right.
    final inside = [
      for (var x = 0; x < 200; x++)
        if (data.getUint8((100 * 200 + x) * 4) >
            data.getUint8((100 * 200 + x) * 4 + 1) + 20)
          x
    ];
    expect(inside.length, greaterThan(60), reason: 'the piece is drawn');
    final left = [for (var i = 0; i < 14; i++) inside.first - 6 + i];
    final right = [for (var i = 0; i < 14; i++) inside.last + 6 - i];
    expect(brightest(left), greaterThan(brightest(right) + 15));
  });

  test('the caps hold for every recipe', () {
    for (final r in [PaperRecipes.wind, MaterialRecipes.scraps(1), burst]) {
      expect(r.countAt(1), lessThanOrEqualTo(ParticleBudget.perEffect));
      expect(r.countAt(0), greaterThanOrEqualTo(1));
    }
  });

  testWithFlameGame('a sprite is baked into turning frames and freed',
      (game) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawCircle(const ui.Offset(20, 30), 18,
        ui.Paint()..color = const ui.Color(0xFF3366CC));
    final image = recorder.endRecording().toImageSync(40, 60);
    final atlas = LitPaperAtlas.sprite(
        image: image, source: const ui.Rect.fromLTWH(0, 0, 40, 60));
    final p = LitPaper(
        recipe: burst,
        area: const ui.Rect.fromLTWH(700, 400, 60, 40),
        atlas: () => atlas,
        ownsAtlas: true,
        light: () => _day);
    await game.ensureAdd(p);
    p.update(0.2);
    expect(p.debugDrawn, greaterThan(40));
    p.removeFromParent();
    await game.ready();
    expect(atlas.image.debugDisposed, isTrue);
    expect(image.debugDisposed, isFalse, reason: 'the caller\'s');
    image.dispose();
  });
}
