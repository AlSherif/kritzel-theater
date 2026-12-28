// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/media/presentation/drawn_element.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../../tool/themes_gallery/sample_icons.dart';
import '../../../support/golden.dart';
import '../../../support/media.dart';

/// The painter's goldens (plan media-painter, Acceptance): per medium a line, a fill, an icon
/// and a written word with ä ö ü ß, finished, at a phone's and at a tablet's element sizes, and
/// one board frozen 40 % into drawing in. Seeded, so the same picture every run; Linux is the
/// reference (test/support/golden.dart).
void main() {
  // preset, medium: the kids' medium first, then neon, finger paint, graphite
  const cases = [
    ('kids', 'colouredPencil'),
    ('teens', 'neon'),
    ('little', 'fingerPaint'),
    ('grown', 'graphiteLine'),
    ('grown', 'graphiteShaded'),
  ];

  for (final (preset, medium) in cases) {
    for (final (device, scale) in [('phone', 1.0), ('tablet', 1.45)]) {
      testWidgets('$medium, finished, $device sizes', (tester) async {
        final media = await loadTestMedia(tester);
        setGoldenView(tester, _boardFor(scale));
        final look = testCatalog.presetOrDefault(PresetId(preset));
        await tester.pumpWidget(mediaTestApp(media,
            ground: Color(look.ground),
            child: _Board(preset, medium, scale, (drawable, style) {
              return DrawnBox(
                  drawable: drawable, style: style, drawIn: DrawIn.finished);
            })));
        await expectGolden(tester, 'media_${medium}_$device');
      });
    }

    testWidgets('$medium, frozen 40 % into drawing in', (tester) async {
      final media = await loadTestMedia(tester);
      setGoldenView(tester, _boardFor(1));
      final look = testCatalog.presetOrDefault(PresetId(preset));
      await tester.pumpWidget(mediaTestApp(media,
          ground: Color(look.ground),
          child: _Board(preset, medium, 1, (drawable, style) {
            return LayoutBuilder(builder: (context, box) {
              DrawnElement element() => DrawnElement(
                  drawable: drawable,
                  style: style,
                  width: box.maxWidth,
                  height: box.maxHeight,
                  pixelRatio: 2,
                  tooth: media.tooth,
                  fonts: media.fonts,
                  pace: drawPaceOf(drawable, style, DrawIn.first));
              final whole = element()..advanceTo(60000);
              final total = whole.elapsedMilliseconds;
              whole.dispose();
              final frozen = element()..advanceTo(total * 0.4);
              addTearDown(frozen.dispose);
              return CustomPaint(painter: _Frozen(frozen));
            });
          })));
      await expectGolden(tester, 'media_${medium}_drawing');
    });
  }
}

Size _boardFor(double scale) => Size(400, scale > 1 ? 300 : 220);

class _Frozen extends CustomPainter {
  _Frozen(this.element);
  final DrawnElement element;

  @override
  void paint(Canvas canvas, Size size) => element.paint(canvas);

  @override
  bool shouldRepaint(_Frozen old) => false;
}

/// A line, a fill and an icon in a row, a written word below, each made by [make].
class _Board extends StatelessWidget {
  const _Board(this.preset, this.medium, this.scale, this.make);

  final String preset, medium;
  final double scale;
  final Widget Function(Drawable, DrawStyle) make;

  @override
  Widget build(BuildContext context) {
    final look = testCatalog.presetOrDefault(PresetId(preset));
    final palette = sampleIconPalettes[preset]!;
    DrawStyle style(int seed, {bool icon = true}) => testStyle(preset,
        medium: medium,
        seed: seed,
        palette: icon ? palette : null,
        looseLine: preset == 'kids' ? sampleLooseLine : null);
    final icon = 56.0 * scale;
    return SizedBox.fromSize(
      size: _boardFor(scale),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              SizedBox(
                  width: 100,
                  height: icon,
                  child: make(
                      const DrawablePath([
                        PathPart('M4 30 C20 4 34 44 50 22 S84 10 96 26',
                            line: 0, weight: 1.5),
                      ], boxWidth: 100, boxHeight: 48, stretch: true),
                      style(11))),
              const SizedBox(width: 10),
              SizedBox(
                  width: icon,
                  height: icon,
                  child: make(
                      readIconPath('f1 @r 5 6 38 36 9').drawable, style(12))),
              const SizedBox(width: 10),
              SizedBox(
                  width: icon,
                  height: icon,
                  child: make(
                      readIconPath(sampleIcons[preset]!['create']!).drawable,
                      style(13))),
              const SizedBox(width: 10),
              SizedBox(
                  width: icon,
                  height: icon,
                  child: make(
                      readIconPath(sampleIcons[preset]!['play']!).drawable,
                      style(14))),
            ]),
            const SizedBox(height: 8),
            Expanded(
              child: make(
                  DrawableText(
                      preset == 'teens'
                          ? 'GRÜẞE, ÄPFEL ÖL'
                          : 'Grüße, Äpfel öl ẞ',
                      penFont: look.penFont,
                      size: 34 * scale,
                      colourBy:
                          preset == 'kids' ? ColourBy.letter : ColourBy.all),
                  style(15, icon: false)),
            ),
          ],
        ),
      ),
    );
  }
}
