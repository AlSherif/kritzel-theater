// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../../tool/themes_gallery/sample_icons.dart';
import '../../../support/golden.dart';
import '../../../support/media.dart';

/// Plan media-painter, T4: the widget that shows one element, at phone and tablet sizes, both
/// ways round, at text scale 1.0 and 2.0; reduced motion; the cache; the slow-device fallback.
void main() {
  final kids = testCatalog.presetOrDefault(PresetId.kids);
  final iconStyle = testStyle('kids',
      palette: sampleIconPalettes['kids'], looseLine: sampleLooseLine);
  final play = readIconPath(sampleIcons['kids']!['play']!).drawable;
  final heading =
      DrawableText('Geschichte erstellen', penFont: kids.penFont, size: 40);

  /// A little screen: an icon, a heading and a paper strip, drawing in as [drawIn].
  Widget screen(DrawIn drawIn, {VoidCallback? onDone, Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 56,
                height: 56,
                child:
                    DrawnBox(drawable: play, style: iconStyle, drawIn: drawIn)),
            DrawnBox(
                drawable: heading,
                style: testStyle('kids'),
                drawIn: drawIn,
                showPenTip: true,
                onDone: onDone),
            const SizedBox(
                height: 64,
                child: DrawnBox(
                    drawable: DrawablePaper(),
                    style: _paperStyle,
                    drawIn: DrawIn.finished)),
          ],
        ),
      );

  Future<double> untilDrawn(WidgetTester tester) async {
    var t = 0.0;
    while (SchedulerBinding.instance.transientCallbackCount > 0 && t < 30) {
      await tester.pump(const Duration(milliseconds: 16));
      t += 0.016;
    }
    return t;
  }

  for (final size in goldenSizes.entries) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('${size.key}, text scale $scale: drawn in without overflow',
          (tester) async {
        final media = await loadTestMedia(tester);
        setGoldenView(tester, size.value);
        var done = 0;
        await tester.pumpWidget(mediaTestApp(media,
            textScale: scale,
            child: screen(DrawIn.first, onDone: () => done++)));
        await tester.pump(const Duration(milliseconds: 300));
        expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0),
            reason: 'still drawing after 0.3 s');
        expect(done, 0);
        final seconds = await untilDrawn(tester);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(seconds, lessThanOrEqualTo(5.0));
        expect(done, 1);
        // the heading took the height its strokes need and stays inside the screen
        final box = tester.getSize(find.byType(DrawnBox).at(1));
        expect(box.width, size.value.width - 32);
        expect(box.height, greaterThan(40 * scale * 0.6));
        expect(tester.getRect(find.byType(DrawnBox).at(1)).right,
            lessThanOrEqualTo(size.value.width));
        // the icon is not text: it keeps its size
        expect(tester.getSize(find.byType(DrawnBox).first), const Size(56, 56));
      });
    }
  }

  testWidgets('text scale 2.0 gives a written text more room, never less',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['tablet portrait']!);
    Future<double> heightAt(double scale) async {
      await tester.pumpWidget(mediaTestApp(media,
          textScale: scale, child: screen(DrawIn.finished)));
      return tester.getSize(find.byType(DrawnBox).at(1)).height;
    }

    final one = await heightAt(1), two = await heightAt(2);
    expect(two, greaterThan(one * 1.6));
    expect(
        writtenSize(heading, testStyle('kids'), media.fonts,
                width: 1024 - 32, textScale: 2)
            .height,
        two);
  });

  testWidgets('reduced motion shows the finished picture in the first frame',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    for (final (device, app) in [(true, false), (false, true)]) {
      var done = 0;
      late MediaHost host;
      await tester.pumpWidget(mediaTestApp(media,
          disableAnimations: device,
          lessMotion: app, child: Builder(builder: (context) {
        host = PictureCacheScope.of(context);
        return screen(DrawIn.first, onDone: () => done++);
      })));
      expect(SchedulerBinding.instance.transientCallbackCount, 0,
          reason: 'device: $device, app: $app');
      expect(host.cache.length, 3, reason: 'all three are finished and kept');
      await tester.pump();
      expect(done, 1);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('switching "less motion" on finishes what is being drawn',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(mediaTestApp(media, child: screen(DrawIn.first)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(
        mediaTestApp(media, lessMotion: true, child: screen(DrawIn.first)));
    await tester.pump();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });

  testWidgets('a finished picture comes from the cache the next time',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    late MediaHost host;
    Widget app(Key key) =>
        mediaTestApp(media, child: Builder(builder: (context) {
          host = PictureCacheScope.of(context);
          return screen(DrawIn.finished, key: key);
        }));
    await tester.pumpWidget(app(const ValueKey(1)));
    expect(host.cache.length, 3);
    final bytes = host.cache.bytes;
    expect(bytes, greaterThan(0));
    // shown again (new widgets, the same scope): nothing new is kept
    await tester.pumpWidget(app(const ValueKey(2)));
    expect(host.cache.length, 3);
    expect(host.cache.bytes, bytes);
    // drawn in again at the later pace: it draws, and ends in the same cache entries
    await tester
        .pumpWidget(mediaTestApp(media, child: Builder(builder: (context) {
      host = PictureCacheScope.of(context);
      return screen(DrawIn.later, key: const ValueKey(3));
    })));
    await tester.pump(const Duration(milliseconds: 50));
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    final seconds = await untilDrawn(tester);
    expect(seconds, lessThanOrEqualTo(2.5));
    expect(host.cache.length, 3);
  });

  testWidgets('the budget holds while a screen is shown', (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    late MediaHost host;
    await tester.pumpWidget(mediaTestApp(media, budgetBytes: 60000,
        child: Builder(builder: (context) {
      host = PictureCacheScope.of(context);
      return screen(DrawIn.finished);
    })));
    expect(tester.takeException(), isNull);
    expect(host.cache.bytes, lessThanOrEqualTo(60000));
    expect(host.cache.length, lessThan(3));
  });

  testWidgets('the strokes are hidden from the screen reader', (tester) async {
    final media = await loadTestMedia(tester);
    final handle = tester.ensureSemantics();
    setGoldenView(tester, goldenSizes['phone portrait']!);
    await tester.pumpWidget(mediaTestApp(media,
        child: Semantics(
            label: 'Geschichte erstellen',
            header: true,
            child: screen(DrawIn.finished))));
    expect(find.bySemanticsLabel('Geschichte erstellen'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(DrawnBox), matching: find.byType(Semantics)),
        findsNothing);
    handle.dispose();
  });

  testWidgets('a slow device is shown everything finished from then on',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    final rule = SlowDeviceRule(minFrames: 4);
    late MediaHost host;
    Widget app(int visit) => mediaTestApp(media, slowDevices: rule,
            child: Builder(builder: (context) {
          host = PictureCacheScope.of(context);
          return screen(DrawIn.first, key: ValueKey(visit));
        }));
    // two screens that stutter: every frame takes 48 ms
    for (final visit in [1, 2]) {
      await tester.pumpWidget(app(visit));
      var guard = 0;
      while (SchedulerBinding.instance.transientCallbackCount > 0 &&
          guard++ < 2000) {
        await tester.pump(const Duration(milliseconds: 48));
      }
      await tester.pumpWidget(const SizedBox());
    }
    expect(rule.decided, isTrue);
    expect(rule.finishedOnly, isTrue);
    // the third screen is simply there
    await tester.pumpWidget(app(3));
    expect(host.slowDevice, isTrue);
    expect(host.finishedOnly, isTrue);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });

  testWidgets(
      'a scope that goes away while a slow screen draws in tells nobody '
      'afterwards', (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    // decides at the first screen's end: here the end is the screen going away
    final rule = SlowDeviceRule(screens: 1, minFrames: 4);
    await tester.pumpWidget(
        mediaTestApp(media, slowDevices: rule, child: screen(DrawIn.first)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 48));
    }
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0),
        reason: 'still drawing in');
    expect(rule.decided, isFalse);
    // the whole tree goes, the scope with it (an app that closes, a test's end): the
    // elements end their drawing first, which finds the device slow, then the host goes
    await tester.pumpWidget(const SizedBox());
    expect(rule.finishedOnly, isTrue);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a stuttering screen still ends at the limit on the clock',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    var done = 0;
    await tester.pumpWidget(mediaTestApp(media,
        // never decides: the screen keeps drawing in
        slowDevices: SlowDeviceRule(screens: 1 << 30),
        child: screen(DrawIn.first, onDone: () => done++)));
    // frames of 200 ms draw 50 ms of strokes each: the heading would take four times its time
    var seconds = 0.0;
    while (
        SchedulerBinding.instance.transientCallbackCount > 0 && seconds < 30) {
      await tester.pump(const Duration(milliseconds: 200));
      seconds += 0.2;
    }
    await tester.pump();
    expect(seconds, lessThanOrEqualTo(5.4));
    expect(done, 1);
  });

  testWidgets('a fast device keeps drawing in', (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    final rule = SlowDeviceRule(minFrames: 4);
    for (final visit in [1, 2, 3]) {
      await tester.pumpWidget(mediaTestApp(media,
          slowDevices: rule,
          child: screen(DrawIn.first, key: ValueKey(visit))));
      await tester.pump(const Duration(milliseconds: 16));
      if (visit == 3) {
        expect(
            SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
      }
      await untilDrawn(tester);
      await tester.pumpWidget(const SizedBox());
    }
    expect(rule.decided, isTrue);
    expect(rule.finishedOnly, isFalse);
  });

  testWidgets('an element without any room is done at once', (tester) async {
    final media = await loadTestMedia(tester);
    var done = 0;
    await tester.pumpWidget(mediaTestApp(media,
        child: Align(
            child: SizedBox(
                width: 0,
                height: 40,
                child: DrawnBox(
                    drawable: play,
                    style: iconStyle,
                    drawIn: DrawIn.first,
                    onDone: () => done++)))));
    await tester.pump();
    expect(done, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a scope the widget says what is missing',
      (tester) async {
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: DrawnBox(
            drawable: play, style: iconStyle, drawIn: DrawIn.finished)));
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('before the resources are loaded an element is empty, then drawn',
      (tester) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, goldenSizes['phone portrait']!);
    final loading = Completer<MediaResources>();
    var done = 0;
    Widget app(MediaResources? resources) => Directionality(
        textDirection: TextDirection.ltr,
        child: PictureCacheScope(
            resources: resources,
            load: () => loading.future,
            child: Builder(builder: (context) {
              _host = PictureCacheScope.of(context);
              return screen(DrawIn.finished, onDone: () => done++);
            })));
    await tester.pumpWidget(app(null));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_host!.resources, isNull);
    expect(_host!.cache.length, 0);
    expect(done, 0);
    await tester.pumpWidget(app(media));
    await tester.pump();
    expect(_host!.cache.length, 3);
    expect(done, 1);
  });

  testWidgets('when the resources can\'t be loaded, an element is done, empty',
      (tester) async {
    setGoldenView(tester, goldenSizes['phone portrait']!);
    var done = 0;
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: PictureCacheScope(
            load: () async => throw StateError('no tooth'),
            child: Builder(builder: (context) {
              _host = PictureCacheScope.of(context);
              return screen(DrawIn.first, onDone: () => done++);
            }))));
    expect(done, 0);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_host!.loadFailed, isTrue);
    expect(_host!.resources, isNull);
    // no screen waits for ever for a heading that can't be drawn
    expect(done, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(done, 1);
  });
}

MediaHost? _host;

const _paperStyle = DrawStyle(
    medium: MediumDefinition(
        id: 'colouredPencil',
        names: {'en': 'Coloured pencil'},
        renderer: MediumRenderer.colouredPencil),
    palette: [0xFFD9432F],
    ink: 0xFF2B2433,
    seed: 3);
