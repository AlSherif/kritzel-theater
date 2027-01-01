// SPDX-License-Identifier: AGPL-3.0-or-later

// The developer screen (plan ai-wishes-and-test-stories, T5): the folders it reads, "Load test
// stories", "Load demo pack" (plan replace-real-drawings, Decision 18) and each result's text;
// phone and tablet, portrait and landscape. Shown in the hub
// only in a developer build (test/app/settings_screen_test.dart checks it is absent here).

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/developer/developer_screen.dart';
import 'package:kritzel_theater/app/developer/test_pack_install.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../support/finding.dart';
import '../support/look_app.dart';

void main() {
  final folders = [
    Directory('/sdcard/Android/data/app/files/test_pack'),
    Directory('/data/app_flutter/test_pack'),
  ];

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final (result, name) in [
      (const TestPackLoaded(stories: 30, removed: 2, cannotPlay: 1), 'loaded'),
      (TestPackMissing([for (final f in folders) f.path]), 'missing'),
      (const TestPackFailed('stories/x does not match the manifest'), 'failed'),
    ]) {
      testWidgets('shows the folders and the result: $name ($label)',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const locale = Locale('en');
        final l10n = lookupAppLocalizations(locale);
        List<Directory>? asked;
        await tester.pumpWidget(ProviderScope(
          overrides: lookOverrides(),
          child: withLook(MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: DeveloperScreen(
              folders: () async => folders,
              load: (f) async {
                asked = f;
                return result;
              },
            ),
          )),
        ));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey(developerMarker)), findsOneWidget);
        expect(saying(l10n.developerTestPackHow), findsOneWidget);
        expect(saying(folders.map((f) => f.path).join('\n')), findsOneWidget);
        final button = find.byKey(const ValueKey('developerLoadTestStories'));
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));

        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(asked, folders);
        final text = tester
            .widget<Text>(find.byKey(const ValueKey('developerTestPackResult')))
            .data!;
        expect(
            text,
            switch (result) {
              TestPackLoaded() => l10n.developerTestPackLoaded(30, 2, 1),
              DemoPackLoaded() => fail('not a test pack result'),
              TestPackMissing(:final folders) =>
                l10n.developerTestPackMissing(folders.join('\n')),
              TestPackFailed(:final reason) =>
                l10n.developerTestPackFailed(reason),
            });
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('load demo pack: its folders and its result ($label)',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const locale = Locale('en');
      final l10n = lookupAppLocalizations(locale);
      final demo = [Directory('/sdcard/Android/data/app/files/demo_pack')];
      List<Directory>? asked;
      await tester.pumpWidget(ProviderScope(
        overrides: lookOverrides(),
        child: withLook(MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DeveloperScreen(
            folders: () async => folders,
            load: (_) async => fail('the test pack is not loaded'),
            demoFolders: () async => demo,
            loadDemo: (f) async {
              asked = f;
              return const DemoPackLoaded(
                  drawings: 6, stories: 18, cannotPlay: 0);
            },
          ),
        )),
      ));
      await tester.pumpAndSettle();
      expect(saying(l10n.developerDemoPackHow), findsOneWidget);
      final button = find.byKey(const ValueKey('developerLoadDemoPack'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(
          tester
              .widget<SelectableText>(
                  find.byKey(const ValueKey('developerDemoPackFolders')))
              .data,
          demo.single.path);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(asked, demo);
      expect(
          tester
              .widget<Text>(
                  find.byKey(const ValueKey('developerDemoPackResult')))
              .data,
          l10n.developerDemoPackLoaded(6, 18, 0));
      expect(
          find.byKey(const ValueKey('developerTestPackResult')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the entry opens the screen, in German too', (tester) async {
    const locale = Locale('de');
    final l10n = lookupAppLocalizations(locale);
    await tester.pumpWidget(ProviderScope(
      overrides: lookOverrides(),
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: DeveloperEntry()),
      )),
    ));
    expect(saying(l10n.settingsDeveloper), findsOneWidget);
    expect(l10n.developerTestPackLoaded(1, 0, 0),
        startsWith('1 Test-Geschichte geladen'));
    expect(l10n.developerDemoPackLoaded(6, 18, 0),
        startsWith('Demo-Paket geladen: 6 Bilder, 18 Geschichten'));
    await tester.tap(find.byKey(const ValueKey('settingsDeveloper')));
    await tester.pumpAndSettle();
    expect(find.byType(DeveloperScreen), findsOneWidget);
  });
}
