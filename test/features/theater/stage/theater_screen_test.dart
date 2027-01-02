// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/game.dart';
import 'package:flutter/scheduler.dart' show FrameTiming;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show SoundUse, soundFocusProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show detailWindowFrames;
import 'package:kritzel_theater/features/theater/stage/data/stage_preferences.dart'
    show StagePreferences;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'theater_fakes.dart';
import 'theater_game_test.dart' show pngBytes;

class NoImages implements TheaterImages {
  const NoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

/// Images of a stage set screen's 16:9 flat image [flat] whose plate (its [picture]) is tall
/// (plan lighting-part).
class _FlatImages extends NoImages {
  const _FlatImages(this.bytes, this.box);

  final Uint8List bytes;
  final SpriteBox? box;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      drawing == flat ? bytes : null;

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async =>
      drawing == flat ? box : null;
}

const flat = DrawingRef('flat');

const fox = RoleId('fox');
const hedgehog = RoleId('hedgehog');

ValidScript shortShow(
    {StoryStyle style = StoryStyle.paper,
    SceneTransition second = const Cut()}) {
  final script = StoryScript(
    style: style,
    cast: const [
      CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
      CastMember(id: hedgehog, name: 'Hedgehog', figure: FigureRef('fig-hh')),
    ],
    scenes: [
      Scene(
        id: 'one',
        onStage: const [Placement(role: hedgehog, at: StagePoint(0.3, 0.85))],
        timeline: [
          const SayStep(Narrator(), 'Once upon a time.'),
          const EnterStep(fox, StagePoint(0.7, 0.85),
              from: StageDirection.right),
          const SayStep(RoleSpeaker(fox), 'Hello!'),
          TogetherStep(const [BounceStep(hedgehog), SpinStep(fox)]),
        ],
      ),
      Scene(
        id: 'two',
        transition: second,
        onStage: const [Placement(role: fox, at: StagePoint(0.5, 0.85))],
        timeline: const [ExitStep(fox), WaitStep(Duration(milliseconds: 300))],
      ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

void main() {
  late CallLog log;
  late FakeVoice voice;
  late List<MethodCall> platformCalls;
  late List<TheaterProbe> probes;

  setUp(() {
    log = CallLog();
    voice = FakeVoice(log);
    platformCalls = [];
    probes = [];
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpHome(WidgetTester tester,
      {Size size = const Size(844, 390),
      Locale locale = const Locale('en'),
      SpeakerCueStyle? cueStyle,
      StoryStyle style = StoryStyle.paper,
      SceneTransition second = const Cut(),
      bool reduceMotion = false,
      double textScale = 1,
      List<ShowEndAction> endActions = const []}) async {
    tester.view.physicalSize = size;
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: textScale == 1
              ? null
              : (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => TheaterScreen(
                      script: shortShow(style: style, second: second),
                      language: 'en-US',
                      images: const NoImages(),
                      voice: voice,
                      cueStyle: cueStyle,
                      endActions: endActions,
                      onProbe: probes.add,
                    ),
                  )),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        )));
  }

  /// Opens the theater and pumps game frames past the opening (1.1 s).
  Future<void> openTheater(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Pumps frames of the game clock until [finder] finds something (at most [limit]).
  Future<void> pumpUntil(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 60)}) async {
    var elapsed = Duration.zero;
    const frame = Duration(milliseconds: 50);
    while (finder.evaluate().isEmpty) {
      if (elapsed > limit) fail('not found within $limit: $finder');
      await tester.pump(frame);
      elapsed += frame;
    }
  }

  List<Object?> argsOf(String method) => [
        for (final call in platformCalls)
          if (call.method == method) call.arguments
      ];

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('on a $name the stage is a centered 16:9 box with letterbox',
        (tester) async {
      await pumpHome(tester, size: size);
      await openTheater(tester);
      final stage = tester.getRect(find.byKey(const ValueKey('stage')));
      expect(stage.width / stage.height, closeTo(16 / 9, 0.01));
      expect(stage.center.dx, closeTo(size.width / 2, 0.5));
      expect(stage.center.dy, closeTo(size.height / 2, 0.5));
      expect(
        (stage.width - size.width).abs() < 0.5 ||
            (stage.height - size.height).abs() < 0.5,
        isTrue,
      );
      // The letterbox is black, like the frame around the stage opening (lights-quick-wins).
      final scaffold = tester.widget<Scaffold>(find
          .ancestor(
              of: find.byKey(const ValueKey('stage')),
              matching: find.byType(Scaffold))
          .first);
      expect(scaffold.backgroundColor, const Color(0xFF000000));
      final close = tester.getRect(find.byKey(const ValueKey('close')));
      expect(close.width, greaterThanOrEqualTo(48));
      expect(close.height, greaterThanOrEqualTo(48));
      expect(close.left, lessThan(size.width / 4));
      expect(close.top, lessThan(size.height / 4));
      // Portrait (an iPad with multitasking keeps it): the band below suggests turning (U15).
      final turn = find.byKey(const ValueKey('turnDevice'));
      if (size.height > size.width) {
        expect(turn, findsOneWidget);
        expect(tester.getRect(turn).top, greaterThanOrEqualTo(stage.bottom));
        expect(tester.getRect(turn).bottom, lessThanOrEqualTo(size.height));
      } else {
        expect(turn, findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  /// The engine reports a window of measured frames, as it does on a device (and in a test on a
  /// machine busy enough for a show to last seconds).
  void reportFrames(WidgetTester tester) =>
      tester.binding.platformDispatcher.onReportTimings!([
        for (var i = 0; i < detailWindowFrames; i++)
          FrameTiming(
              vsyncStart: i * 16000,
              buildStart: i * 16000,
              buildFinish: i * 16000 + 1000,
              rasterStart: i * 16000 + 1000,
              rasterFinish: i * 16000 + 3000,
              rasterFinishWallTime: i * 16000 + 3000),
      ]);

  Future<int?> goodShowsKept() async => (await SharedPreferences.getInstance())
      .getInt(StagePreferences.detailGoodShowsKey);

  testWidgets('a measured show keeps its level at once: no timer stays behind',
      (tester) async {
    await pumpHome(tester);
    await openTheater(tester);
    reportFrames(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('replay')));
    // The test ends here, as the sample show's does: a pending timer fails it.
    await tester.pumpWidget(const SizedBox());
    expect(await goodShowsKept(), 1);
  });

  testWidgets('closing a measured show keeps its level too, without a timer',
      (tester) async {
    await pumpHome(tester);
    await openTheater(tester);
    reportFrames(tester);
    await tester.pumpWidget(const SizedBox());
    expect(await goodShowsKept(), isNotNull);
  });

  testWidgets('plays the show to the end, then offers a replay',
      (tester) async {
    await pumpHome(tester);
    await openTheater(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('replay')));
    expect(voice.lines.map((l) => l.text), ['Once upon a time.', 'Hello!']);
    expect(voice.lines.every((l) => l.language == 'en-US'), isTrue);
    expect(find.text('Play again'), findsOneWidget);
    expect(find.byKey(const ValueKey('caption')), findsNothing);

    // Replay starts again from scene 0.
    await tester.tap(find.byKey(const ValueKey('replay')));
    await tester.pump();
    expect(find.byKey(const ValueKey('replay')), findsNothing);
    await pumpUntil(tester, find.byKey(const ValueKey('replay')));
    expect(voice.lines, hasLength(4));
  });

  for (final MapEntry(key: name, value: size) in screens.entries) {
    for (final textScale in const [1.0, 2.0]) {
      final german = (textScale == 1.0) == (size.width > size.height);
      testWidgets(
          'at the end the ways on stand beside "Play again" on a $name '
          '(${german ? 'de' : 'en'}, text scale $textScale)', (tester) async {
        final pressed = <String>[];
        await pumpHome(tester,
            size: size,
            locale: Locale(german ? 'de' : 'en'),
            textScale: textScale,
            endActions: [
              ShowEndAction(
                  id: 'showEndEdit',
                  label: (l10n) => l10n.editStory,
                  icon: Icons.edit,
                  onPressed: (_) => pressed.add('edit')),
              ShowEndAction(
                  id: 'showEndMadeTogether',
                  label: (l10n) => l10n.madeTogether,
                  icon: Icons.account_tree_outlined,
                  onPressed: (_) => pressed.add('together')),
            ]);
        await openTheater(tester);
        // None while the show plays.
        expect(find.byKey(const ValueKey('showEndEdit')), findsNothing);
        await pumpUntil(tester, find.byKey(const ValueKey('replay')));
        expect(find.text(german ? 'Nochmal abspielen' : 'Play again'),
            findsOneWidget);
        expect(find.text(german ? 'Bearbeiten' : 'Edit'), findsOneWidget);
        expect(find.text(german ? 'Zusammen entstanden' : 'Made together'),
            findsOneWidget);
        final stage = tester.getRect(find.byKey(const ValueKey('stage')));
        for (final key in const ['showEndEdit', 'showEndMadeTogether']) {
          final button = find.byKey(ValueKey(key));
          // On a low stage at a large text size the ways on scroll.
          await tester.ensureVisible(button);
          await tester.pump();
          final rect = tester.getRect(button);
          expect(rect.shortestSide, greaterThanOrEqualTo(48), reason: key);
          // Held upright the black under the stage takes them, so the last picture stays
          // free; held sideways they stand over the covered stage.
          if (size.height > size.width) {
            expect(rect.top, greaterThanOrEqualTo(stage.bottom), reason: key);
            expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
          } else {
            expect(stage.contains(rect.center), isTrue, reason: key);
          }
          await tester.tap(button);
          await tester.pump();
        }
        expect(pressed, ['edit', 'together']);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a show without ways on ends with "Play again" alone',
      (tester) async {
    await pumpHome(tester);
    await openTheater(tester);
    await pumpUntil(tester, find.byKey(const ValueKey('replay')));
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('showEnd')),
            matching: find.byType(FilledButton)),
        findsOneWidget);
  });

  testWidgets('without a voice the captions are timed and the show still ends',
      (tester) async {
    voice = FakeVoice(log, failing: true);
    await pumpHome(tester);
    await openTheater(tester);
    expect(find.text('Once upon a time.', findRichText: true), findsOneWidget);
    await pumpUntil(tester, find.byKey(const ValueKey('replay')));
  });

  testWidgets('close stops the show and returns', (tester) async {
    voice = FakeVoice(log, manual: true);
    await pumpHome(tester);
    await openTheater(tester);
    expect(voice.lines, hasLength(1));
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    expect(find.byType(TheaterScreen), findsNothing);
    expect(find.text('open'), findsOneWidget);
    expect(voice.stops, greaterThan(0));
    expect(voice.lines, hasLength(1));
  });

  testWidgets(
      'the show holds the sound focus while the theater is open (plan '
      'screen-hints)', (tester) async {
    voice = FakeVoice(log, manual: true);
    await pumpHome(tester);
    final focus = ProviderScope.containerOf(tester.element(find.text('open')))
        .read(soundFocusProvider);
    final hint = focus.claim(SoundUse.hint);
    await openTheater(tester);
    expect(hint.held, isFalse, reason: 'a playing hint stops');
    expect(focus.holder?.use, SoundUse.show);
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    expect(focus.holder, isNull);
  });

  testWidgets('the close button is labelled in German', (tester) async {
    await pumpHome(tester, locale: const Locale('de'));
    await openTheater(tester);
    expect(find.byTooltip('Theater schließen'), findsOneWidget);
  });

  testWidgets('locks landscape and immersive mode while open, restores both',
      (tester) async {
    await pumpHome(tester);
    await openTheater(tester);
    expect(argsOf('SystemChrome.setPreferredOrientations'), [
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    ]);
    expect(argsOf('SystemChrome.setEnabledSystemUIMode'),
        ['SystemUiMode.immersiveSticky']);

    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    expect(argsOf('SystemChrome.setPreferredOrientations').last, isEmpty);
    // Manual mode with both bars goes out as the overlay list.
    expect(argsOf('SystemChrome.setEnabledSystemUIOverlays').last,
        ['SystemUiOverlay.top', 'SystemUiOverlay.bottom']);
  });

  testWidgets('close on the only route keeps the show running', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: shortShow(),
            language: 'en-US',
            images: const NoImages(),
            voice: voice,
          ),
        )));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pump();
    expect(find.byType(TheaterScreen), findsOneWidget);
    expect(voice.stops, 0);
    await pumpUntil(tester, find.byKey(const ValueKey('replay')));
  });

  testWidgets('disposing the screen cancels the show', (tester) async {
    voice = FakeVoice(log, manual: true);
    await pumpHome(tester);
    await openTheater(tester);
    await tester.pumpWidget(const SizedBox());
    expect(voice.stops, greaterThan(0));
  });

  testWidgets('the game is the stage of the show', (tester) async {
    await pumpHome(tester);
    await openTheater(tester);
    final game = tester
        .widgetList(find.byWidgetPredicate(
            (w) => w.runtimeType.toString().startsWith('GameWidget')))
        .map((w) => (w as dynamic).game)
        .single as TheaterGame;
    expect(game.figures.keys, contains(hedgehog));
  });

  /// Plays the show to its end, sampling the probe every 50 ms of the stage clock: the
  /// activity, its progress and the cover.
  Future<List<(StageActivity, double, double)>> watchShow(
      WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pump();
    final samples = <(StageActivity, double, double)>[];
    for (var i = 0; i < 1200; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (probes.isEmpty) continue;
      final probe = probes.single;
      samples.add(
          (probe.activity, probe.activityProgress, probe.transitionCovered));
      if (find.byKey(const ValueKey('replay')).evaluate().isNotEmpty) break;
    }
    expect(find.byKey(const ValueKey('replay')), findsOneWidget);
    return samples;
  }

  Iterable<double> coverWhile(
          List<(StageActivity, double, double)> samples, StageActivity a) =>
      [
        for (final (activity, _, cover) in samples)
          if (activity == a) cover
      ];

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets(
        'on a $name the show opens with a paper dissolve, changes scenes '
        'through the night and closes slowly', (tester) async {
      await pumpHome(tester, size: size, second: Change.between);
      final samples = await watchShow(tester);
      // The opening uncovers the first scene.
      final opening = coverWhile(samples, StageActivity.opening).toList();
      expect(opening, isNotEmpty);
      expect(opening.first, greaterThan(0.7));
      expect(opening.last, lessThan(0.3));
      // The change covers the stage (in the scene's night colour) and uncovers it.
      final change = coverWhile(samples, StageActivity.change).toList();
      expect(change.reduce((a, b) => a > b ? a : b), greaterThan(0.9));
      expect(change.last, lessThan(0.3));
      // The closing takes its slow pace (1.8 s) and stays covered.
      final closing = coverWhile(samples, StageActivity.closing).toList();
      expect(closing.length * 50, greaterThanOrEqualTo(1500));
      expect(probes.single.transitionCovered, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a $name reduced motion plays every change as a quick fade',
        (tester) async {
      await pumpHome(tester,
          size: size,
          reduceMotion: true,
          second: const Change(kind: ChangeKind.iris, pace: ChangePace.slow));
      final samples = await watchShow(tester);
      for (final activity in [
        StageActivity.opening,
        StageActivity.change,
        StageActivity.closing,
      ]) {
        final frames = coverWhile(samples, activity).length;
        expect(frames, inInclusiveRange(1, 13), reason: '$activity: 0.6 s');
      }
      expect(probes.single.transitionCovered, 1);
    });
  }

  testWidgets('hands out one probe once the stage has loaded', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen))),
        isNotNull);
    expect(probes, hasLength(1));
    final probe = probes.single;
    // The show's opening runs on the stage the probe observes.
    expect(probe.sceneIndex, 0);
    expect(probe.activity, StageActivity.opening);

    var paused = false;
    probe
        .pauseWhen((p) =>
            p.activity == StageActivity.opening && p.activityProgress >= 0.5)
        .then((_) => paused = true);
    for (var i = 0; i < 60 && !paused; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(paused, isTrue);
    // Half open: the cover is lifting.
    expect(probe.transitionCovered, inInclusiveRange(0.2, 0.55));
    final progress = probe.activityProgress;
    await tester.pump(const Duration(milliseconds: 200));
    expect(probe.activityProgress, progress);
    probe.resume();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(probe.activityProgress, greaterThan(progress));
    expect(probes, hasLength(1));
  });

  group('stage settings', () {
    /// Plays up to the fox's line (the narrator's line is spoken at once).
    Future<void> toFoxLine(WidgetTester tester) async {
      voice = FakeVoice(log, manual: true);
      await openTheater(tester);
      expect(probes.single.speakerCue, (role: null, style: anyStyle));
      voice.lines.single.done.complete();
      await pumpUntil(
          tester, find.textContaining('Hello!', findRichText: true));
    }

    testWidgets('the stored cue and caption styles are used', (tester) async {
      SharedPreferences.setMockInitialValues(
          {'theater.cue': 'spotlight', 'theater.caption': 'bubble'});
      anyStyle = SpeakerCueStyle.spotlight;
      await pumpHome(tester);
      await toFoxLine(tester);
      await tester.pump(const Duration(milliseconds: 50));
      expect(probes.single.speakerCue,
          (role: fox, style: SpeakerCueStyle.spotlight));
      expect(find.byKey(const ValueKey('speechBubble')), findsOneWidget);
      voice.lines.last.done.complete();
      await pumpUntil(tester, find.byKey(const ValueKey('replay')));
    });

    testWidgets(
        'the constructor overrides the cue; the caption defaults to the band',
        (tester) async {
      anyStyle = SpeakerCueStyle.hop;
      await pumpHome(tester, cueStyle: SpeakerCueStyle.hop);
      await toFoxLine(tester);
      await tester.pump(const Duration(milliseconds: 50));
      expect(probes.single.speakerCue, (role: fox, style: SpeakerCueStyle.hop));
      expect(find.byKey(const ValueKey('speechBubble')), findsNothing);
      voice.lines.last.done.complete();
      await pumpUntil(tester, find.byKey(const ValueKey('replay')));
    });

    testWidgets(
        'a story with the style crayon plays; its style and the retired '
        'setting change nothing (plan effect-looks)', (tester) async {
      SharedPreferences.setMockInitialValues({'theater.effectsLook': 'paper'});
      await pumpHome(tester, style: StoryStyle.crayon);
      await openTheater(tester);
      expect(probes.single.sceneIndex, 0);
      final screen = tester.widget<TheaterScreen>(find.byType(TheaterScreen));
      expect(screen.script.script.style, StoryStyle.crayon);
      expect(tester.takeException(), isNull);
    });
  });

  group('a stage set screen\'s plate is the stage opening (plan lighting-part)',
      () {
    // The plate lies from x 0.36 to 0.64 of the flat image, which fills the stage.
    const plate = SpriteBox(0.36, 0, 0.64, 1);
    const plateRect = Rect.fromLTRB(576, 0, 1024, 900);
    const stage = Rect.fromLTWH(0, 0, 1600, 900);

    ValidScript plateShow() {
      final script = StoryScript(
        cast: const [
          CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
        ],
        scenes: [
          Scene(
            id: 'kitchen',
            backdrop: const ImageBackdrop(flat),
            onStage: const [Placement(role: fox, at: StagePoint(0.05, 0.8))],
            timeline: const [
              WaitStep(Duration(seconds: 10)),
              WaitStep(Duration(seconds: 10)),
            ],
          ),
        ],
      );
      return switch (validateScript(script)) {
        ValidScript() && final valid => valid,
        InvalidScript(:final issues) => throw StateError('$issues'),
      };
    }

    /// Opens the theater on [images] and returns its stage once the fox stands on the decoded
    /// flat image.
    Future<TheaterGame> open(
        WidgetTester tester, Size size, TheaterImages images) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(ProviderScope(
          overrides: stageSoundOverrides(),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TheaterScreen(
                script: plateShow(),
                language: 'en-US',
                images: images,
                voice: voice),
          )));
      await tester.pump();
      final game = tester
          .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
          .game!;
      // Real images decode outside the fake clock.
      for (var i = 0;
          i < 200 &&
              (game.figures[fox] == null ||
                  game.views.isEmpty ||
                  game.views.single.drawingRect == null);
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 16));
      return game;
    }

    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets(
          'on a $name it is black beside the plate and the fox stands inside '
          'it with its whole width', (tester) async {
        final bytes = (await tester.runAsync(() => pngBytes(1600, 900)))!;
        final game = await open(tester, size, _FlatImages(bytes, plate));
        expect(game.openingMask.openings, const [plateRect]);
        expect(game.openingMask.masks, isTrue);
        final figure = game.figures[fox]!;
        expect(figure.stageBounds.left, greaterThanOrEqualTo(576 - 1e-6));
        expect(figure.stageBounds.right, lessThanOrEqualTo(1024 + 1e-6));
      });
    }

    testWidgets('the same flat image without a picture opens the whole stage',
        (tester) async {
      final bytes = (await tester.runAsync(() => pngBytes(1600, 900)))!;
      final game =
          await open(tester, const Size(844, 390), _FlatImages(bytes, null));
      expect(game.openingMask.openings, const [stage]);
      expect(game.openingMask.masks, isFalse);
    });
  });
}

/// The cue style a stage-settings test expects.
var anyStyle = SpeakerCueStyle.glow;
