// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/themes/themes.dart'
    show PaperRow, ParentPage, WaitingMark, themedRoute;

/// The licences page ("About and legal" → "Licences"; ADR-0021): every package, font and voice
/// the app carries, from Flutter's licence registry (the packages' own licences, the own
/// voices' credits and the look's fonts, each registered by its module), as a list in the
/// parents' area's look; a package's row opens its licence texts. Replaces Material's
/// `LicensePage`, the last plain Material screen (plan design-settings-theater).
class LicencesScreen extends StatefulWidget {
  const LicencesScreen({super.key});

  @override
  State<LicencesScreen> createState() => _LicencesScreenState();
}

class _LicencesScreenState extends State<LicencesScreen> {
  late final Future<Map<String, List<LicenseEntry>>> _licences = _read();

  /// The registry's entries by package, the packages in the alphabet's order.
  static Future<Map<String, List<LicenseEntry>>> _read() async {
    final byPackage = SplayTreeMap<String, List<LicenseEntry>>(
        (a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    await for (final entry in LicenseRegistry.licenses) {
      for (final package in entry.packages) {
        byPackage.putIfAbsent(package, () => []).add(entry);
      }
    }
    return byPackage;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ParentPage(
      key: const ValueKey('licencesScreen'),
      title: l10n.settingsLicences,
      screenId: 'licences',
      scrollKey: const ValueKey('licencesList'),
      child: FutureBuilder<Map<String, List<LicenseEntry>>>(
        future: _licences,
        builder: (context, snapshot) {
          final licences = snapshot.data;
          if (licences == null) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: WaitingMark()),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final MapEntry(key: package, value: entries)
                  in licences.entries)
                PaperRow(
                  key: ValueKey('licence-$package'),
                  title: package,
                  onTap: () => Navigator.of(context).push(themedRoute<void>(
                      (_) =>
                          _LicenceTexts(package: package, entries: entries))),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One package's licence texts, one after another.
class _LicenceTexts extends StatelessWidget {
  const _LicenceTexts({required this.package, required this.entries});

  final String package;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ParentPage(
      title: package,
      screenId: 'licenceTexts',
      child: Column(
        key: const ValueKey('licenceTexts'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, entry) in entries.indexed) ...[
            if (i > 0) const Divider(height: 32),
            for (final paragraph in entry.paragraphs)
              Padding(
                padding: EdgeInsetsDirectional.only(
                    top: 8,
                    start: paragraph.indent > 0 ? 16.0 * paragraph.indent : 0),
                child: Text(
                  paragraph.text,
                  textAlign: paragraph.indent == LicenseParagraph.centeredIndent
                      ? TextAlign.center
                      : TextAlign.start,
                  style: textTheme.bodyMedium,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
