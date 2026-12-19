// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_de.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_en.dart';
import 'package:kritzel_theater/core/widgets/used_in.dart';

void main() {
  final en = AppLocalizationsEn();
  final de = AppLocalizationsDe();

  test('nobody: no line', () {
    expect(usedInText(en, const []), isNull);
  });

  test('up to three names are all named', () {
    expect(usedInText(en, const ['Dragon trip']), 'Used in “Dragon trip”.');
    expect(usedInText(en, const ['A', 'B']), 'Used in “A” and “B”.');
    expect(usedInText(en, const ['A', 'B', 'C']), 'Used in “A”, “B” and “C”.');
  });

  test('more than three: the first two and how many more', () {
    expect(usedInText(en, const ['Dragon trip', 'Bedtime', 'C', 'D']),
        'Used in “Dragon trip”, “Bedtime” and 2 more.');
    expect(usedInText(de, const ['Drachenreise', 'Gute Nacht', 'C', 'D']),
        'Verwendet in „Drachenreise“, „Gute Nacht“ und 2 weiteren.');
  });
}
