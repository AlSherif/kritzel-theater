// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/show_pause.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'theater_fakes.dart';
import 'theater_screen_test.dart' show NoImages, shortShow;

/// The theater's pause (plan player-pause) at phone and tablet sizes, both ways round: the
/// pause mark opposite the close mark, the veil with the big "Go on", the keys, the app
/// leaving the foreground, the marks while held, no mark at the end.
void main() {
  late CallLog log;
  late FakeVoice voice;
  late List<TheaterProbe> probes;

  setUp(() {
    log = CallLog();
    voice = FakeVoice(log, manual: true);
    probes = [];
    SharedPreferences.setMockInitialValues({});
  });

  final pauseMark = find.byKey(const ValueKey('pause'));
  final goOn = find.byKey(const ValueKey('goOn'));
  final veil = find.byKey(const ValueKey('pausedVeil'));

  Future<void> openShow(WidgetTester tester,
      {Size size = const Size(844, 390),
      Locale locale = const Locale('en'),
      bool reduceMotion = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: shortShow(),
            language: 'en-US',
            images: const NoImages(),
            voice: voice,
            onProbe: probes.add,
          ),
        )));
    // Past the opening, to the first line (the manual voice holds it).
    for (var i = 0; i < 60 && voice.lines.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(voice.lines, isNotEmpty);
    // The stage tells the captions its facts for the line a frame later.
    await tester.pump(const Duration(milliseconds: 100));
  }

  double opacityOf(WidgetTester tester, Finder mark) => tester
      .widget<AnimatedOpacity>(
          find.ancestor(of: mark, matching: find.byType(AnimatedOpacity)).first)
      .opacity;

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('on a $name the pause mark holds the show; "Go on" goes on',
        (tester) async {
      await openShow(tester, size: size);
      final mark = tester.getRect(pauseMark);
      final close = tester.getRect(find.byKey(const ValueKey('close')));
      expect(mark.width, greaterThanOrEqualTo(56));
      expect(mark.height, greaterThanOrEqualTo(56));
      expect(mark.right, greaterThan(size.width * 3 / 4));
      expect(mark.top, lessThan(size.height / 4));
      expect((mark.center.dy - close.center.dy).abs(), lessThan(1));
      expect(veil, findsNothing);

      await tester.tap(pauseMark);
      await tester.pump();
      expect(probes.single.showPaused, isTrue);
      expect(voice.pauses, 1);
      expect(goOn, findsOneWidget);
      final stage = tester.getRect(find.byKey(const ValueKey('stage')));
      expect(tester.getCenter(goOn).dx, closeTo(stage.center.dx, 1));
      expect(tester.getCenter(goOn).dy, closeTo(stage.center.dy, 1));
      // A held show keeps its caption, its line and its marks.
      await tester.pump(const Duration(seconds: 10));
      expect(find.byKey(const ValueKey('caption')), findsOneWidget);
      expect(voice.lines, hasLength(1));
      expect(opacityOf(tester, pauseMark), 1);
      expect(opacityOf(tester, find.byKey(const ValueKey('close'))), 1);

      await tester.tap(goOn);
      await tester.pump();
      expect(probes.single.showPaused, isFalse);
      expect(voice.resumes, 1);
      expect(veil, findsNothing);
      // The marks fade again three seconds after the last touch.
      await tester.pump(const Duration(seconds: 4));
      expect(opacityOf(tester, pauseMark), 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the frame\'s mark goes on too, and a tap on the veil',
      (tester) async {
    await openShow(tester);
    await tester.tap(pauseMark);
    await tester.pump();
    await tester.tap(pauseMark);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
    await tester.tap(pauseMark);
    await tester.pump();
    // a tap on the stage away from the button
    final stage = tester.getRect(find.byKey(const ValueKey('stage')));
    await tester.tapAt(stage.topLeft + const Offset(120, 120));
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
    expect((voice.pauses, voice.resumes), (2, 2));
  });

  testWidgets('a tap on the playing stage does not hold the show',
      (tester) async {
    await openShow(tester);
    final stage = tester.getRect(find.byKey(const ValueKey('stage')));
    await tester.tapAt(stage.center);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
    expect(voice.pauses, 0);
  });

  testWidgets('the space bar holds the show and lets it go on', (tester) async {
    await openShow(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(probes.single.showPaused, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
  });

  testWidgets(
      'the media key toggles too; the space bar presses a focused control '
      'instead', (tester) async {
    await openShow(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
    await tester.pump();
    expect(probes.single.showPaused, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);

    // Tab to the first control (the close mark): space presses it, the show is not held.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;
    expect(focused?.debugLabel, isNot('pauseKeys'));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
  });

  testWidgets(
      'a passing inactive (the screen turning, a pulled-down shade) does not hold the show',
      (tester) async {
    await openShow(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
    expect(voice.pauses, 0);
  });

  testWidgets('leaving the app holds the show; it stays held on return',
      (tester) async {
    await openShow(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(probes.single.showPaused, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 2));
    expect(probes.single.showPaused, isTrue);
    expect(goOn, findsOneWidget);
    expect(voice.pauses, 1);
    await tester.tap(goOn);
    await tester.pump();
    expect(probes.single.showPaused, isFalse);
  });

  testWidgets('the end has no pause mark', (tester) async {
    await openShow(tester);
    final replay = find.byKey(const ValueKey('replay'));
    for (var i = 0; i < 1200 && replay.evaluate().isEmpty; i++) {
      for (final line in voice.lines) {
        if (!line.done.isCompleted) line.done.complete();
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(replay, findsOneWidget);
    expect(pauseMark, findsNothing);
  });

  for (final (locale, pause, goOnLabel) in const [
    (Locale('en'), 'Pause', 'Go on'),
    (Locale('de'), 'Pause', 'Weiter'),
  ]) {
    testWidgets('the mark and the button are labelled (${locale.languageCode})',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await openShow(tester, locale: locale);
      expect(find.byTooltip(pause), findsOneWidget);
      await tester.tap(pauseMark);
      await tester.pump();
      // the frame's mark (its tooltip, which a screen reader reads) and the big button
      expect(find.byTooltip(goOnLabel), findsOneWidget);
      expect(find.bySemanticsLabel(goOnLabel), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('reduce motion shows the veil without a fade', (tester) async {
    await openShow(tester, reduceMotion: true);
    await tester.tap(pauseMark);
    await tester.pump();
    final fade = tester.widget<AnimatedOpacity>(find.descendant(
        of: find.byType(PausedVeil), matching: find.byType(AnimatedOpacity)));
    expect(fade.duration, Duration.zero);
    expect(fade.opacity, 1);
  });
}
