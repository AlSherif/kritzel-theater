// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/bundled_fonts.dart';

/// Adds every bundled reading font and pen font to Flutter's licence page, each with its credit
/// and its licence text (read from the assets only when the page opens; design system section
/// 13). Called once by the app shell, beside the voices' and the cut-out model's licences. A
/// text that can't be read leaves its entry out; nothing is logged.
void registerThemeLicences([AssetBundle? bundle]) {
  LicenseRegistry.addLicense(() => themeLicenceEntries(bundle ?? rootBundle));
}

/// The licence page's entries for the look's fonts, in the order the fonts are listed: the
/// reading fonts (`assets/themes/fonts/<family>/credits.txt` and `LICENSE.txt`), then the pen
/// fonts' stroke data (`assets/themes/strokes/<id>.credits.txt` and `<id>.LICENSE.txt`).
Stream<LicenseEntry> themeLicenceEntries(AssetBundle bundle) async* {
  Future<String?> texts(String credits, String licence) async {
    try {
      return '${(await bundle.loadString(credits)).trim()}\n\n'
          '${(await bundle.loadString(licence)).trim()}';
    } on Object {
      return null;
    }
  }

  for (final font in bundledReadingFonts) {
    final text =
        await texts('${font.folder}/credits.txt', '${font.folder}/LICENSE.txt');
    if (text != null) {
      yield LicenseEntryWithLineBreaks(['Font: ${font.family}'], text);
    }
  }
  for (final id in bundledPenFonts) {
    final text = await texts(
        '$strokesAssetDir/$id.credits.txt', '$strokesAssetDir/$id.LICENSE.txt');
    if (text != null) {
      yield LicenseEntryWithLineBreaks(['Pen strokes: $id'], text);
    }
  }
}
