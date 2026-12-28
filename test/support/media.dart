// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/themes/media/data/bundled_pen_fonts.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

// What the painter's tests share (plan media-painter): the look's definitions and the pen
// fonts read from the repository, the paper's tooth built once per test run, and a widget
// tree with a [PictureCacheScope].

/// The bundled catalog, read from `assets/themes/`.
final LookCatalog testCatalog = lookCatalogOf({
  for (final name in ['themes.json', 'media.json', 'presets.json'])
    name: File('assets/themes/$name').readAsStringSync(),
});

/// The bundled pen fonts with the extra glyphs, read from `assets/themes/strokes/`.
final ({PenFonts fonts, List<String> problems}) testPenFonts = penFontsOf({
  for (final id in ['hsans', 'tech', 'osmo', 'relief'])
    '$id.json': File('assets/themes/strokes/$id.json').readAsStringSync(),
}, extraGlyphs: File('assets/themes/strokes/extra.json').readAsStringSync());

MediaResources? _resources;

/// The painter's resources, built once per test run (the tooth's images are decoded outside
/// the fake clock).
Future<MediaResources> loadTestMedia(WidgetTester tester) async {
  if (_resources != null) return _resources!;
  final tooth =
      await tester.runAsync(() => PaperTooth.build(inBackground: false));
  return _resources = MediaResources(
      tooth: tooth!,
      fonts: testPenFonts.fonts,
      problems: testPenFonts.problems);
}

/// The style of the bundled preset [preset] in its medium (or [medium]).
DrawStyle testStyle(String preset,
    {String? medium, int seed = 7, List<int>? palette, int? looseLine}) {
  final p = testCatalog.presetOrDefault(PresetId(preset));
  return DrawStyle.of(p, testCatalog.medium(medium ?? p.medium)!,
      seed: seed, palette: palette, looseLine: looseLine);
}

/// [child] on [ground] under a [PictureCacheScope] with the test resources.
Widget mediaTestApp(
  MediaResources resources, {
  required Widget child,
  Color ground = const Color(0xFFFBF8EF),
  bool lessMotion = false,
  bool disableAnimations = false,
  double textScale = 1,
  SlowDeviceRule? slowDevices,
  int? budgetBytes,
}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQueryData.fromView(View.of(context)).copyWith(
              disableAnimations: disableAnimations,
              textScaler: TextScaler.linear(textScale)),
          child: PictureCacheScope(
            resources: resources,
            lessMotion: lessMotion,
            slowDevices: slowDevices,
            budgetBytes: budgetBytes ?? PictureCache.defaultBudgetBytes,
            child:
                RepaintBoundary(child: ColoredBox(color: ground, child: child)),
          ),
        ),
      ),
    );
