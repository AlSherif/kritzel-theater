// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_text.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart'
    show CreateStoryScreen, OneTapScreen;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'fixtures/test_photos.dart';
import 'fixtures/photo_scan_answers.dart';
import 'support/own_ai_account.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/start_app.dart';
import 'support/pipeline_answers.dart';

/// "One picture, one tap" on a device (plan one-tap-story) with the real OpenCV, the cut-out
/// model the build carries and a fake AI (no key, no request leaves the device): the scan
/// answers with the default model's recorded answer for the test photo, the writer with a
/// recorded story that casts the first figure under the name the prompt gives. (a) home →
/// "Create a story" → "One picture, one tap" → the prompt "Der Hund heißt Bello" → a made-up test photo
/// → the review shows a story with "Bello" → it plays; the Stories, Figures and Stage sets tabs
/// list what was made; the actors' parts and mouths were asked for after the cut, one request
/// for the picture (plan mouths), and stored. (b) "Stop" while the story is written keeps the
/// figures and the stage set and keeps the story that still arrives as a draft. (c) A failed
/// scan still cuts on the device, a failed parts request leaves the figures without parts, and
/// the story is written. (d) A photo whose paper isn't found shows the crop step. (e) home →
/// "Play a story" → the Stories tab → a story's play button plays it; the Stories tab's "Create
/// a story" opens the same chooser, which marks the way used last time, after a restart too.
/// The main walk sees the playbill while the story is written (plan playbill): the title and
/// the first line, then the review.
/// Screenshots `one-tap-<locale>`, `one-tap-playbill-<locale>`, `one-tap-progress-en`,
/// `one-tap-review-<locale>` and
/// `create-story-chooser-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits for the background work (OpenCV, the model, database, files) to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 60)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(find.byType(CircularProgressIndicator, skipOffstage: false))
          ? 0
          : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 120)}) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(limit), reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
  }

  Future<void> tapKey(WidgetTester tester, String key,
      {bool settled = true}) async {
    final finder = find.byKey(ValueKey(key));
    // The photo buttons sit below the prompt, the language and the library switch: on a short
    // screen the list hasn't built them yet.
    if ((key == 'oneTapPickPhotos' || key == 'oneTapTakePhoto') &&
        !shows(finder)) {
      final list = find.descendant(
          of: find.byType(OneTapScreen), matching: find.byType(Scrollable));
      if (shows(list)) {
        await tester.scrollUntilVisible(finder, 200, scrollable: list.first);
      }
    }
    await waitFor(tester, finder);
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.hitTestable().first);
    if (settled) {
      await settle(tester);
    } else {
      await tester.pump();
    }
  }

  /// Closes the theater without waiting for its game loop to settle (it never does).
  Future<void> closeTheater(WidgetTester tester) async {
    await waitFor(tester, find.byKey(const ValueKey('close')));
    await tester.tap(find.byKey(const ValueKey('close')));
    await settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);
  }

  late Directory root;
  late DriftDrawingLibrary library;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary stories;
  late _Gateway gateway;
  late _Source source;

  Future<void> start(WidgetTester tester, Locale locale,
      {bool fresh = true}) async {
    if (fresh) {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      // The parent's consent, as given before.
      SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
      root = await Directory.systemTemp.createTemp('one_tap_test');
      addTearDown(() => root.delete(recursive: true));
      library = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);
      db = StoriesDatabase(NativeDatabase.memory());
      stageSets = DriftStageSetLibrary(
          db, () async => Directory('${root.path}/stories'));
      addTearDown(stageSets.close);
      stories = DriftStoryLibrary(db, closeDatabase: false);
      addTearDown(stories.close);
      gateway = _Gateway();
      source = _Source();
      await binding.convertFlutterSurfaceToImage();
    }
    await pumpKritzelApp(tester, key: UniqueKey(), overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
      aiGatewayProvider.overrideWithValue(gateway),
      photoSourceProvider.overrideWithValue(source),
      // An AI account is connected (the key itself is never read here).
      aiAccountConnectedProvider.overrideWith((ref) async => true),
    ]);
    await tester.pumpAndSettle();
  }

  /// Home → "Create a story" → "One picture, one tap".
  Future<void> openOneTap(WidgetTester tester) async {
    await tapKey(tester, 'homeCreateStory');
    await tapKey(tester, 'createFromPicture');
    await waitFor(tester, find.byType(OneTapScreen));
  }

  /// The dog photo, its paper's corners confirmed when the app doesn't find them.
  Future<void> pickDog(WidgetTester tester, {bool settled = true}) async {
    source.next = [testPhotos['dog-on-a-rug-sideways']!];
    await tapKey(tester, 'oneTapPickPhotos', settled: false);
    final clock = Stopwatch()..start();
    while (clock.elapsed < const Duration(seconds: 60)) {
      if (shows(find.byKey(const ValueKey('cropCornerEditor')))) {
        await tapKey(tester, 'scanSave', settled: false);
        break;
      }
      if (shows(find.byKey(const ValueKey('oneTapProgress')))) break;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    if (settled) await settle(tester);
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'one picture, one tap: the prompt names the dog, the review shows the '
        'story, it plays, the library lists it (${locale.languageCode})',
        (tester) async {
      final l10n = lookupAppLocalizations(locale);
      await start(tester, locale);
      await openOneTap(tester);
      expect(find.text(l10n.createFromPicture), findsWidgets);
      await typeInto(tester, find.byKey(const ValueKey('oneTapPrompt')),
          'Der Hund heißt Bello');
      await tapKey(tester, 'oneTapLanguage-de');
      await binding.takeScreenshot('one-tap-${locale.languageCode}');
      // The playbill (plan playbill): the play is written, its staging is held until the
      // test has seen the title and the first line (states, not a moment of an animation).
      gateway.holdStage = Completer<void>();
      await pickDog(tester, settled: false);
      Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
      await waitFor(tester, line('title'), limit: const Duration(seconds: 240));
      expect(
          tester.widget<PlaybillLine>(line('title')).text, 'Bello im Garten');
      await waitFor(tester, line('firstLine'));
      expect(tester.widget<PlaybillLine>(line('firstLine')).text,
          'Es war einmal Bello.');
      expect(find.text(l10n.makerWriting), findsOneWidget);
      // "Stop" is on the playbill, free to take a tap.
      expect(find.byKey(const ValueKey('oneTapStop')).hitTestable(),
          findsOneWidget);
      // Taken twice: on Android the first capture after a row of frames is the frame kept
      // since the capture before it; the second is the screen as it is now.
      await binding.takeScreenshot('one-tap-playbill-${locale.languageCode}');
      await tester.pump(const Duration(milliseconds: 200));
      await binding.takeScreenshot('one-tap-playbill-${locale.languageCode}');
      gateway.holdStage!.complete();
      gateway.holdStage = null;
      await waitFor(tester, find.byKey(const ValueKey('storyReview')),
          limit: const Duration(seconds: 240));
      await settle(tester);
      expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
      await binding.takeScreenshot('one-tap-review-${locale.languageCode}');

      // The prompt reached the scan as its hint and the writer as the wish.
      expect(gateway.scans, 1);
      expect(gateway.scanTexts.single, contains('Der Hund heißt Bello'));
      expect(gateway.writes, 1);
      expect(find.textContaining('Bello'), findsWidgets);
      final story = (await stories.stories()).single;
      expect(story.isDraft, isTrue);
      expect(story.marks,
          containsAll([SystemMark.draft, StoryMarks.madeFromPicture]));
      expect(await stageSets.stageSets(), hasLength(1));
      expect(await library.figures(), isNotEmpty);

      // Plan mouths: the actors' parts and mouths were asked for after the cut, in one
      // request for the picture, and stored.
      expect(gateway.parts, 1);
      expect(gateway.partsActors, greaterThan(0));
      final mouths = [
        for (final f in await library.figures())
          (await library.figureMetadata(f.id))?.description?.mouth
      ].nonNulls;
      expect(mouths, hasLength(gateway.partsActors));

      // The draft plays as it is.
      await tapKey(tester, 'reviewPlay', settled: false);
      await waitFor(tester, find.byType(TheaterScreen));
      await closeTheater(tester);

      // Back home; the library lists the story, the figures and the stage set.
      await tester.tap(find.byType(BackButton).first);
      await settle(tester);
      await tapKey(tester, 'library');
      await tapKey(tester, 'libraryTab-stories');
      expect(find.byKey(ValueKey('story-${story.id.value}')), findsOneWidget);
      await tapKey(tester, 'libraryTab-figures');
      final figures = await library.figures();
      expect(find.byKey(ValueKey('figure-${figures.first.id.value}')),
          findsOneWidget);
      await tapKey(tester, 'libraryTab-stageSets');
      final set = (await stageSets.stageSets()).single;
      expect(find.byKey(ValueKey('stageSet-${set.id.value}')), findsOneWidget);
    });
  }

  testWidgets(
      'stop while writing keeps the figures and the stage set; the story '
      'that still arrives is a draft', (tester) async {
    await start(tester, const Locale('en'));
    gateway.holdWrites = Completer<void>();
    await openOneTap(tester);
    await pickDog(tester, settled: false);
    final clock = Stopwatch()..start();
    while (gateway.writes == 0) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 240)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    await binding.takeScreenshot('one-tap-progress-en');
    // The writing row's spinner never settles: tap without pumpAndSettle.
    await tester.tap(find.byKey(const ValueKey('oneTapStop')));
    await tester.pump();
    await waitFor(tester, find.byKey(const ValueKey('oneTapStopped')));
    expect(await stageSets.stageSets(), hasLength(1));
    expect(await library.figures(), isNotEmpty);
    expect(await stories.stories(), isEmpty);
    gateway.holdWrites!.complete();
    final late = Stopwatch()..start();
    while ((await stories.stories()).isEmpty) {
      expect(late.elapsed, lessThan(const Duration(seconds: 30)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    expect((await stories.stories()).single.isDraft, isTrue);
    await tapKey(tester, 'oneTapClose');
    expect(find.byType(OneTapScreen), findsNothing);
  });

  testWidgets('a failed scan still cuts on the device and writes the story',
      (tester) async {
    await start(tester, const Locale('en'));
    gateway
      ..failScans = true
      // Plan mouths: a failed parts request still ends in the review.
      ..failParts = true;
    await openOneTap(tester);
    await pickDog(tester);
    await waitFor(tester, find.byKey(const ValueKey('storyReview')),
        limit: const Duration(seconds: 240));
    expect(gateway.scans, 1);
    expect(gateway.writes, 1);
    expect(await library.figures(), isNotEmpty);
    final drawing = (await library.drawings()).single;
    expect(drawing.analysedAt, isNull);
    expect((await stories.stories()).single.isDraft, isTrue);
  });

  testWidgets('a photo whose paper isn\'t found shows the crop step',
      (tester) async {
    await start(tester, const Locale('en'));
    final blank = (await tester.runAsync(() => blankSheet(width: 800)))!;
    source.next = [blank.jpeg];
    await openOneTap(tester);
    await tapKey(tester, 'oneTapTakePhoto', settled: false);
    await waitFor(tester, find.byKey(const ValueKey('cropCornerEditor')));
    expect(find.byKey(const ValueKey('scanSave')), findsOneWidget);
    await tapKey(tester, 'scanSkip');
    expect(find.byKey(const ValueKey('oneTapChoosing')), findsOneWidget);
    expect(gateway.scans, 0);
    expect(await library.drawings(), isEmpty);
  });

  testWidgets(
      'play a story from the home; the Stories tab\'s "Create a story" opens '
      'the chooser, which remembers the way after a restart', (tester) async {
    await start(tester, const Locale('en'));
    await stories.save(Story(
      id: const StoryId('hello'),
      title: 'Hello',
      language: 'en',
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
      content: ScriptedStory(StoryScript(cast: const [], scenes: [
        Scene(id: 'one', timeline: const [
          SayStep(Narrator(), 'Once upon a time.'),
        ]),
      ])),
    ));
    await tapKey(tester, 'homePlayStory');
    expect(find.byType(StoriesTab), findsOneWidget);
    await tapKey(tester, 'playStoryButton-hello', settled: false);
    await waitFor(tester, find.byType(TheaterScreen));
    await closeTheater(tester);

    await tapKey(tester, 'storiesMakeStory');
    expect(find.byType(CreateStoryScreen), findsOneWidget);
    await binding.takeScreenshot('create-story-chooser-en');
    await tapKey(tester, 'createFromLibrary');
    expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);

    // After a restart the chooser marks the way used last time.
    await start(tester, const Locale('en'), fresh: false);
    await tapKey(tester, 'homeCreateStory');
    expect(
        find.byKey(const ValueKey('createFromLibrary-last')), findsOneWidget);
    expect(find.byKey(const ValueKey('createFromPicture-last')), findsNothing);
  });
}

