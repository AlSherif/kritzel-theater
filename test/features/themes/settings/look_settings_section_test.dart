// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look_app.dart';
import '../../../support/media.dart';

/// The settings section "Look" (plan look-setting, T2): the four looks with the chosen one
/// marked, the preview in the chosen look, the pencil choices only for the grown-ups, "Less
/// motion" and "Sounds"; every change shows on the open screens in the same frame cycle and is
/// saved; phone and tablet sizes, both ways round, German and English, text scale 2.0.
void main() {
  const ids = ['little', 'kids', 'teens', 'grown'];
  Finder card(String id) => find.byKey(ValueKey('lookPreset-$id'));
  const page = ValueKey('page');

  Future<MemoryLookStore> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Locale locale = const Locale('en'),
    double textScale = 1,
    LookChoice? choice,
  }) async {
    final media = await loadTestMedia(tester);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryLookStore();
    await tester.pumpWidget(scopedLookApp(
      home: const Scaffold(
        key: page,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: LookSettingsSection(),
          ),
        ),
      ),
      media: media,
      store: store,
      choice: choice,
      locale: locale,
      textScale: textScale,
      disableAnimations: true,
    ));
    await tester.pumpAndSettle();
    return store;
  }

  PresetId lookOf(WidgetTester tester, Finder finder) =>
      KritzelThemeScope.of(tester.element(finder)).preset.id;

  Future<void> tapShown(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      for (final textScale in const [1.0, 2.0]) {
        testWidgets(
            'the looks, the preview and the switches ($label, '
            '${locale.languageCode}, text scale $textScale)', (tester) async {
          await pump(tester, size: size, locale: locale, textScale: textScale);
          final l10n = lookupAppLocalizations(locale);
          for (final text in [
            l10n.lookPresetsHeading,
            l10n.lookPreview,
            l10n.lookLessMotion,
            l10n.lookLessMotionHint,
            l10n.lookSounds,
          ]) {
            expect(find.text(text, skipOffstage: false), findsOneWidget,
                reason: text);
          }
          for (final id in ids) {
            final box = tester.getRect(card(id));
            expect(box.width, greaterThanOrEqualTo(120), reason: id);
            expect(box.height, greaterThanOrEqualTo(120), reason: id);
            expect(box.left, greaterThanOrEqualTo(0));
            expect(box.right, lessThanOrEqualTo(size.width));
          }
          // the kids' look is the chosen one: marked, and the preview shows it
          expect(
              find.descendant(
                  of: card('kids'),
                  matching: find.byKey(const ValueKey('tileSelected'))),
              findsOneWidget);
          expect(find.byKey(const ValueKey('tileSelected')), findsOneWidget);
          final preview = find.byKey(const ValueKey('lookPreview'));
          // a picture: its button takes no focus (keyboard, switch access)
          expect(
              find.descendant(
                  of: preview,
                  matching: find.byType(ExcludeFocus, skipOffstage: false)),
              findsWidgets);
          expect(
              lookOf(
                  tester,
                  find.descendant(
                      of: preview,
                      matching: find.byType(DrawnLogo, skipOffstage: false))),
              PresetId.kids);
          // the pencil choices are the grown-ups' only
          expect(find.byKey(const ValueKey('lookPencil'), skipOffstage: false),
              findsNothing);
          for (final key in ['lookLessMotion', 'lookSounds']) {
            expect(
                tester
                    .getSize(find.byKey(ValueKey(key), skipOffstage: false))
                    .height,
                greaterThanOrEqualTo(48));
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
      'each of the four looks shows on the open screen in the same frame cycle '
      'and is saved', (tester) async {
    final store = await pump(tester);
    for (final id in ['teens', 'little', 'grown', 'kids']) {
      await tapShown(tester, card(id));
      // one pump after the tap: the screen around the section is in the new look
      expect(lookOf(tester, find.byKey(page)).id, id);
      final preset =
          KritzelThemeScope.of(tester.element(find.byKey(page))).preset;
      final theme = Theme.of(tester.element(find.byKey(page)));
      expect(theme.scaffoldBackgroundColor, Color(preset.ground), reason: id);
      expect(
          theme.brightness, id == 'teens' ? Brightness.dark : Brightness.light);
      expect(
          find.descendant(
              of: card(id),
              matching: find.byKey(const ValueKey('tileSelected'))),
          findsOneWidget);
      expect(find.byKey(const ValueKey('tileSelected')), findsOneWidget);
      expect(
          lookOf(
              tester,
              find.descendant(
                  of: find.byKey(const ValueKey('lookPreview')),
                  matching: find.byType(DrawnLogo, skipOffstage: false))),
          PresetId(id));
      await tester.pumpAndSettle();
      expect(store.choice.preset.id, id);
    }
    expect(store.choices, hasLength(4));
    // the cards stay in their own looks whatever is chosen
    for (final id in ids) {
      expect(
          lookOf(
                  tester,
                  find.descendant(
                      of: card(id),
                      matching: find.byType(DrawnLogo, skipOffstage: false)))
              .id,
          id);
    }
  });

  testWidgets('the pencil choices show for the grown-ups only and are saved',
      (tester) async {
    final store = await pump(tester);
    final pencil =
        find.byKey(const ValueKey('lookPencil'), skipOffstage: false);
    expect(pencil, findsNothing);
    await tapShown(tester, card('grown'));
    await tester.pumpAndSettle();
    expect(pencil, findsOneWidget);
    GraphiteUse? chosen() => tester
        .widget<RadioGroup<GraphiteUse>>(find.descendant(
            of: pencil,
            matching:
                find.byType(RadioGroup<GraphiteUse>, skipOffstage: false)))
        .groupValue;
    // the default: now one, now the other
    expect(chosen(), GraphiteUse.random);
    for (final use in GraphiteUse.values) {
      expect(
          find.byKey(ValueKey('lookPencil-${use.name}'), skipOffstage: false),
          findsOneWidget);
    }
    for (final use in [
      GraphiteUse.line,
      GraphiteUse.shaded,
      GraphiteUse.byContent,
      GraphiteUse.random
    ]) {
      await tapShown(tester, find.byKey(ValueKey('lookPencil-${use.name}')));
      await tester.pumpAndSettle();
      expect(chosen(), use);
      expect(store.choice.graphite, use);
      expect(store.choice.preset, PresetId.grown);
    }
    await tapShown(tester, card('teens'));
    await tester.pumpAndSettle();
    expect(pencil, findsNothing);
    // the pencil choice is kept for the next time
    expect(store.choice.graphite, GraphiteUse.random);
  });

  testWidgets('"Less motion" and "Sounds" switch and are saved',
      (tester) async {
    final store = await pump(tester);
    final motion = find.byKey(const ValueKey('lookLessMotion'));
    final sounds = find.byKey(const ValueKey('lookSounds'));
    expect(tester.widget<SwitchListTile>(motion).value, isFalse);
    // off unless the family switches them on (owner, 2026-12-29)
    expect(tester.widget<SwitchListTile>(sounds).value, isFalse);
    await tapShown(tester, motion);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(motion).value, isTrue);
    expect(store.choice.lessMotion, isTrue);
    await tapShown(tester, sounds);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(sounds).value, isTrue);
    expect(store.choice, const LookChoice(lessMotion: true, sounds: true));
  });

  testWidgets('a stored look nobody knows shows the kids\' look as chosen',
      (tester) async {
    await pump(tester, choice: const LookChoice(preset: PresetId('pirates')));
    expect(
        find.descendant(
            of: card('kids'),
            matching: find.byKey(const ValueKey('tileSelected'))),
        findsOneWidget);
  });

  testWidgets(
      'the preview can\'t be taken and is one picture for the screen '
      'reader', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(find.bySemanticsLabel('This is how the app looks'), findsOneWidget);
    expect(find.bySemanticsLabel('Play a story'), findsNothing);
    expect(find.bySemanticsLabel('For kids, Drawing block · Coloured pencil'),
        findsOneWidget);
    handle.dispose();
  });
}
