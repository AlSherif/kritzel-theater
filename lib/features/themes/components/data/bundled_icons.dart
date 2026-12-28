// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../domain/icon_library.dart';
import 'icon_codec.dart';

/// The folder of the icon files and the files shipped in it.
const iconsAssetDir = 'assets/themes/icons';
const bundledIconFiles = [
  'kids.json',
  'teens.json',
  'little.json',
  'grown.json',
  'common.json',
];
const logosAsset = 'assets/themes/logos.json';

/// The icon forms and logos shipped with the app, read from [bundle] (default: the app's). A
/// file that can't be read is left out and named in the problems.
Future<IconLibrary> loadBundledIcons([AssetBundle? bundle]) async {
  final from = bundle ?? rootBundle;
  final texts = <String, String>{};
  final missing = <String>[];
  String? logos;
  for (final name in bundledIconFiles) {
    try {
      texts[name] = await from.loadString('$iconsAssetDir/$name');
    } on Object catch (e) {
      missing.add('$name: not found ($e)');
    }
  }
  try {
    logos = await from.loadString(logosAsset);
  } on Object catch (e) {
    missing.add('logos.json: not found ($e)');
  }
  final read = iconLibraryOf(texts, logos: logos);
  if (missing.isEmpty) return read;
  return IconLibrary(
      forms: read.forms,
      logos: read.logos,
      problems: [...missing, ...read.problems]);
}
