// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show SoundUse, soundFocusProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../effects/stage_geometry_test.dart' show screens;
import 'theater_fakes.dart';

class NoImages implements TheaterImages {
  const NoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;
}

const fox = RoleId('fox');
const hedgehog = RoleId('hedgehog');

ValidScript shortShow({StoryStyle style = StoryStyle.paper}) {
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
        transition: const Cut(),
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
      EffectsLook? effectsLook}) async {
    tester.view.physicalSize = size;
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
        child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => TheaterScreen(
                  script: shortShow(style: style),
                  language: 'en-US',
                  images: const NoImages(),
                  voice: voice,
                  cueStyle: cueStyle,
                  effectsLook: effectsLook,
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

  /// Opens the theater and pumps game frames past the opening curtain (2 s).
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

  testWidgets('hands out one probe once the stage has loaded', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen))),
        isNotNull);
    expect(probes, hasLength(1));
    final probe = probes.single;
    // The opening curtain runs on the stage the probe observes.
    expect(probe.sceneIndex, 0);
    expect(probe.activity, StageActivity.curtain);

    var paused = false;
    probe
        .pauseWhen((p) =>
            p.activity == StageActivity.curtain && p.activityProgress >= 0.5)
        .then((_) => paused = true);
    for (var i = 0; i < 60 && !paused; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(paused, isTrue);
    expect(probe.curtainClosed, greaterThan(0.9));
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

    // The effects look (plan script-author, Decision 14): the story's style unless the stage
    // setting says paper or crayon; the story itself is not changed.
    for (final (story, stored, given, shown) in [
      (StoryStyle.crayon, null, null, StoryStyle.crayon),
      (StoryStyle.paper, 'crayon', null, StoryStyle.crayon),
      (StoryStyle.crayon, 'paper', null, StoryStyle.paper),
      (StoryStyle.crayon, 'paper', EffectsLook.automatic, StoryStyle.crayon),
    ]) {
      testWidgets(
          'a ${story.name} story with the look ${given?.name ?? stored ?? 'unset'} '
          'plays its effects in ${shown.name}', (tester) async {
        SharedPreferences.setMockInitialValues(
            {if (stored != null) 'theater.effectsLook': stored});
        await pumpHome(tester, style: story, effectsLook: given);
        await openTheater(tester);
        expect(probes.single.effectsStyle, shown);
        final screen = tester.widget<TheaterScreen>(find.byType(TheaterScreen));
        expect(screen.script.script.style, story);
      });
    }
  });
}

/// The cue style a stage-settings test expects.
var anyStyle = SpeakerCueStyle.glow;
