// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n/app_localizations.dart';
import 'impressum.dart';
import 'store_build.dart';

/// The website's pages the app links to (plan privacy-and-store-texts, `website/`): one per
/// language, German for `de`, English otherwise.
enum LegalPage {
  privacy('datenschutz.html', 'privacy.html'),
  terms('bedingungen.html', 'terms.html'),
  support('hilfe.html', 'support.html'),
  imprint('impressum.html', 'imprint.html');

  const LegalPage(this.german, this.english);

  final String german;
  final String english;

  /// The page's address on [website] in the language [languageCode].
  Uri on(String website, String languageCode) {
    final base = website.endsWith('/') ? website : '$website/';
    return Uri.parse(
        languageCode == 'de' ? '${base}de/$german' : '${base}en/$english');
  }
}

/// Opens [uri] outside the app (the browser or the mail app); false when nothing could. Overridden
/// in tests.
final openExternalProvider = Provider<Future<bool> Function(Uri uri)>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  },
);

/// "About and legal" (the settings hub's entry, behind its parent gate; plan
/// privacy-and-store-texts, the "about screen (M5)" of architecture §5): the Impressum from
/// [impressumProvider], the privacy promise in short with the link to the full policy, the terms
/// for Kritzel AI's monthly allowance (store builds only: the F-Droid build has no Kritzel AI),
/// help and contact, the licences page and the source code (AGPL-3.0 § 13). Links open outside the
/// app ([openExternalProvider]); nothing here sends data.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;
    final store = ref.watch(storeBuildProvider).hasStoreServices;
    final impressum = ref.watch(impressumProvider);
    final website = impressum.value?.website ?? defaultWebsite;
    final email = impressum.value?.email ?? defaultSupportEmail;

    Future<void> open(Uri uri) async {
      final messenger = ScaffoldMessenger.of(context);
      final opened = await ref.read(openExternalProvider)(uri);
      if (!opened) {
        messenger.showSnackBar(SnackBar(
            content: Text(l10n.aboutLinkFailed(
                uri.scheme == 'mailto' ? uri.path : uri.toString()))));
      }
    }

    Widget link(String key, IconData icon, String label, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: OutlinedButton.icon(
            key: ValueKey(key),
            onPressed: onTap,
            icon: Icon(icon),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              textStyle: textTheme.titleMedium,
            ),
          ),
        );

    Widget section(
            String key, IconData icon, String title, List<Widget> children) =>
        Card(
          key: ValueKey(key),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 32),
                    const SizedBox(width: 12),
                    Expanded(child: Text(title, style: textTheme.titleLarge)),
                  ],
                ),
                const SizedBox(height: 8),
                ...children,
              ],
            ),
          ),
        );

    Widget bullet(String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(child: Text(text)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(l10n.aboutIntro, style: textTheme.bodyLarge),
                  section('aboutImpressum', Icons.badge_outlined,
                      l10n.aboutImpressumHeading, [
                    switch (impressum) {
                      AsyncData(:final value) =>
                        _ImpressumText(impressum: value),
                      AsyncError() => Text(l10n.aboutImpressumMissing),
                      _ => const LinearProgressIndicator(),
                    },
                  ]),
                  section('aboutPrivacy', Icons.shield_outlined,
                      l10n.aboutPrivacyHeading, [
                    bullet(l10n.aboutPrivacyDevice),
                    bullet(l10n.aboutPrivacyAi),
                    if (store) bullet(l10n.aboutPrivacyKritzelAi),
                    bullet(l10n.aboutPrivacySpeech),
                    link(
                        'aboutPrivacyRead',
                        Icons.open_in_new,
                        l10n.aboutPrivacyRead,
                        () => open(LegalPage.privacy.on(website, language))),
                  ]),
                  if (store)
                    section('aboutTerms', Icons.receipt_long_outlined,
                        l10n.aboutTermsHeading, [
                      Text(l10n.aboutTermsSummary),
                      link(
                          'aboutTermsRead',
                          Icons.open_in_new,
                          l10n.aboutTermsRead,
                          () => open(LegalPage.terms.on(website, language))),
                    ]),
                  section('aboutSupport', Icons.support_agent,
                      l10n.aboutSupportHeading, [
                    Text(l10n.aboutSupportText(email)),
                    link(
                        'aboutSupportWrite',
                        Icons.mail_outline,
                        l10n.aboutSupportWrite,
                        () => open(Uri(scheme: 'mailto', path: email))),
                    link(
                        'aboutSupportWebsite',
                        Icons.open_in_new,
                        l10n.aboutSupportWebsite,
                        () => open(LegalPage.support.on(website, language))),
                  ]),
                  section('aboutSource', Icons.code, l10n.aboutSourceHeading, [
                    Text(l10n.aboutSourceText),
                    link(
                        'aboutSourceOpen',
                        Icons.open_in_new,
                        l10n.aboutSourceOpen,
                        () => open(Uri.parse(
                            impressum.value?.source ?? defaultSourceUrl))),
                    link(
                        'settingsLicences',
                        Icons.description_outlined,
                        l10n.settingsLicences,
                        () => showLicensePage(
                            context: context, applicationName: l10n.appTitle)),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The website and the addresses while the Impressum hasn't loaded (the asset's values).
const defaultWebsite = 'https://kritzeltheater.app';
const defaultSupportEmail = 'hello@kritzeltheater.app';
const defaultSourceUrl = 'https://github.com/AlSherif/kritzel-theater';

class _ImpressumText extends StatelessWidget {
  const _ImpressumText({required this.impressum});

  final Impressum impressum;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final country = impressum.country == 'DE'
        ? l10n.aboutCountryGermany
        : impressum.country;
    return SelectableText(
      key: const ValueKey('aboutImpressumText'),
      [
        impressum.name,
        impressum.street,
        '${impressum.postalCode} ${impressum.city}',
        country,
        '',
        l10n.aboutImpressumEmail(impressum.email),
        if (impressum.phone case final phone?) l10n.aboutImpressumPhone(phone),
        if (impressum.vatId case final vatId?) l10n.aboutImpressumVatId(vatId),
      ].join('\n'),
    );
  }
}
