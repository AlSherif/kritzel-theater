// SPDX-License-Identifier: AGPL-3.0-or-later

/// The folder of the look's bundled files (`pubspec.yaml` assets and fonts).
const themesAssetDir = 'assets/themes';

/// A reading font bundled with the app: its family (as `pubspec.yaml` declares it and the
/// presets name it) and its file, in `assets/themes/fonts/<family>/` beside `LICENSE.txt` and
/// `credits.txt` (plan themes-module, T3).
final class BundledFont {
  const BundledFont(this.family, this.file);

  final String family;
  final String file;

  String get folder => '$themesAssetDir/fonts/$family';
  String get path => '$folder/$file';
}

/// The five reading fonts (design system section 13), fetched by `tool/themes/fetch_fonts.py`.
const bundledReadingFonts = [
  BundledFont('Chewy', 'Chewy-Regular.ttf'),
  BundledFont('Schoolbell', 'Schoolbell-Regular.ttf'),
  BundledFont('PermanentMarker', 'PermanentMarker-Regular.ttf'),
  BundledFont('ComingSoon', 'ComingSoon-Regular.ttf'),
  BundledFont('PlaypenSans', 'PlaypenSans-Variable.ttf'),
];

/// The four pen fonts' ids: stroke data in `assets/themes/strokes/<id>.json`, made by
/// `tool/themes/strokes/convert.py`, with `LICENSE.txt` and `credits.txt` beside them.
const bundledPenFonts = ['hsans', 'tech', 'osmo', 'relief'];

/// The folder of the stroke files.
const strokesAssetDir = '$themesAssetDir/strokes';
