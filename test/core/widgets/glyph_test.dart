// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/widgets/glyph.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show DrawnIcon;
import 'package:material_ui/material_ui.dart';

import '../../support/look.dart';
import '../../support/media.dart';

/// The shared widgets' marks (plan design-home-library, Decision 3): Material's glyph in a
/// plain theme, the look's drawn icon in the theme `themes` builds.
void main() {
  testWidgets('without the look every mark is a Material glyph',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Row(children: [
      for (final id in GlyphId.values) Glyph(id, key: ValueKey(id)),
    ])));
    expect(find.byType(Icon), findsNWidgets(GlyphId.values.length));
    final shown = {
      for (final icon in tester.widgetList<Icon>(find.byType(Icon))) icon.icon,
    };
    expect(shown, hasLength(GlyphId.values.length));
    expect(shown.contains(null), isFalse);
  });

  for (final preset in testPresets) {
    testWidgets('in the look of $preset every mark is drawn at its size',
        (tester) async {
      final media = await loadTestMedia(tester);
      await tester.pumpWidget(lookTestApp(media,
          preset: preset,
          child: Wrap(children: [
            for (final id in GlyphId.values)
              Glyph(id, key: ValueKey(id), size: 28),
          ])));
      await tester.pump();
      expect(find.byType(DrawnIcon), findsNWidgets(GlyphId.values.length));
      for (final id in GlyphId.values) {
        expect(tester.getSize(find.byKey(ValueKey(id))), const Size(28, 28));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
