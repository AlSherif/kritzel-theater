// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/components/presentation/cut_out_frame.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../tool/themes_gallery/made_up.dart';
import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The cut-out frame (plan theme-components, T5 and Decision 7): the edge is made once from
/// the picture's outline and kept; the picture itself is never changed. The figure is made up.
void main() {
  Future<Uint8List> bytes(WidgetTester tester, ui.Image image) async {
    final data = await tester
        .runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
    return data!.buffer.asUint8List();
  }

  testWidgets('the source picture is unchanged and the edge is made once',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, const Size(400, 400), pixelRatio: 1);
    final figure = await madeUpCutOut(tester);
    addTearDown(figure.dispose);
    final before = await bytes(tester, figure);
    final provider = RawImageProvider(figure);
    for (final preset in ['kids', 'little', 'teens']) {
      final made = CutOutFrame.debugEdgesMade;
      Widget shown(int build) => lookTestApp(media,
          preset: preset,
          child: Row(
            key: ValueKey(preset),
            mainAxisSize: MainAxisSize.min,
            children: [
              CutOutFrame(
                  image: provider, cacheKey: 'figure-$preset', height: 120),
              // the same figure at the same size a second time: the kept edge
              CutOutFrame(
                  image: provider, cacheKey: 'figure-$preset', height: 120),
              SizedBox(width: build.toDouble()),
            ],
          ));
      await tester.pumpWidget(shown(0));
      await tester.pump();
      await tester.pump();
      expect(CutOutFrame.debugEdgesMade, made + 1, reason: preset);
      // rebuilt again and again: nothing is made anew
      for (var i = 1; i < 6; i++) {
        await tester.pumpWidget(shown(i));
        await tester.pump();
      }
      expect(CutOutFrame.debugEdgesMade, made + 1, reason: preset);
      expect(
          tester.getSize(find.byType(CutOutFrame).first), const Size(90, 120),
          reason: preset);
      expect(tester.takeException(), isNull, reason: preset);
    }
    expect(await bytes(tester, figure), before);
  });

  testWidgets('another size or another figure gets its own edge',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, const Size(400, 400), pixelRatio: 1);
    final figure = await madeUpCutOut(tester);
    addTearDown(figure.dispose);
    final provider = RawImageProvider(figure);
    final made = CutOutFrame.debugEdgesMade;
    await tester.pumpWidget(lookTestApp(media,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CutOutFrame(image: provider, cacheKey: 'a', height: 120),
          CutOutFrame(image: provider, cacheKey: 'a', height: 60),
          CutOutFrame(image: provider, cacheKey: 'b', height: 120),
        ])));
    await tester.pump();
    await tester.pump();
    expect(CutOutFrame.debugEdgesMade, made + 3);
  });

  testWidgets(
      'the edges: a shadow darkens beside the figure, the sticker edge is a '
      'white rim of about 3 % of its height', (tester) async {
    final figure = await madeUpCutOut(tester, width: 120, height: 160);
    addTearDown(figure.dispose);
    const pad = 12.0;
    Future<Uint8List> edge(CutOutEdge kind) async {
      final image = makeCutOutEdge(figure,
          edge: kind, rim: 0.03, width: 120, height: 160, pad: pad);
      expect((image.width, image.height), (144, 184));
      final data = await bytes(tester, image);
      image.dispose();
      return data;
    }

    // a pixel a few pixels left of the body's leftmost point, at its middle height
    int at(Uint8List data, int x, int y) => (y * 144 + x) * 4;
    final shadow = await edge(CutOutEdge.shadow);
    final sticker = await edge(CutOutEdge.stickerEdge);
    final px = (pad + 120 * .15 - 3).round(), py = (pad + 160 * .6).round();
    final s = at(shadow, px, py), r = at(sticker, px, py);
    // the shadow: dark and see-through there
    expect(shadow[s + 3], inExclusiveRange(0, 255));
    expect(shadow[s], lessThan(80));
    // the rim: opaque white there, and gone a little further out
    expect(sticker.sublist(r, r + 4), [255, 255, 255, 255]);
    final far = at(sticker, px - 6, py);
    expect(sticker[far + 3], 0);
    // the figure itself lies unchanged on top of both
    final mid = at(shadow, (pad + 60).round(), (pad + 120).round());
    expect(shadow.sublist(mid, mid + 4), sticker.sublist(mid, mid + 4));
    expect(shadow[mid + 3], 255);
  });
}
