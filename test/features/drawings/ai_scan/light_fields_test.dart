// SPDX-License-Identifier: AGPL-3.0-or-later

// A figure's light source and glow fields (plan glow-tags, Decisions 1, 3 and 9; the row "Light
// source" since plan effects-round-2): the AI's words as
// chosen chips, the family's edits, the undo and redo per row, in the library's figure sheet
// (the AI results show the same `FigureFields`) at phone and tablet sizes.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;
import 'package:material_ui/material_ui.dart';

import 'fake_analyzer.dart';
import '../library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  /// Mia's box in the room drawing, found as a lamp that glows warm.
  FigureFinding lamp({List<String> light = const ['lamp']}) => FigureFinding(
        box: NormRect(10 / 300, 10 / 200, 50 / 300, 130 / 200),
        name: 'Glimmer',
        what: 'lamp',
        tags: TagSet({
          TagCategory.mood: ['cosy'],
          TagCategory.lightsource: light,
          TagCategory.glow: ['warm'],
        }),
      );

  Future<void> open(WidgetTester tester, Size size, FigureFinding finding,
      {String locale = 'en'}) async {
    await h.fill(tester);
    await tester.runAsync(
        () => h.library.applyAnalysis(h.room.id, analysis([finding])));
    await h.pump(tester, size, const FiguresTab(), locale: locale);
    await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
  }

  bool chosen(WidgetTester tester, String key) =>
      tester.widget<ChoiceChip>(find.byKey(ValueKey(key))).selected;

  Future<TagSet> storedTags(WidgetTester tester) async => (await tester
          .runAsync(() => h.library.figureMetadata(h.figures['Mia']!.id)))!
      .description!
      .tags;

  Finder undo(String row) => find.byKey(ValueKey('fieldUndo-$row'));
  Finder redo(String row) => find.byKey(ValueKey('fieldRedo-$row'));

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      testWidgets(
          'the AI\'s light and glow words: chosen, editable, with undo '
          '($label, $locale)', (tester) async {
        final l10n = lookupAppLocalizations(Locale(locale));
        await open(tester, size, lamp(), locale: locale);

        // Their own rows, localized; not among the other tags. The light row is the figure's
        // light source (plan effects-round-2, Decision 9).
        expect(find.text(l10n.tagCategoryLightsource), findsOneWidget);
        expect(find.text(locale == 'en' ? 'Light source' : 'Lichtquelle'),
            findsOneWidget);
        expect(find.text(l10n.tagCategoryGlow), findsOneWidget);
        expect(
            find.widgetWithText(ChoiceChip, l10n.tagWordLamp), findsOneWidget);
        expect(chosen(tester, 'lightsource-lamp'), isTrue);
        expect(chosen(tester, 'lightsource-sun'), isFalse);
        expect(chosen(tester, 'glow-warm'), isTrue);
        expect(chosen(tester, 'glow-optional'), isFalse);
        expect(find.byKey(const ValueKey('aiTag-mood-cosy')), findsOneWidget);
        expect(find.byKey(const ValueKey('aiTag-light-lamp')), findsNothing);
        expect(undo('light'), findsOneWidget);
        expect(undo('glow'), findsOneWidget);

        // Undo the light: no light, the glow stays; the redo puts the lamp back.
        await h.tapKey(tester, 'fieldUndo-light');
        expect(chosen(tester, 'lightsource-lamp'), isFalse);
        expect((await storedTags(tester)).prefixed, ['mood:cosy', 'glow:warm']);
        expect(redo('light'), findsOneWidget);
        // The tags are the family's now: the other rows' undo ends.
        expect(undo('glow'), findsNothing);
        expect(undo('tags'), findsNothing);
        await h.tapKey(tester, 'fieldRedo-light');
        expect(chosen(tester, 'lightsource-lamp'), isTrue);
        expect(undo('light'), findsOneWidget);

        // Optional goes with one colour hint; a hint replaces the other.
        await h.tapKey(tester, 'glow-optional');
        await h.tapKey(tester, 'glow-golden');
        expect(chosen(tester, 'glow-warm'), isFalse);
        expect((await storedTags(tester)).words[TagCategory.glow],
            ['optional', 'golden']);
        await h.tapKey(tester, 'glow-golden');
        expect(
            (await storedTags(tester)).words[TagCategory.glow], ['optional']);

        // Another light replaces the lamp; tapping it again clears it.
        await h.tapKey(tester, 'lightsource-window');
        expect(chosen(tester, 'lightsource-window'), isTrue);
        expect(chosen(tester, 'lightsource-lamp'), isFalse);
        final tags = await storedTags(tester);
        expect(tags.words[TagCategory.lightsource], ['window']);
        expect(tags.words[TagCategory.mood], ['cosy']);
        expect(undo('light'), findsNothing);
        await h.tapKey(tester, 'lightsource-window');
        expect(
            (await storedTags(tester)).words[TagCategory.lightsource], isNull);
        // Glow words left without a light can still be cleared.
        expect(find.byKey(const ValueKey('field-glow')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await h.closeSheet(tester);
      });
    }
  }

  testWidgets('a light word outside the list shows as written and clears',
      (tester) async {
    await open(tester, librarySizes.first.$1, lamp(light: ['lantern']));
    expect(chosen(tester, 'lightsource-lantern'), isTrue);
    expect(find.text('lantern'), findsOneWidget);
    await h.tapKey(tester, 'lightsource-lantern');
    expect(find.byKey(const ValueKey('lightsource-lantern')), findsNothing);
    expect((await storedTags(tester)).words[TagCategory.lightsource], isNull);
    await h.closeSheet(tester);
  });

  testWidgets('a figure without light words: only the light row, no glow',
      (tester) async {
    await open(
        tester,
        librarySizes.last.$1,
        FigureFinding(
            box: NormRect(10 / 300, 10 / 200, 50 / 300, 130 / 200),
            what: 'girl'));
    expect(find.byKey(const ValueKey('field-light')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-glow')), findsNothing);
    expect(undo('light'), findsNothing);
    await h.closeSheet(tester);
  });
}
