// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/domain/picture_fields.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/figure_find_labels.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
      'a picture\'s word is labelled as a word, never as the name of a '
      'grouping (code review)', () {
    final l10n = lookupAppLocalizations(const Locale('de'));
    final labels =
        pictureFindLabels(l10n, words: {'round': 'rund', 'tag': 'Tag'});
    expect(labels.choice(PictureFind.tags, 'round'), 'rund');
    // A word nobody labelled shows as it is.
    expect(labels.choice(PictureFind.tags, 'castle'), 'castle');
    // The groupings' own names.
    expect(labels.grouping(PictureFind.byTag), l10n.findGroupTag);
    expect(labels.grouping(PictureFind.byDay), l10n.findGroupDay);
    // The word "tag" is a word like any other in the filter.
    expect(labels.choice(PictureFind.tags, 'tag'), 'Tag');
  });
}
