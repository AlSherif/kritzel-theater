// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n/app_localizations.dart';
import '../features/themes/themes.dart'
    show
        ActionRank,
        IconId,
        KIcons,
        KritzelButton,
        PaperSection,
        ParentPage,
        WaitingMark,
        showNote,
        themedRoute;
import 'impressum.dart';
import 'licences_screen.dart';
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
      final opened = await ref.read(openExternalProvider)(uri);
      if (!opened && context.mounted) {
        showNote(
            context,
            l10n.aboutLinkFailed(
                uri.scheme == 'mailto' ? uri.path : uri.toString()));
      }
    }

    Widget link(String key, IconId icon, String label, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: KritzelButton(
              key: ValueKey(key),
              label: label,
              icon: icon,
              rank: ActionRank.secondary,
              onPressed: onTap,
            ),
          ),
        );

    Widget section(
            String key, IconId icon, String title, List<Widget> children) =>
        PaperSection(
            key: ValueKey(key), icon: icon, title: title, children: children);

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

    return ParentPage(
      title: l10n.aboutTitle,
      screenId: 'about',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(l10n.aboutIntro, style: textTheme.bodyLarge),
          section('aboutImpressum', KIcons.info, l10n.aboutImpressumHeading, [
            switch (impressum) {
              AsyncData(:final value) => _ImpressumText(impressum: value),
              AsyncError() => Text(l10n.aboutImpressumMissing),
              _ => const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: WaitingMark(size: 28)),
            },
          ]),
          section('aboutPrivacy', KIcons.privacy, l10n.aboutPrivacyHeading, [
            bullet(l10n.aboutPrivacyDevice),
            bullet(l10n.aboutPrivacyAi),
            if (store) bullet(l10n.aboutPrivacyKritzelAi),
            bullet(l10n.aboutPrivacySpeech),
            link('aboutPrivacyRead', KIcons.forward, l10n.aboutPrivacyRead,
                () => open(LegalPage.privacy.on(website, language))),
          ]),
          if (store)
            section('aboutTerms', KIcons.wallet, l10n.aboutTermsHeading, [
              Text(l10n.aboutTermsSummary),
              link('aboutTermsRead', KIcons.forward, l10n.aboutTermsRead,
                  () => open(LegalPage.terms.on(website, language))),
            ]),
          section('aboutSupport', KIcons.help, l10n.aboutSupportHeading, [
            Text(l10n.aboutSupportText(email)),
            link('aboutSupportWrite', KIcons.mail, l10n.aboutSupportWrite,
                () => open(Uri(scheme: 'mailto', path: email))),
            link(
                'aboutSupportWebsite',
                KIcons.forward,
                l10n.aboutSupportWebsite,
                () => open(LegalPage.support.on(website, language))),
          ]),
          section('aboutSource', KIcons.developer, l10n.aboutSourceHeading, [
            Text(l10n.aboutSourceText),
            link(
                'aboutSourceOpen',
                KIcons.forward,
                l10n.aboutSourceOpen,
                () => open(
                    Uri.parse(impressum.value?.source ?? defaultSourceUrl))),
            link(
                'settingsLicences',
                KIcons.licences,
                l10n.settingsLicences,
                () => Navigator.of(context)
                    .push(themedRoute<void>((_) => const LicencesScreen()))),
          ]),
        ],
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
