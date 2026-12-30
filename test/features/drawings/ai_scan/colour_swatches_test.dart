// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/figure_fields.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:material_ui/material_ui.dart';

/// A figure's main colours as swatches (usability U31: two shades one word names showed as
/// "Black Black").
void main() {
  ColourShare shade(int argb, double share, ColourWord word) =>
      ColourShare(argb: argb, share: share, word: word);
  final colours = [
    shade(0xFF101010, 0.5, ColourWord.black),
    shade(0xFF2A2A2A, 0.3, ColourWord.black),
    shade(0xFFD03030, 0.2, ColourWord.red),
  ];

  test('each colour word once, the largest share kept', () {
    final distinct = ColourSwatches.distinct(colours);
    expect(distinct.map((c) => c.word), [ColourWord.black, ColourWord.red]);
    expect(distinct.first.argb, 0xFF101010);
  });

  for (final locale in const ['en', 'de']) {
    testWidgets('one swatch and one name per colour ($locale, text scale 2)',
        (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!),
        home: Scaffold(body: ColourSwatches(colours: colours)),
      ));
      expect(find.byKey(const ValueKey('figureColour-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('figureColour-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('figureColour-2')), findsNothing);
      expect(find.text(locale == 'en' ? 'Black' : 'Schwarz'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
