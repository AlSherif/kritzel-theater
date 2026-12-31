// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart'
    show AssetManifest, CachingAssetBundle, StandardMessageCodec, rootBundle;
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

import '../support/finding.dart';
import '../support/look_app.dart';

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

    test(
        'keeps a placeholder in every private field (the repository is public)',
        () {
      // The guard beside scripts/check_release_texts.py: the owner's details go into the
      // git-ignored impressum.local.json or the repository secrets, never into the committed file.
      for (final key in ['name', 'street', 'postalCode', 'city', 'phone']) {
        expect(json[key], isA<String>(), reason: key);
        expect(RegExp(r'^<<[^>]*>>$').hasMatch((json[key]! as String).trim()),
            isTrue,
            reason: '$key must stay a <<…>> placeholder in $impressumAsset');
      }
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

  group('the local override', () {
    final committed = {
      '_comment': 'fill every <<…>>',
      'name': '<<OWNER_NAME>>',
      'street': '<<STREET_AND_NUMBER>>',
      'postalCode': '<<POSTAL_CODE>>',
      'city': '<<CITY>>',
      'country': 'DE',
      'email': 'hello@kritzeltheater.app',
      'phone': '<<PHONE_OR_EMPTY>>',
      'vatId': '',
      'website': 'https://kritzeltheater.app',
      'source': 'https://github.com/AlSherif/kritzel-theater',
    };
    const local = {
      '_comment': 'git-ignored',
      'name': 'Erika Mustermann',
      'street': 'Musterstraße 1',
      'postalCode': '12345',
      'city': 'Musterstadt',
      'phone': '',
    };

    test('its fields win; comments and the rest stay the committed file\'s',
        () {
      final merged = mergeImpressum(committed, local);
      expect(merged['name'], 'Erika Mustermann');
      expect(merged['phone'], '');
      expect(merged['email'], 'hello@kritzeltheater.app');
      expect(merged['_comment'], 'fill every <<…>>');
      expect(mergeImpressum(committed, null), committed);
    });

    test('a build that bundles it shows the owner\'s details', () async {
      final impressum = await loadImpressum(_Bundle({
        impressumAsset: jsonEncode(committed),
        impressumLocalAsset: jsonEncode(local),
      }));
      expect(impressum.hasPlaceholders, isFalse);
      expect(impressum.name, 'Erika Mustermann');
      expect(impressum.postalCode, '12345');
      expect(impressum.phone, isNull);
    });

    test('a build without it shows the placeholders', () async {
      final impressum =
          await loadImpressum(_Bundle({impressumAsset: jsonEncode(committed)}));
      expect(impressum.hasPlaceholders, isTrue);
      expect(impressum.name, '<<OWNER_NAME>>');
    });

    test('a broken one is an error, not skipped', () async {
      await expectLater(
          loadImpressum(_Bundle({
            impressumAsset: jsonEncode(committed),
            impressumLocalAsset: '["Erika"]',
          })),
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
        expect(saying(l10n.aboutTitle), findsOneWidget);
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
        expect(saying(l10n.aboutPrivacyKritzelAi), findsOneWidget);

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
    expect(saying(l10n.aboutPrivacyKritzelAi), findsNothing);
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
    // The owner's machine may hold the git-ignored local file, which the test bundle then carries.
    final manifest = await tester
        .runAsync(() => AssetManifest.loadFromAssetBundle(rootBundle));
    if (!manifest!.listAssets().contains(impressumLocalAsset)) {
      expect(imprint, contains('<<OWNER_NAME>>'));
      expect(imprint, contains('<<PHONE_OR_EMPTY>>'));
    }
    await tester.ensureVisible(find.byKey(const ValueKey('aboutSupportWrite')));
    await tester.tap(find.byKey(const ValueKey('aboutSupportWrite')));
    await tester.pump();
    expect(saying(l10n.aboutLinkFailed('hello@kritzeltheater.app')),
        findsOneWidget);
  });
}

Widget _app(Locale locale, List<Override> overrides) => ProviderScope(
      overrides: [...lookOverrides(), ...overrides],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AboutScreen(),
      )),
    );

/// An asset bundle of [assets] with their asset manifest, as a build writes it; a missing key
/// fails like the platform's bundle.
class _Bundle extends CachingAssetBundle {
  _Bundle(this.assets);

  final Map<String, String> assets;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage({
        for (final asset in assets.keys)
          asset: [
            {'asset': asset}
          ],
      })!;
    }
    return switch (assets[key]) {
      final String text =>
        ByteData.sublistView(Uint8List.fromList(utf8.encode(text))),
      _ => throw FlutterError('Unable to load asset: "$key".'),
    };
  }
}
