// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/about_screen.dart';
import 'package:kritzel_theater/app/impressum.dart';
import 'package:kritzel_theater/app/store_build.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show supportAddress;
import 'package:material_ui/material_ui.dart';

/// "About and legal" (plan privacy-and-store-texts, T2): the Impressum from its asset, the privacy
/// summary, the allowance terms only in a store build, help, the source code and the licences;
/// every link opens outside the app.
void main() {
  const filled = Impressum(
    name: 'Erika Mustermann',
    street: 'Musterstraße 1',
    postalCode: '12345',
    city: 'Musterstadt',
    country: 'DE',
    email: 'hello@kritzeltheater.app',
    phone: '+49 30 1234567',
    vatId: 'DE123456789',
    website: 'https://kritzeltheater.app',
    source: 'https://github.com/AlSherif/kritzel-theater',
  );

  group('the Impressum asset', () {
    final json = jsonDecode(File(impressumAsset).readAsStringSync())
        as Map<String, Object?>;

    test('reads, holds placeholders until the owner fills them', () {
      final impressum = Impressum.fromJson(json);
      expect(impressum.hasPlaceholders, isTrue);
      expect(Impressum.isPlaceholder(impressum.name), isTrue);
      expect(filled.hasPlaceholders, isFalse);
    });

    test('names the support address, the website and the repository', () {
      final impressum = Impressum.fromJson(json);
      expect(impressum.email, supportAddress);
      expect(impressum.website, defaultWebsite);
      expect(impressum.source, defaultSourceUrl);
      expect(impressum.country, 'DE');
    });

    test('empty optional fields read as absent; a missing one is an error', () {
      final impressum =
          Impressum.fromJson({...json, 'phone': '', 'vatId': '  '});
      expect(impressum.phone, isNull);
      expect(impressum.vatId, isNull);
      expect(() => Impressum.fromJson({...json}..remove('name')),
          throwsFormatException);
    });
  });

  test('the website pages per language', () {
    expect(LegalPage.privacy.on('https://kritzeltheater.app', 'de').toString(),
        'https://kritzeltheater.app/de/datenschutz.html');
    expect(LegalPage.terms.on('https://kritzeltheater.app/', 'en').toString(),
        'https://kritzeltheater.app/en/terms.html');
    expect(LegalPage.support.on('https://kritzeltheater.app', 'fr').toString(),
        'https://kritzeltheater.app/en/support.html');
    // Every page the app links to exists in website/.
    for (final page in LegalPage.values) {
      expect(File('website/de/${page.german}').existsSync(), isTrue,
          reason: page.german);
      expect(File('website/en/${page.english}').existsSync(), isTrue,
          reason: page.english);
    }
  });

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'store build: every section and link (${locale.languageCode}, $label)',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final opened = <Uri>[];
        final l10n = lookupAppLocalizations(locale);
        await tester.pumpWidget(_app(locale, [
          storeBuildProvider.overrideWithValue(StoreBuild.play),
          impressumProvider.overrideWith((ref) async => filled),
          openExternalProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ]));
        await tester.pumpAndSettle();
        expect(find.text(l10n.aboutTitle), findsOneWidget);
        for (final key in [
          'aboutImpressum',
          'aboutPrivacy',
          'aboutTerms',
          'aboutSupport',
          'aboutSource',
        ]) {
          await tester.ensureVisible(find.byKey(ValueKey(key)));
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        }
        final imprint = tester
            .widget<SelectableText>(
                find.byKey(const ValueKey('aboutImpressumText')))
            .data!;
        expect(imprint, contains('Erika Mustermann'));
        expect(imprint, contains('12345 Musterstadt'));
        expect(imprint, contains(l10n.aboutCountryGermany));
        expect(imprint, contains(l10n.aboutImpressumVatId('DE123456789')));
        expect(imprint, contains(l10n.aboutImpressumPhone('+49 30 1234567')));
        expect(find.text(l10n.aboutPrivacyKritzelAi), findsOneWidget);

        final de = locale.languageCode == 'de';
        for (final (key, uri) in [
          (
            'aboutPrivacyRead',
            'https://kritzeltheater.app/${de ? 'de/datenschutz' : 'en/privacy'}.html'
          ),
          (
            'aboutTermsRead',
            'https://kritzeltheater.app/${de ? 'de/bedingungen' : 'en/terms'}.html'
          ),
          ('aboutSupportWrite', 'mailto:hello@kritzeltheater.app'),
          (
            'aboutSupportWebsite',
            'https://kritzeltheater.app/${de ? 'de/hilfe' : 'en/support'}.html'
          ),
          ('aboutSourceOpen', 'https://github.com/AlSherif/kritzel-theater'),
        ]) {
          final button = find.byKey(ValueKey(key));
          await tester.ensureVisible(button);
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48),
              reason: key);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(opened.last.toString(), uri, reason: key);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('F-Droid build: no allowance terms, no Kritzel AI line',
      (tester) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(_app(const Locale('en'), [
      storeBuildProvider.overrideWithValue(StoreBuild.fdroid),
      impressumProvider.overrideWith((ref) async => filled),
    ]));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aboutTerms')), findsNothing);
    expect(find.text(l10n.aboutPrivacyKritzelAi), findsNothing);
    expect(find.byKey(const ValueKey('aboutPrivacy')), findsOneWidget);
  });

  testWidgets(
      'the real asset shows its placeholders; a link that fails says where',
      (tester) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(_app(const Locale('en'), [
      storeBuildProvider.overrideWithValue(StoreBuild.appStore),
      openExternalProvider.overrideWithValue((uri) async => false),
    ]));
    await tester.pumpAndSettle();
    final imprint = tester
        .widget<SelectableText>(
            find.byKey(const ValueKey('aboutImpressumText')))
        .data!;
    expect(imprint, contains('<<OWNER_NAME>>'));
    expect(imprint, contains('<<PHONE_OR_EMPTY>>'));
    await tester.ensureVisible(find.byKey(const ValueKey('aboutSupportWrite')));
    await tester.tap(find.byKey(const ValueKey('aboutSupportWrite')));
    await tester.pump();
    expect(find.text(l10n.aboutLinkFailed('hello@kritzeltheater.app')),
        findsOneWidget);
  });
}

Widget _app(Locale locale, List<Override> overrides) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AboutScreen(),
      ),
    );
