// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../tool/themes_gallery/component_demos.dart';
import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The scope and the Material bridge (plan theme-components, T1; Decisions 1 and 2).
void main() {
  /// An app the way `KritzelTheaterApp` builds it: the scope above `MaterialApp`.
  Widget app(MediaResources media,
          {LookChoice choice = LookChoice.defaults,
          Future<LookCatalog> Function()? catalog,
          required Widget home}) =>
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          initialLookChoiceProvider.overrideWithValue(choice),
          lookChoiceStoreProvider.overrideWithValue(_MemoryStore()),
          lookCatalogProvider
              .overrideWith((ref) => catalog?.call() ?? testCatalog),
          iconLibraryProvider.overrideWith((ref) => testIcons),
        ],
        child: PictureCacheScope(
          resources: media,
          child: KritzelThemeScope(
            child: Builder(
              builder: (context) => MaterialApp(
                theme: KritzelThemeScope.of(context).material,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: home,
              ),
            ),
          ),
        ),
      );

  testWidgets(
      'the app shows the family\'s preset: ground, ink and reading font',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final id in testPresets) {
      final preset = testCatalog.presetOrDefault(PresetId(id));
      await tester.pumpWidget(app(media,
          choice: LookChoice(preset: PresetId(id)),
          home: Scaffold(key: ValueKey(id), body: const Text('Hallo'))));
      await tester.pump();
      final context = tester.element(find.text('Hallo'));
      final theme = Theme.of(context);
      expect(KritzelThemeScope.of(context).preset.id, PresetId(id));
      expect(theme.scaffoldBackgroundColor, Color(preset.ground), reason: id);
      expect(theme.colorScheme.onSurface, Color(preset.ink), reason: id);
      expect(theme.textTheme.bodyMedium!.fontFamily, preset.readingFont,
          reason: id);
      expect(theme.brightness, preset.dark ? Brightness.dark : Brightness.light,
          reason: id);
      // Material's own sizes stay (the screens' layouts depend on them until they move)
      expect(theme.textTheme.bodyMedium!.fontSize, 14, reason: id);
      // no button has an outline rule (Decision 3)
      final outlined = theme.outlinedButtonTheme.style!.side!.resolve({});
      expect(outlined == null || outlined == BorderSide.none, isTrue,
          reason: id);
    }
  });

  testWidgets('changing the look changes every screen at once', (tester) async {
    final media = await loadTestMedia(tester);
    await tester
        .pumpWidget(app(media, home: const Scaffold(body: Text('Hallo'))));
    await tester.pump();
    final element = tester.element(find.text('Hallo'));
    expect(KritzelThemeScope.of(element).preset.id, PresetId.kids);
    final container = ProviderScope.containerOf(element);
    await container
        .read(lookChoiceProvider.notifier)
        .choose(const LookChoice(preset: PresetId.teens));
    await tester.pumpAndSettle();
    final teens = testCatalog.presetOrDefault(PresetId.teens);
    final context = tester.element(find.text('Hallo'));
    expect(KritzelThemeScope.of(context).preset.id, PresetId.teens);
    expect(Theme.of(context).scaffoldBackgroundColor, Color(teens.ground));
  });

  testWidgets(
      'the look is there in the first frame, before the definitions are read, '
      'and the theme stays the same object when they arrive', (tester) async {
    final media = await loadTestMedia(tester);
    await tester.pumpWidget(app(media,
        catalog: () => Future.delayed(
            const Duration(milliseconds: 300), () => testCatalog),
        home: const Scaffold(body: Text('Hallo'))));
    final before = Theme.of(tester.element(find.text('Hallo')));
    expect(before.scaffoldBackgroundColor,
        Color(testCatalog.presetOrDefault(PresetId.kids).ground));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    final after = Theme.of(tester.element(find.text('Hallo')));
    expect(identical(before, after), isTrue,
        reason: 'the built-in kids\' preset has the bundled one\'s values');
  });

  testWidgets(
      'the parents\' area shows the grown-ups\' preset in line graphite, also '
      'in a sheet opened from it', (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(app(media,
        choice: const LookChoice(preset: PresetId.little),
        home: Scaffold(
            body: ParentAreaScope(
                child: Builder(
                    builder: (context) => KritzelButton(
                        label: 'Open',
                        onPressed: () => showPaperSheet<void>(context,
                            builder: (context) =>
                                const Text('In the sheet'))))))));
    await tester.pump();
    final outside =
        KritzelThemeScope.of(tester.element(find.byType(Scaffold).first));
    expect(outside.preset.id, PresetId.little);
    final inside =
        KritzelThemeScope.of(tester.element(find.byType(KritzelButton)));
    expect(inside.preset.id, PresetId.grown);
    expect(inside.variant, GraphiteVariant.line);
    expect(
        Theme.of(tester.element(find.byType(KritzelButton)))
            .scaffoldBackgroundColor,
        Color(inside.preset.ground));
    await tester.tap(find.byType(KritzelButton));
    await tester.pumpAndSettle();
    final sheet =
        KritzelThemeScope.of(tester.element(find.text('In the sheet')));
    expect(sheet.preset.id, PresetId.grown);
  });

  testWidgets(
      'the parents\' area keeps its state when the definitions arrive later',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(app(media,
        catalog: () => Future.delayed(
            const Duration(milliseconds: 300), () => testCatalog),
        home: const Scaffold(body: ParentAreaScope(child: TextField()))));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'typed');
    final state = tester.state(find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(
        KritzelThemeScope.of(tester.element(find.byType(TextField))).preset.id,
        PresetId.grown);
    expect(tester.state(find.byType(TextField)), same(state));
    expect(find.text('typed'), findsOneWidget);
  });

  test(
      'snack bars keep Material\'s fixed place in every look (the screens are '
      'laid out for it; a floating one is higher and lay over a last button)',
      () {
    for (final preset in testPresets) {
      expect(testLook(preset).material.snackBarTheme.behavior,
          SnackBarBehavior.fixed,
          reason: preset);
    }
  });

  testWidgets('Material\'s own controls take the preset\'s colours',
      (tester) async {
    final media = await loadTestMedia(tester);
    for (final id in testPresets) {
      final preset = testCatalog.presetOrDefault(PresetId(id));
      await tester.pumpWidget(app(media,
          choice: LookChoice(preset: PresetId(id)),
          home: Scaffold(
              key: ValueKey(id),
              body: const SingleChildScrollView(child: FormDemo()))));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: id);
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.style.color, Color(preset.ink), reason: id);
      expect(field.style.fontFamily, preset.readingFont, reason: id);
    }
  });
}

class _MemoryStore implements LookChoiceStore {
  LookChoice _choice = LookChoice.defaults;

  @override
  Future<LookChoice> read() async => _choice;

  @override
  Future<void> write(LookChoice choice) async => _choice = choice;
}
