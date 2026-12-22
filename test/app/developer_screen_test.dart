// SPDX-License-Identifier: AGPL-3.0-or-later

// The developer screen (plan ai-wishes-and-test-stories, T5): the folders it reads, "Load test
// stories" and each result's text; phone and tablet, portrait and landscape. Shown in the hub
// only in a developer build (test/app/settings_screen_test.dart checks it is absent here).

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/developer/developer_screen.dart';
import 'package:kritzel_theater/app/developer/test_pack_install.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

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
          child: MaterialApp(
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
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey(developerMarker)), findsOneWidget);
        expect(find.text(l10n.developerTestPackHow), findsOneWidget);
        expect(
            find.text(folders.map((f) => f.path).join('\n')), findsOneWidget);
        final button = find.byKey(const ValueKey('developerLoadTestStories'));
        expect(tester.getSize(button).height, greaterThanOrEqualTo(56));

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
              TestPackMissing(:final folders) =>
                l10n.developerTestPackMissing(folders.join('\n')),
              TestPackFailed(:final reason) =>
                l10n.developerTestPackFailed(reason),
            });
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the entry opens the screen, in German too', (tester) async {
    const locale = Locale('de');
    final l10n = lookupAppLocalizations(locale);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: DeveloperEntry()),
      ),
    ));
    expect(find.text(l10n.settingsDeveloper), findsOneWidget);
    expect(l10n.developerTestPackLoaded(1, 0, 0),
        startsWith('1 Test-Geschichte geladen'));
    await tester.tap(find.byKey(const ValueKey('settingsDeveloper')));
    await tester.pumpAndSettle();
    expect(find.byType(DeveloperScreen), findsOneWidget);
  });
}