/// The AI: a scan answers with the default model's recorded answer for the dog photo (or fails
/// with [failScans]); a drawing's parts request (the one-tap chain asks per drawing, plan
/// mouths) with a head and a mouth for every actor it lists (or fails with [failParts]); a story
/// casts the first figure, named after the prompt's "heißt …": first its play (the pipeline's
/// playwright, counted in [writes]), then its staging.
class _Gateway implements AiGateway {
  var scans = 0, writes = 0, parts = 0, partsActors = 0;
  var _name = 'the dog';
  var failParts = false;
  final scanTexts = <String>[];
  var failScans = false;
  Completer<void>? holdWrites;

  /// Holds the staging (the request after the play) until completed: the playbill shows.
  Completer<void>? holdStage;

  @override
  Future<CostEstimate?> estimate(AiRequest request) async =>
      const CostEstimate(minUsd: 0.001, maxUsd: 0.004);

  @override
  Future<AiResult> complete(AiRequest request) async {
    final text = request.parts.whereType<AiText>().map((t) => t.text).join();
    if (request.schemaName == 'drawing_parts') {
      parts++;
      if (failParts) throw const AiOffline();
      // One entry per listed actor ("1: box [x0, y0, x1, y1], …"), in the actor's box.
      final listed = RegExp(
              r'^(\d+): box \[([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+)\]',
              multiLine: true)
          .allMatches(text)
          .toList();
      partsActors += listed.length;
      List<double> inBox(Match m, double x0, double y0, double x1, double y1) {
        final b = [for (var i = 2; i <= 5; i++) double.parse(m.group(i)!)];
        return [
          b[0] + x0 * (b[2] - b[0]),
          b[1] + y0 * (b[3] - b[1]),
          b[0] + x1 * (b[2] - b[0]),
          b[1] + y1 * (b[3] - b[1]),
        ];
      }

      return AiResult(
          json: {
            'figures': [
              for (final m in listed)
                {
                  'figure': int.parse(m.group(1)!),
                  'parts': [
                    {
                      'label': 'head',
                      'summary': '',
                      'box': inBox(m, 0.2, 0.0, 0.8, 0.4),
                      'attach': inBox(m, 0.5, 0.4, 0.5, 0.4).sublist(0, 2),
                      'attachedTo': -1,
                      'link': 'joint',
                    },
                  ],
                  'mouth': inBox(m, 0.4, 0.25, 0.6, 0.32),
                },
            ],
          },
          model: 'fake/parts',
          usage: const AiUsage(
              inputTokens: 1500, outputTokens: 300, costUsd: 0.0005));
    }
    if (request.slot == AiModelSlot.vision) {
      scans++;
      scanTexts.add(text);
      if (failScans) throw const AiOffline();
      final recorded = photoScanAnswers['dog-on-a-rug-sideways']!;
      return AiResult(
          json: jsonDecode(recorded.raw) as Map<String, Object?>,
          model: recorded.model,
          usage: const AiUsage(
              inputTokens: 1500, outputTokens: 700, costUsd: 0.002));
    }
    final play = isPlayRequest(request);
    if (play) {
      writes++;
      final hold = holdWrites;
      if (hold != null) await hold.future;
      // The wish goes to the playwright only.
      _name = RegExp(r'heißt (\w+)').firstMatch(text)?.group(1) ?? 'the dog';
    }
    final name = _name;
    Map<String, Object?> step(String who, String line) => {
          'action': 'say',
          'who': who,
          'text': line,
          'x': 0,
          'y': 0,
          'side': 'none',
          'seconds': 0,
          'amount': 0,
          'parts': [],
        };
    final story = <String, Object?>{
      'title': '$name im Garten',
      'mood': 'cheerful',
      'look': 'crayon',
      'outline': [
        {'scene': 1, 'id': '', 'place': 'p1', 'summary': '$name spielt.'},
      ],
      'cast': [
        {'role': 'dog', 'name': name, 'figure': 'f1', 'voice': 'normal'},
      ],
      'scenes': [
        {
          'scene': 1,
          'id': '',
          'place': 'p1',
          'transition': 'fade',
          'journey': false,
          'start': [
            {
              'role': 'dog',
              'figure': 'f1',
              'x': 0.5,
              'y': 0.85,
              'size': 1,
              'looks': 'right',
            },
          ],
          'steps': [
            step('narrator', 'Es war einmal $name.'),
            step('dog', 'Wuff!'),
          ],
          'stageWish': '',
        },
      ],
    };
    if (play) return playAnswerOf(story);
    final stage = holdStage;
    if (stage != null) await stage.future;
    return AiResult(
      json: story,
      model: 'fake/story',
      usage:
          const AiUsage(inputTokens: 1000, outputTokens: 500, costUsd: 0.001),
    );
  }
}

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final List<int> bytes;

  @override
  Future<Uint8List> readBytes() async => Uint8List.fromList(bytes);

  @override
  Future<void> discard() async {}
}

/// Hands out the photos in [next], once.
class _Source implements PhotoSource {
  List<List<int>> next = [];

  @override
  Future<PickedPhoto?> takePhoto() async =>
      next.isEmpty ? null : _Photo(next.removeAt(0));

  @override
  Future<List<PickedPhoto>> pickPhotos(
      {int limit = maxPhotosPerSession}) async {
    final picked = [for (final p in next.take(limit)) _Photo(p)];
    next = [];
    return picked;
  }
}
