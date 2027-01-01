// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/media/presentation/drawn_element.dart';
import 'package:kritzel_theater/features/themes/media/presentation/media_painter.dart';
import 'package:kritzel_theater/features/themes/media/presentation/renderers/dry_renderer.dart';
import 'package:kritzel_theater/features/themes/media/presentation/renderers/finger_paint_renderer.dart';
import 'package:kritzel_theater/features/themes/media/presentation/renderers/neon_renderer.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../../tool/themes_gallery/sample_icons.dart';
import '../../../support/media.dart';

/// Plan media-painter, T3 and T4: the four renderers, the same picture for the same seed, the
/// time limits of drawing in, and a frame that paints only its own new strokes.
void main() {
  const presets = ['little', 'kids', 'teens', 'grown'];

  DrawStyle iconStyle(String preset, {int seed = 7, String? medium}) =>
      testStyle(preset,
          medium: medium,
          seed: seed,
          palette: sampleIconPalettes[preset],
          looseLine: preset == 'kids' ? sampleLooseLine : null);

  DrawablePath icon(String preset, String name) =>
      readIconPath(sampleIcons[preset]![name]!, logo: name == 'logo').drawable;

  DrawnElement element(MediaResources media, Drawable drawable, DrawStyle style,
          {DrawIn drawIn = DrawIn.finished,
          double width = 64,
          double height = 64,
          double ratio = 2}) =>
      DrawnElement(
          drawable: drawable,
          style: style,
          width: width,
          height: height,
          pixelRatio: ratio,
          tooth: media.tooth,
          fonts: media.fonts,
          pace: drawPaceOf(drawable, style, drawIn));

  Future<Uint8List> pixels(WidgetTester tester, DrawnElement e) async {
    final image = e.takeImage()!;
    final data = await tester.runAsync(() => image.toByteData());
    image.dispose();
    return data!.buffer.asUint8List();
  }

  final cutShort = <String>[];

  /// Draws [e] in frames of 16 ms; returns the seconds it took.
  double drawIn(DrawnElement e) {
    var frames = 0;
    while (!e.done && frames < 4000) {
      e.advance(16);
      frames++;
    }
    expect(e.done, isTrue);
    if (e.hitLimit) cutShort.add('${e.drawable}');
    return e.elapsedMilliseconds / 1000;
  }

  test(
      'each renderer has its class; neon and the line-only graphite fill nothing',
      () {
    MediaPainter of(String id) => MediaPainter.of(testCatalog.medium(id)!);
    expect(of('fingerPaint'), isA<FingerPaintRenderer>());
    expect(of('colouredPencil'), isA<ColouredPencilRenderer>());
    expect(of('graphiteLine'), isA<GraphiteRenderer>());
    expect(of('graphiteShaded'), isA<GraphiteRenderer>());
    expect(of('neon'), isA<NeonRenderer>());
    expect({
      for (final id in testCatalog.media.map((m) => m.id)) id: of(id).fills
    }, {
      'fingerPaint': true,
      'colouredPencil': true,
      'graphiteLine': false,
      'graphiteShaded': true,
      'neon': false,
    });
    // the look's numbers come from media.json
    expect(of('colouredPencil').numbers.w, 2.6);
    expect(of('colouredPencil').numbers.outlineSelf, isTrue);
    expect(of('fingerPaint').numbers.iconLinesOff, isTrue);
    expect(of('neon').numbers.glowStrokes, 3);
  });

  testWidgets('the same seed gives the same picture, another seed another',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final preset in presets) {
      Future<Uint8List> paint(int seed) async {
        final e = element(
            media, icon(preset, 'create'), iconStyle(preset, seed: seed))
          ..finish();
        final out = await pixels(tester, e);
        e.dispose();
        return out;
      }

      final a = await paint(7), b = await paint(7), c = await paint(8);
      expect(a.any((v) => v != 0), isTrue, reason: preset);
      expect(a, b, reason: preset);
      expect(a, isNot(c), reason: preset);
    }
  });

  testWidgets('a written word is the same picture for the same seed',
      (tester) async {
    final media = await loadTestMedia(tester);
    Future<Uint8List> paint(String preset) async {
      final look = testCatalog.presetOrDefault(PresetId(preset));
      final e = element(media, DrawableText('Grüße ẞ', penFont: look.penFont),
          testStyle(preset),
          width: 220, height: 60)
        ..finish();
      final out = await pixels(tester, e);
      e.dispose();
      return out;
    }

    for (final preset in presets) {
      expect(await paint(preset), await paint(preset), reason: preset);
    }
  });

  testWidgets('a heading never takes longer than 5 s, 2.5 s at the later pace',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final preset in presets) {
      final look = testCatalog.presetOrDefault(PresetId(preset));
      for (final text in [
        'Geschichte erstellen', // 20 letters
        'Die allerschönsten Geschichten', // 30
        'Ja',
      ]) {
        // 160 high: two lines of 44 at the fonts' line height (1.62), so nothing shrinks
        final heading = DrawableText(text, penFont: look.penFont, size: 44);
        final first = element(media, heading, testStyle(preset),
            drawIn: DrawIn.first, width: 360, height: 160);
        final later = element(media, heading, testStyle(preset),
            drawIn: DrawIn.later, width: 360, height: 160);
        final t1 = drawIn(first), t2 = drawIn(later);
        expect(t1, lessThanOrEqualTo(5.0), reason: '$preset "$text"');
        expect(t2, lessThanOrEqualTo(2.5), reason: '$preset "$text"');
        expect(t2, lessThan(t1), reason: '$preset "$text"');
        if (text.length >= 20) {
          expect(t1, greaterThan(2), reason: 'writing takes its time');
        }
        first.dispose();
        later.dispose();
      }
    }
    // the pace kept every one of them inside its limit; none was cut short at it
    expect(cutShort, isEmpty);
  });

  testWidgets('an icon takes at most 3 s and 1.5 s, a logo 5 s and 2 s',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final preset in presets) {
      for (final name in [...sampleIconNames, 'logo']) {
        final logo = name == 'logo';
        final size = logo ? 108.0 : 56.0;
        final first = element(media, icon(preset, name), iconStyle(preset),
            drawIn: DrawIn.first, width: size, height: size);
        final later = element(media, icon(preset, name), iconStyle(preset),
            drawIn: DrawIn.later, width: size, height: size);
        final t1 = drawIn(first), t2 = drawIn(later);
        expect(t1, lessThanOrEqualTo(logo ? 5.0 : 3.0),
            reason: '$preset/$name');
        expect(t2, lessThanOrEqualTo(logo ? 2.0 : 1.5),
            reason: '$preset/$name');
        first.dispose();
        later.dispose();
      }
    }
    // the pace kept every one of them inside its limit; none was cut short at it
    expect(cutShort, isEmpty);
  });

  testWidgets('drawing in paints only the new strokes in a frame',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final preset in presets) {
      final look = testCatalog.presetOrDefault(PresetId(preset));
      final e = element(
          media,
          DrawableText('Geschichte erstellen', penFont: look.penFont, size: 40),
          testStyle(preset),
          drawIn: DrawIn.first,
          width: 360,
          height: 110);
      final perFrame = <int>[];
      while (!e.done) {
        e.advance(16);
        perFrame.add(e.strokesLastFrame);
      }
      final frames = perFrame.length;
      // every piece of stroke is painted once: the frames' new strokes add up to the picture
      expect(perFrame.reduce((a, b) => a + b), e.strokesPainted,
          reason: preset);
      expect(e.strokesPainted, greaterThan(100), reason: preset);
      // a frame paints what its 16 ms allow at the pace, however much is already drawn: the
      // frames of the second half, on top of half the picture, paint no more than the first
      int most(Iterable<int> counts) => counts.reduce((a, b) => a > b ? a : b);
      expect(most(perFrame), lessThanOrEqualTo(12), reason: preset);
      expect(most(perFrame.skip(frames ~/ 2)),
          lessThanOrEqualTo(most(perFrame.take(frames ~/ 2)) + 2),
          reason: preset);
      // a frame's strokes go into the kept picture in that frame: none waits and is rasterized
      // again in the next ones; a frame without strokes makes no new picture
      final painting = perFrame.where((n) => n > 0).length;
      expect(e.folds, inInclusiveRange(painting, painting + 1), reason: preset);
      expect(painting, lessThan(frames), reason: preset);
      e.dispose();
    }
  });

  testWidgets('drawn in or painted at once, the element ends as one image',
      (tester) async {
    final media = await loadTestMedia(tester);
    final style = iconStyle('kids');
    final e = element(media, icon('kids', 'play'), style, drawIn: DrawIn.first);
    expect(e.takeImage(), isNull, reason: 'not finished yet');
    for (var i = 0; i < 20; i++) {
      e.advance(16);
    }
    expect(e.done, isFalse);
    expect(e.penTip, isNotNull);
    expect(e.penTipKind, PenTipKind.pencil);
    e.finish();
    expect(e.done, isTrue);
    expect(e.penTip, isNull);
    final image = e.takeImage()!;
    expect(image.width, 128);
    expect(image.height, 128);
    expect(e.imageBytes, 128 * 128 * 4);
    image.dispose();
    e.dispose();
    expect(e.advance(16), isFalse);
    expect(element(media, icon('teens', 'play'), iconStyle('teens')).penTipKind,
        PenTipKind.marker);
    expect(
        element(media, icon('little', 'play'), iconStyle('little')).penTipKind,
        PenTipKind.finger);
  });

  testWidgets('drawn in, an icon lays the same strokes as painted at once',
      (tester) async {
    final media = await loadTestMedia(tester);
    // a line in the fill's medium ('m1'), a plain line and a filled part
    final drawable =
        readIconPath('s0m1 M6 8 L40 12;s1 M8 40 L42 36;f2s0 @c 24 24 9')
            .drawable;
    for (final preset in presets) {
      final style = iconStyle(preset);
      final at = element(media, drawable, style)..finish();
      final drawn = element(media, drawable, style, drawIn: DrawIn.first);
      drawIn(drawn);
      // the neon echo and the second pass included: as much of the picture is covered
      int covered(Uint8List rgba) {
        var n = 0;
        for (var i = 3; i < rgba.length; i += 4) {
          if (rgba[i] > 24) n++;
        }
        return n;
      }

      final a = covered(await pixels(tester, at));
      final b = covered(await pixels(tester, drawn));
      printOnFailure('covered: $preset $a $b');
      // neon lays its strokes without chance: the same pixels are covered; the others' grain
      // falls a little differently when a stroke is laid in pieces
      expect(b, closeTo(a, preset == 'teens' ? 0 : a * 0.04), reason: preset);
      at.dispose();
      drawn.dispose();
    }
  });

  testWidgets('paper is simply there, at any pace', (tester) async {
    final media = await loadTestMedia(tester);
    for (final cut in PaperCut.values) {
      final paper = DrawablePaper(cut: cut);
      expect(drawPaceOf(paper, testStyle('kids'), DrawIn.first), isNull);
      final e = element(media, paper, testStyle('kids'),
          drawIn: DrawIn.first, width: 200, height: 60);
      e.advance(16);
      expect(e.done, isTrue);
      final bytes = await pixels(tester, e);
      expect(bytes.any((v) => v != 0), isTrue, reason: '$cut');
      e.dispose();
    }
  });
}
