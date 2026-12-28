// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_fonts.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../support/golden.dart';

/// The golden harness proven (plan themes-module, T5): one swatch board per bundled preset, its
/// ground, ink and palette and a line in each reading font, compared with the tolerant
/// comparator on macOS and Linux alike.
void main() {
  final catalog = lookCatalogOf({
    for (final name in ['themes.json', 'media.json', 'presets.json'])
      name: File('assets/themes/$name').readAsStringSync(),
  });

  setUpAll(loadThemeFonts);

  for (final preset in catalog.presets) {
    testWidgets('the swatch board of ${preset.id.id}', (tester) async {
      setGoldenView(tester, _size);
      await tester.pumpWidget(_SwatchBoard(preset));
      await expectGolden(tester, 'swatches_${preset.id.id}');
    });
  }

  test('every preset has its golden file (written on Linux, the reference)',
      () {
    for (final preset in catalog.presets) {
      expect(
          File('${goldenDir}swatches_${preset.id.id}.png').existsSync(), isTrue,
          reason: preset.id.id);
    }
  });

  test('the golden sizes are the phone and the tablet, both ways round', () {
    expect(goldenSizes.values, [
      const Size(390, 844),
      const Size(844, 390),
      const Size(1024, 1366),
      const Size(1366, 1024),
    ]);
  });
}

const _size = Size(400, 300);

/// A test-only board: the preset's ground with its name in its reading font, its palette as
/// swatches and one line in each bundled reading font, in its ink.
class _SwatchBoard extends StatelessWidget {
  const _SwatchBoard(this.preset);

  final LookPreset preset;

  @override
  Widget build(BuildContext context) {
    final ink = Color(preset.ink);
    TextStyle style(String family, double size) =>
        TextStyle(fontFamily: family, fontSize: size, color: ink, height: 1.2);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        child: Container(
          width: _size.width,
          height: _size.height,
          color: Color(preset.ground),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(preset.nameFor('de'), style: style(preset.readingFont, 24)),
              const SizedBox(height: 8),
              Row(children: [
                for (final colour in preset.palette)
                  Container(
                      width: 36,
                      height: 24,
                      margin: const EdgeInsets.only(right: 8),
                      color: Color(colour)),
                Container(width: 24, height: 24, color: ink),
              ]),
              const SizedBox(height: 10),
              for (final font in bundledReadingFonts)
                Text('Grüße, Bär! Äpfel öffnen 1234',
                    style: style(font.family, 22)),
            ],
          ),
        ),
      ),
    );
  }
}
