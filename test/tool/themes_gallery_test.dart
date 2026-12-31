// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../tool/themes_gallery/bench_page.dart';
import '../../tool/themes_gallery/bench_stats.dart';
import '../../tool/themes_gallery/board.dart';
import '../../tool/themes_gallery/gallery_pages.dart';
import '../../tool/themes_gallery/sample_icons.dart';
import '../../tool/themes_gallery_main.dart';
import '../../tool/themes_gallery/component_demos.dart';
import '../support/golden.dart';
import '../support/look.dart';
import '../support/media.dart';

/// Plan media-painter, T5: the developer gallery and the bench's numbers.
void main() {
  group('the bench\'s numbers', () {
    test('percentiles, the largest and the frames over a frame or two', () {
      final row =
          benchStats(look: 'kids', visit: 'first', seconds: 4.04, frames: [
        for (var i = 1; i <= 100; i++) (build: i / 10, raster: 2.0),
        (build: 20.0, raster: 3.0),
        (build: 1.0, raster: 40.0),
      ]);
      expect(row['frames'], 102);
      expect(row['seconds'], 4.0);
      expect(row['build_p50'], 5.1);
      expect(row['build_p90'], 9.1);
      expect(row['build_max'], 20.0);
      expect(row['raster_p50'], 2.0);
      expect(row['raster_max'], 40.0);
      expect(row['over_16_build'], 1);
      expect(row['over_16_raster'], 1);
      expect(row['over_16'], 2);
      expect(row['over_33'], 1);
    });

    test('no frames give zeros, not an error', () {
      final row =
          benchStats(look: 'kids', visit: 'later', seconds: 0, frames: []);
      expect(row['frames'], 0);
      expect(row['build_p90'], 0.0);
      expect(benchMisses(row), isEmpty);
    });

    test('the limits of Decision 5', () {
      Map<String, Object> row(double build, double raster, int slow) =>
          benchStats(look: 'kids', visit: 'first', seconds: 1, frames: [
            for (var i = 0; i < 200 - slow; i++) (build: build, raster: raster),
            for (var i = 0; i < slow; i++) (build: 20.0, raster: raster),
          ]);
      expect(benchMisses(row(4, 5, 2)), isEmpty);
      expect(benchMisses(row(9, 5, 0)), ['build p90 9.0 ms over 8.0 ms']);
      expect(benchMisses(row(4, 9, 0)), ['raster p90 9.0 ms over 8 ms']);
      expect(benchMisses(row(4, 5, 3)), ['3 of 200 frames over 16.7 ms']);
      // an emulator: only the UI thread, 16 ms where only debug builds run
      expect(benchMisses(row(12, 30, 3), buildLimit: 16, rasterJudged: false),
          isEmpty);
      expect(benchMisses(row(17, 5, 0), buildLimit: 16, rasterJudged: false),
          hasLength(1));
    });
  });

  test('the sample icons are well-formed for every preset', () {
    expect(sampleIcons.keys, ['little', 'kids', 'teens', 'grown']);
    for (final set in sampleIcons.entries) {
      expect(set.value.keys, containsAll([...sampleIconNames, 'logo']));
      for (final icon in set.value.entries) {
        final reading = readIconPath(icon.value, logo: icon.key == 'logo');
        expect(reading.problems, isEmpty, reason: '${set.key}/${icon.key}');
        expect(reading.drawable.parts, isNotEmpty);
      }
    }
    expect(galleryLooks(testCatalog).map((l) => l.id),
        ['little', 'kids', 'teens', 'grown-line', 'grown-shaded']);
  });

  /// Scrolls the gallery's list until the tile [key] is built and fully on the screen.
  Future<void> show(WidgetTester tester, Key key, double delta) async {
    await tester.scrollUntilVisible(find.byKey(key), delta,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byKey(key));
  }

  Future<void> untilDrawn(WidgetTester tester) async {
    for (var i = 0;
        i < 800 && SchedulerBinding.instance.transientCallbackCount > 0;
        i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  for (final size in goldenSizes.entries) {
    testWidgets('the home-like board fits a ${size.key} in every look',
        (tester) async {
      final media = await loadTestMedia(tester);
      setGoldenView(tester, size.value);
      for (final look in galleryLooks(testCatalog)) {
        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(mediaTestApp(media,
              textScale: scale,
              child: HomeBoard(
                  key: ValueKey('${look.id} $scale'),
                  look: look,
                  drawIn: DrawIn.finished)));
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: '${look.id} at $scale');
        }
      }
      // drawn in on a first visit: nothing takes longer than the logo's 5 s
      final look = galleryLooks(testCatalog)[1];
      await tester.pumpWidget(mediaTestApp(media,
          child: HomeBoard(
              key: const ValueKey('first'), look: look, drawIn: DrawIn.first)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
      var seconds = 0.2;
      while (
          SchedulerBinding.instance.transientCallbackCount > 0 && seconds < 8) {
        await tester.pump(const Duration(milliseconds: 16));
        seconds += 0.016;
      }
      expect(seconds, lessThanOrEqualTo(5.1));
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [
    goldenSizes['phone portrait']!,
    goldenSizes['tablet landscape']!
  ]) {
    testWidgets('the gallery opens its pages at ${size.width.round()} wide',
        (tester) async {
      final media = await loadTestMedia(tester);
      setGoldenView(tester, size);
      await tester.pumpWidget(GalleryApp(
          source: _Source(testCatalog), resources: media, icons: testIcons));
      await tester.pumpAndSettle();
      expect(find.text('Look gallery'), findsOneWidget);
      for (final look in galleryLooks(testCatalog)) {
        await tester.tap(find.byKey(ValueKey('medium-${look.id}')));
        await tester.pumpAndSettle();
        expect(find.byType(MediumPage), findsOneWidget);
        expect(tester.takeException(), isNull, reason: look.id);
        // draw it in at the later pace, then again
        await tester.tap(find.text('Later'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0),
            reason: look.id);
        await untilDrawn(tester);
        await tester.tap(find.byKey(const ValueKey('again')));
        await tester.pump(const Duration(milliseconds: 100));
        await untilDrawn(tester);
        expect(tester.takeException(), isNull, reason: look.id);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await show(tester, const ValueKey('writing'), 200);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('writing')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(WritingPage), findsOneWidget);
      expect(find.bySemanticsLabel('Geschichte erstellen'), findsOneWidget);
      await untilDrawn(tester);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      // "less motion": a page is simply there
      await show(tester, const ValueKey('less-motion'), 200);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('less-motion')));
      await tester.pumpAndSettle();
      await show(tester, const ValueKey('board-kids'), -200);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('board-kids')));
      await tester.pumpAndSettle();
      expect(find.byType(HomeBoard), findsOneWidget);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });
  }

  // A page may hold something that never rests (a running step): a second of frames.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // plan motion-and-sound: the themes' screen changes can be seen in the gallery
  testWidgets('the screen change page changes screens in every preset',
      (tester) async {
    final media = await loadTestMedia(tester);
    await tester.runAsync(loadThemeFonts);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(GalleryApp(
        source: _Source(testCatalog), resources: media, icons: testIcons));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('components')));
    await settle(tester);
    final entry = find.byKey(const ValueKey('component-screen-change'));
    await tester.scrollUntilVisible(entry, 200,
        scrollable: find.byType(Scrollable).first);
    // Whole on screen: the entry may only peek in at the list's lower edge.
    await tester.ensureVisible(entry);
    await settle(tester);
    await tester.tap(entry);
    await settle(tester);
    for (final preset in testPresets) {
      await tester.tap(find.byKey(ValueKey('preset-$preset')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('demoChangeOpen')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // in the middle of the change both screens are there
      expect(find.byKey(const ValueKey('demoChangeBack')), findsOneWidget);
      await tester.pump(ScreenChanges.longest);
      await settle(tester);
      expect(find.byKey(const ValueKey('demoChangeOpen')), findsNothing,
          reason: preset);
      await tester.tap(find.byKey(const ValueKey('demoChangeBack')));
      await tester.pump();
      await tester.pump(ScreenChanges.longest);
      await settle(tester);
      expect(find.byKey(const ValueKey('demoChangeOpen')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: preset);
    }
  });

  // plan theme-components, T6: a page per component with the look's switches
  for (final size in [
    goldenSizes['phone portrait']!,
    goldenSizes['tablet landscape']!
  ]) {
    testWidgets(
        'every component has its page, in every preset and at text scale 2.0, '
        'at ${size.width.round()} wide', (tester) async {
      final media = await loadTestMedia(tester);
      await tester.runAsync(loadThemeFonts);
      setGoldenView(tester, size);
      await tester.pumpWidget(GalleryApp(
          source: _Source(testCatalog), resources: media, icons: testIcons));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('components')));
      await settle(tester);
      final ids = [
        for (final demo in componentDemos(null)) demo.id,
        'captions',
      ];
      for (final id in ids) {
        final entry = find.byKey(ValueKey('component-$id'));
        await tester.scrollUntilVisible(entry, 200,
            scrollable: find.byType(Scrollable).first);
        await tester.tap(entry);
        await settle(tester);
        for (final preset in testPresets) {
          await tester.tap(find.byKey(ValueKey('preset-$preset')));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$id in $preset');
        }
        await tester.tap(find.byKey(const ValueKey('text-2.0')));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$id at text scale 2.0');
        await tester.tap(find.byKey(const ValueKey('text-1.0')));
        await settle(tester);
        await tester.pageBack();
        await settle(tester);
      }
      // every id has a drawing: the list says so
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('undrawn-icons')), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.textContaining(' 0 without any drawing'), findsOneWidget);
    });
  }

  testWidgets('a component page draws its component in, first and later',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(GalleryApp(
        source: _Source(testCatalog), resources: media, icons: testIcons));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('components')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('component-button')));
    await settle(tester);
    for (final pace in ['first', 'later']) {
      await tester.tap(find.byKey(ValueKey('pace-$pace')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0),
          reason: pace);
      // a button can be tapped while it draws in
      await tester.tap(find.byKey(const ValueKey('demoPrimary')));
      var seconds = 0.0;
      while (
          SchedulerBinding.instance.transientCallbackCount > 0 && seconds < 8) {
        await tester.pump(const Duration(milliseconds: 16));
        seconds += 0.016;
      }
      expect(seconds, lessThanOrEqualTo(5.1), reason: pace);
      expect(tester.takeException(), isNull, reason: pace);
    }
  });

  testWidgets('the bench runs every look three times and reports each case',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    final lines = <String>[];
    await runZoned(() async {
      await tester.pumpWidget(GalleryApp(
          bench: true,
          source: _Source(testCatalog),
          resources: media,
          icons: testIcons));
      for (var i = 0;
          i < 4000 && lines.where((l) => l.contains('done')).isEmpty;
          i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    },
        zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) => lines.add(line)));
    expect(find.byType(BenchPage), findsOneWidget);
    final cases = lines.where((l) => l.startsWith('[look-bench] {')).toList();
    expect(cases, hasLength(15));
    expect(cases.first, contains('"look":"little"'));
    expect(cases.first, contains('"visit":"first"'));
    expect(cases.last, contains('"look":"grown-shaded"'));
    expect(lines.last, startsWith('[look-bench] done {'));
    expect(find.textContaining('frame times'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Source implements LookSource {
  _Source(this.catalog);

  final LookCatalog catalog;

  @override
  Future<LookCatalog> load() async => catalog;
}
