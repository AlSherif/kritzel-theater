// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../data/bundled_pen_fonts.dart';
import '../domain/pen_font.dart';
import 'tooth.dart';

/// What the painter needs before it can paint: the paper's tooth and the pen fonts. Loaded once
/// (by the [PictureCacheScope] at the app's root, or by a test) and shared.
final class MediaResources {
  MediaResources(
      {required this.tooth, required this.fonts, this.problems = const []});

  final PaperTooth tooth;
  final PenFonts fonts;

  /// What the pen fonts' reader skipped (for tests and labs; nothing is logged).
  final List<String> problems;

  /// Builds the tooth and reads the bundled pen fonts from [bundle] (default: the app's).
  static Future<MediaResources> load(
      {AssetBundle? bundle, bool inBackground = true}) async {
    final fonts = await loadBundledPenFonts(bundle);
    final tooth = await PaperTooth.build(inBackground: inBackground);
    return MediaResources(
        tooth: tooth, fonts: fonts.fonts, problems: fonts.problems);
  }

  void dispose() => tooth.dispose();
}
