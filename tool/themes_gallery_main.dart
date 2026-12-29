// SPDX-License-Identifier: AGPL-3.0-or-later

// The developer gallery of the look (plans media-painter, T5, and theme-components, T6; debug and
// profile builds): a page per component with preset, text scale and pace switches, a page per medium (lines, fills, icons, paper, a written word; finished or drawing in), a
// writing page with the pace switch, and the frame-time bench. It lives outside lib/, so the app
// never imports it and no store build contains it; it adds no assets and shows no drawing: only
// the look's own icons and pictures painted by code (`tool/themes_gallery/made_up.dart`).
//
// It is built as the developer lab's flavour, beside the app (see tool/story_player_main.dart):
//
//   flutter run --flavor lab -t tool/themes_gallery_main.dart -d <device or simulator>
//
// The bench (`--dart-define=KRITZEL_LAB=look-bench`) draws a home-like board in each preset on
// a first visit and two later ones, measures every frame while it draws in and prints one line
// per case, `[look-bench] {…}` (frames, build and raster p50, p90 and max, frames over 16.7 and
// 33 ms), then `[look-bench] done {device}`. For real numbers run it in a profile build on a
// device (docs/evaluations/design-speed.md):
//
//   flutter run --profile --flavor lab -t tool/themes_gallery_main.dart \
//     --dart-define=KRITZEL_LAB=look-bench -d <device>
//
// The slow-device rule is on, as in the app: when it finds the device too slow, the later cases
// show finished pictures and the last line says `"slow_device_fallback":true`. Add
// `--dart-define=BENCH_FALLBACK=off` to measure every case all the same. Leave the device's
// animations on: with them off the painter shows everything finished (reduced motion).

import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/features/themes/components/data/bundled_icons.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'themes_gallery/bench_page.dart';
import 'themes_gallery/gallery_pages.dart';

/// `look-bench` runs the frame-time bench at once.
const _labDefine = String.fromEnvironment('KRITZEL_LAB');

/// `off` keeps the bench drawing in on a device the slow-device rule would give finished
/// pictures (to measure what the rule spares it).
const _fallbackDefine = String.fromEnvironment('BENCH_FALLBACK');

void main() {
  if (kReleaseMode) {
    throw StateError(
        'tool/themes_gallery_main.dart is for debug and profile runs only.');
  }
  runApp(const GalleryApp(bench: _labDefine == 'look-bench'));
}

class GalleryApp extends StatefulWidget {
  const GalleryApp(
      {super.key, this.bench = false, this.source, this.resources, this.icons});

  final bool bench;

  /// The definitions and the painter's resources (a test passes its own; the app's bundle
  /// otherwise).
  final LookSource? source;
  final MediaResources? resources;

  /// The icon forms and logos (a test passes its own; the app's bundle otherwise).
  final IconLibrary? icons;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late final Future<(LookCatalog, IconLibrary)> _catalog = () async {
    final catalog = await (widget.source ?? BundledLookSource()).load();
    return (catalog, widget.icons ?? await loadBundledIcons());
  }();
  bool _lessMotion = false;

  @override
  Widget build(BuildContext context) => PictureCacheScope(
        resources: widget.resources,
        lessMotion: _lessMotion,
        // a rule that never decides: every spell of drawing in is measured
        slowDevices:
            _fallbackDefine == 'off' ? SlowDeviceRule(screens: 1 << 30) : null,
        child: MaterialApp(
          title: 'Look gallery (developer)',
          debugShowCheckedModeBanner: false,
          home: FutureBuilder<(LookCatalog, IconLibrary)>(
            future: _catalog,
            builder: (context, snapshot) {
              final catalog = snapshot.data?.$1;
              if (catalog == null) {
                return const Scaffold(
                    body: Center(child: CircularProgressIndicator()));
              }
              if (widget.bench) return BenchPage(catalog: catalog);
              return GalleryHome(
                catalog: catalog,
                icons: snapshot.data?.$2,
                lessMotion: _lessMotion,
                onLessMotion: (v) => setState(() => _lessMotion = v),
              );
            },
          ),
        ),
      );
}
