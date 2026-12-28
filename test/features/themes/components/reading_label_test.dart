// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/look.dart';
import '../../../support/media.dart';

/// The label rule (plan theme-components, Decision 4; usability U6 and U14): two lines at
/// full size, then smaller, never a word broken.
void main() {
  const style = TextStyle(fontSize: 20, fontFamily: 'Roboto');

  test('a label that fits keeps its size; two lines come before shrinking', () {
    double factor(String text, double width, {int maxLines = 2}) =>
        ReadingLabel.fitFactor(text, style, width,
            maxLines: maxLines, scaler: TextScaler.noScaling);
    // the test font: every letter is a square of the font size (20)
    expect(factor('Bild scannen', 400), 1);
    // too wide for one line (240), fine on two
    expect(factor('Bild scannen', 200), 1);
    // one word wider than the line: smaller, so it is not broken
    expect(factor('Scheinwerfer', 200), closeTo(200 / 240, 0.08));
    expect(factor('Scheinwerfer', 200), lessThan(1));
    // more than two lines: smaller
    expect(factor('Eine Geschichte aus der Bibliothek', 200), lessThan(1));
    // one line only
    expect(factor('Bild scannen', 200, maxLines: 1), lessThan(1));
    expect(factor('Bild scannen', double.infinity), 1);
  });

  testWidgets('a tile\'s label never breaks a word, at any text scale',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final preset in testPresets) {
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(lookTestApp(media,
            preset: preset,
            textScale: scale,
            child: SizedBox(
                key: ValueKey('$preset $scale'),
                width: 112,
                height: 112,
                child: DrawnTile(
                    label: 'Scheinwerfer',
                    icon: KIcons.spotlight,
                    onTap: () {}))));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$preset $scale');
        final paragraph = tester.renderObject<RenderParagraph>(find.descendant(
            of: find.text('Scheinwerfer'), matching: find.byType(RichText)));
        expect(paragraph.didExceedMaxLines, isFalse, reason: '$preset $scale');
        // one word: one line
        final lines = paragraph
            .getBoxesForSelection(const TextSelection(
                baseOffset: 0, extentOffset: 'Scheinwerfer'.length))
            .map((b) => b.top.round())
            .toSet();
        expect(lines, hasLength(1), reason: '$preset $scale');
      }
    }
  });
}
