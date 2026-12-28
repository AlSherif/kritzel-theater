// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The caption components (plan theme-components, T4c and Decision 12).
void main() {
  Widget bubble(Offset? tip, {int seed = 4, double fill = 0.6}) => Padding(
        padding: const EdgeInsets.all(60),
        child: SpeechBubbleFrame(
            tone: CaptionTone.day,
            fill: fill,
            tailTip: tip,
            seed: seed,
            child: const SizedBox(width: 120, height: 40)),
      );

  /// The repaint boundary around the bubble's drawn outline.
  RenderRepaintBoundary outline(WidgetTester tester) =>
      tester.renderObject<RenderRepaintBoundary>(find
          .descendant(
              of: find.byType(SpeechBubbleFrame),
              matching: find.byType(RepaintBoundary))
          .last);

  Future<Uint8List> pixels(
      WidgetTester tester, RenderRepaintBoundary boundary) async {
    final data = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!;
    });
    return data!.buffer.asUint8List();
  }

  testWidgets(
      'the bubble\'s outline is painted once while the tail\'s tip moves',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, const Size(400, 300), pixelRatio: 1);
    for (final preset in testPresets) {
      await tester.pumpWidget(lookTestApp(media,
          preset: preset,
          child: KeyedSubtree(
              key: ValueKey(preset), child: bubble(const Offset(20, 90)))));
      await tester.pump();
      final boundary = outline(tester);
      final cache =
          PictureCacheScope.of(tester.element(find.byType(SpeechBubbleFrame)))
              .cache;
      final kept = cache.length;
      // the layer's picture: replaced whenever the outline is painted
      final picture = (boundary.debugLayer! as OffsetLayer).firstChild;
      expect(picture, isA<PictureLayer>(), reason: preset);
      boundary.debugResetMetrics();
      for (var i = 0; i < 12; i++) {
        await tester.pumpWidget(lookTestApp(media,
            preset: preset,
            child: KeyedSubtree(
                key: ValueKey(preset),
                child: bubble(Offset(20.0 + i * 6, 90.0 + i * 2)))));
        await tester.pump();
      }
      expect(boundary.debugSymmetricPaintCount, 0, reason: preset);
      expect((boundary.debugLayer! as OffsetLayer).firstChild, same(picture),
          reason: '$preset: the outline was painted again');
      expect(cache.length, kept, reason: '$preset: no new picture was made');
      expect(tester.takeException(), isNull, reason: preset);
    }
  });

  testWidgets('the same seed gives the same outline, another seed another',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, const Size(400, 300), pixelRatio: 1);
    Future<Uint8List> outlineOf(int seed, Offset tip) async {
      await tester.pumpWidget(lookTestApp(media,
          child:
              KeyedSubtree(key: UniqueKey(), child: bubble(tip, seed: seed))));
      await tester.pump();
      return pixels(tester, outline(tester));
    }

    final a = await outlineOf(4, const Offset(20, 90));
    final b = await outlineOf(4, const Offset(150, 120));
    final c = await outlineOf(5, const Offset(20, 90));
    expect(a, b, reason: 'the tail is not part of the outline');
    expect(a, isNot(c));
    expect(a.any((v) => v != 0), isTrue, reason: 'an outline was painted');
  });

  testWidgets('plate and bubble take any fill, also none, in every preset',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, const Size(400, 300), pixelRatio: 1);
    for (final preset in testPresets) {
      for (final tone in CaptionTone.values) {
        for (final fill in [0.0, 0.6, 0.7, 0.94, 1.0]) {
          await tester.pumpWidget(lookTestApp(media,
              preset: preset,
              textScale: 2,
              child: Builder(
                  key: ValueKey('$preset $tone $fill'),
                  builder: (context) {
                    final style = captionTextStyleOf(context,
                        tone: tone, fontSize: 17, outlined: fill == 0);
                    return Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                        padding: const EdgeInsets.all(30),
                        child: SpeechBubbleFrame(
                            tone: tone,
                            fill: fill,
                            tailTip: const Offset(-10, 80),
                            child: Text('Piep!', style: style)),
                      ),
                      CaptionPlate(
                          tone: tone,
                          fill: fill,
                          child: Text('Mimi: Die Wolke!', style: style)),
                    ]);
                  })));
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: '$preset ${tone.name} $fill');
        }
      }
    }
  });

  testWidgets(
      'the caption text style: the reading font at the same letter height in '
      'every look, a halo, or an outline of a tenth of the size',
      (tester) async {
    final media = await loadTestMedia(tester);
    final heights = <String, double>{};
    for (final preset in testPresets) {
      late TextStyle plain, outlined, own;
      late double factor;
      await tester.pumpWidget(lookTestApp(media,
          preset: preset,
          child: Builder(
              key: ValueKey(preset),
              builder: (context) {
                plain = captionTextStyleOf(context,
                    tone: CaptionTone.day, fontSize: 20);
                outlined = captionTextStyleOf(context,
                    tone: CaptionTone.night, fontSize: 20, outlined: true);
                own = captionTextStyleOf(context,
                    tone: CaptionTone.day, fontSize: 20, fontFamily: 'Roboto');
                factor = captionSizeFactorOf(context);
                return const SizedBox();
              })));
      final look = testLook(preset);
      expect(plain.fontFamily, look.preset.readingFont, reason: preset);
      expect(plain.fontSize, 20 * look.preset.readingFontSizeFactor,
          reason: preset);
      expect(factor, look.preset.readingFontSizeFactor, reason: preset);
      heights[preset] = plain.fontSize!;
      final day = CaptionColours.of(look, CaptionTone.day);
      final night = CaptionColours.of(look, CaptionTone.night);
      expect(plain.color, Color(day.text), reason: preset);
      expect(outlined.color, Color(night.text), reason: preset);
      // the halo is the plate's colour, soft; the outline is opaque and a tenth wide
      expect(plain.shadows!.every((s) => s.blurRadius > 0), isTrue);
      final ring = outlined.shadows!.where((s) => s.blurRadius == 0).toList();
      expect(ring.length, greaterThanOrEqualTo(16), reason: preset);
      expect(ring.every((s) => s.color == Color(night.plate)), isTrue);
      expect(ring.map((s) => s.offset.distance).reduce((a, b) => a > b ? a : b),
          closeTo(outlined.fontSize! * captionOutlineShare, 1e-6),
          reason: preset);
      // a font the looks don't know keeps its size
      expect(own.fontFamily, 'Roboto');
      expect(own.fontSize, 20);
    }
    // the fonts differ in letter height at the same size: the factors differ
    expect(heights.values.toSet().length, greaterThan(1));
  });

  test(
      'the tones: a light look\'s night tone is its dark plate with light '
      'text; the dark look is the same in both', () {
    for (final preset in testPresets) {
      final look = testLook(preset);
      final day = CaptionColours.of(look, CaptionTone.day);
      final night = CaptionColours.of(look, CaptionTone.night);
      expect(day.plate, look.preset.ground, reason: preset);
      expect(day.text, look.preset.ink, reason: preset);
      if (look.preset.dark) {
        expect((night.plate, night.text, night.line),
            (day.plate, day.text, day.line));
        expect(day.darkPlate, isTrue);
      } else {
        expect(night.plate, look.preset.ink, reason: preset);
        expect(night.text, look.preset.ground, reason: preset);
        expect(night.darkPlate, isTrue, reason: preset);
        expect(day.darkPlate, isFalse, reason: preset);
      }
      // "Soft" is 60 % for a paper plate and 70 % for a dark one
      expect(CaptionFill.soft(day), look.preset.dark ? 0.70 : 0.60);
      expect(CaptionFill.soft(night), 0.70);
      expect(CaptionFill.solid, 0.94);
    }
  });
}
