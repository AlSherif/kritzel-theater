// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Drawing drawing(String id, DateTime at) =>
      Drawing(id: DrawingId(id), createdAt: at, widthPx: 10, heightPx: 10);

  for (final (locale, first, second, other) in [
    (
      'en',
      'Drawing from Dec 14 (1)',
      'Drawing from Dec 14 (2)',
      'Drawing from Dec 3'
    ),
    (
      'de',
      'Bild vom 14. Dez. (1)',
      'Bild vom 14. Dez. (2)',
      'Bild vom 3. Dez.'
    ),
  ]) {
    testWidgets(
        'drawing chips are named by day, numbered on the same day '
        '($locale, U11)', (tester) async {
      late Map<DrawingId, String> labels;
      await tester.pumpWidget(MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: (context) {
          labels = drawingChipLabels(context, [
            drawing('a', DateTime(2026, 12, 14, 9)),
            drawing('b', DateTime(2026, 12, 3, 9)),
            drawing('c', DateTime(2026, 12, 14, 18)),
          ]);
          return const SizedBox();
        }),
      ));
      expect(labels[const DrawingId('a')], first);
      expect(labels[const DrawingId('c')], second);
      expect(labels[const DrawingId('b')], other);
    });
  }
}
