// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/components/data/icon_codec.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/themes_gallery/made_up.dart';
import 'media.dart';

// What the components' tests share (plan theme-components): the bundled icons read from the
// repository, a look per bundled preset and an app with the look's scope.

/// The bundled icon forms and logos, read from `assets/themes/`.
final IconLibrary testIcons = iconLibraryOf({
  for (final name in ['kids', 'teens', 'little', 'grown', 'common'])
    '$name.json': File('assets/themes/icons/$name.json').readAsStringSync(),
}, logos: File('assets/themes/logos.json').readAsStringSync());

/// The four bundled presets, in build order.
const testPresets = ['kids', 'teens', 'little', 'grown'];

/// The look of the bundled preset [preset].
KritzelLook testLook(
  String preset, {
  GraphiteVariant variant = GraphiteVariant.shaded,
  DrawIn drawIn = DrawIn.finished,
  IconLibrary? icons,
}) =>
    KritzelLook.of(testCatalog, testCatalog.presetOrDefault(PresetId(preset)),
        icons: icons ?? testIcons, variant: variant, drawIn: drawIn);

/// [child] on the look's ground, which fills the view, in an app with the look's theme and
/// scope: at the top in the middle at its own size, or with [fill] as large as the view. With
/// [scale] the components are drawn at that scale whatever the view's size (a board of
/// tablet-sized components). Without [tooth] the ground is its plain colour (a golden board:
/// the tooth's grain is the painter's own goldens' matter and makes a picture heavy).
Widget lookTestApp(
  MediaResources media, {
  String preset = 'kids',
  KritzelLook? look,
  required Widget child,
  double textScale = 1,
  Locale locale = const Locale('en'),
  double? scale,
  bool disableAnimations = false,
  bool lessMotion = false,
  bool fill = false,
  bool tooth = true,
}) {
  final shown = look ?? testLook(preset);
  final placed =
      fill ? child : Align(alignment: Alignment.topCenter, child: child);
  Widget body = SizedBox.expand(
      child: tooth
          ? PaperGround(child: placed)
          : Material(color: Color(shown.preset.ground), child: placed));
  if (scale != null) body = ComponentScale(scale: scale, child: body);
  return PictureCacheScope(
    resources: media,
    lessMotion: lessMotion,
    child: LookScope(
      look: shown,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: shown.material,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations),
          child: app!,
        ),
        home: Scaffold(body: SafeArea(child: body)),
      ),
    ),
  );
}

/// The made-up figure (`tool/themes_gallery/made_up.dart`) as an image, made outside the fake
/// clock.
Future<ui.Image> madeUpCutOut(WidgetTester tester,
        {int width = 120, int height = 160}) async =>
    (await tester
        .runAsync(() => madeUpFigureImage(width: width, height: height)))!;
