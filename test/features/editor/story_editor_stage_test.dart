// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/rendering/domain/flat_images.dart';
import 'package:kritzel_theater/features/drawings/rendering/presentation/rendering_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_providers.dart';
import 'package:kritzel_theater/features/editor/editor.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/theater/stage/presentation/placeholder_sprite.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show AudienceLimits;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_usage.dart';
import '../../support/finding.dart';
import '../../support/real_io.dart';
import '../../support/sync_cutter.dart';
import '../audio/recordings/recording_fakes.dart';
import '../stories/writing/staging_test.dart' show answerOf;
import '../stories/writing/writing_fixtures.dart'
    show meadowBrief, meadowRequest;
import '../theater/stage/theater_screen_test.dart' show NoImages;
import 'editor_fakes.dart';
import '../../support/look_app.dart';

/// A 1×1 transparent PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

final _jpeg =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(16, 0)]);

class _SameRemover implements ActorRemover {
  @override
  Future<Uint8List> removeActors(
          Uint8List drawingJpeg, List<ActorCutout> actors) async =>
      drawingJpeg;
}

class _FakeRenderer implements BackdropRenderer {
  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) async => _jpeg;
}

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

const fox = RoleId('fox');

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DriftDrawingLibrary library;
  late DriftStageSetLibrary stageSets;
  late FakeStoryLibrary stories;
  late Map<String, Figure> figures;

  setUp(() {
    root = Directory.systemTemp.createTempSync('editor_stage_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async => (width: 300, height: 200, thumbnail: _png),
    );
    stageSets = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/stories'));
    stories = FakeStoryLibrary()
      ..storiesById[const StoryId('s1')] = editableStory();
  });

  tearDown(() async {
    await stageSets.close();
    await library.close();
    root.deleteSync(recursive: true);
  });

  StoryScript stored() =>
      switch (stories.storiesById[const StoryId('s1')]!.content) {
        ScriptedStory(:final script) => script,
      };

  FigureDraft draft(String name) => FigureDraft(
        spritePng: _png,
        maskPng: _png,
        box: PixelBox(x: 10, y: 10, width: 40, height: 80),
        defaultRole: DefaultRole.actor,
        name: name,
      );

  Future<void> fill(WidgetTester tester) async {
    await tester.runAsync(() async {
      final first = await library.addDrawing(_jpeg);
      final second = await library.addDrawing(_jpeg);
      figures = {
        for (final f in [
          ...await library.saveFigures(first.id, [draft('Cub')]),
          ...await library.saveFigures(second.id, [draft('Wolf')]),
        ])
          f.name!: f
      };
    });
  }

  Future<void> settle(WidgetTester tester) =>
      settleRealIo(tester, quietRounds: 4);

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        storyLibraryProvider.overrideWithValue(stories),
        ...recordingOverrides(FakeRecordingLibrary()),
        recordingUsageProvider.overrideWithValue(FakeUsage({})),
        ...storyStageOverrides(FakeStage()),
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        actorRemoverProvider.overrideWithValue(_SameRemover()),
        backdropRendererProvider.overrideWithValue(_FakeRenderer()),
        figureCutterProvider.overrideWithValue(SyncCutter()),
        theaterImagesProvider.overrideWithValue(const NoImages()),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: StoryEditorScreen(story: StoryId('s1')),
      )),
    ));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value).first);
    await tester.pumpAndSettle();
    await tester.tap(key(value).first);
    await settle(tester);
  }

  TheaterGame game(WidgetTester tester) => tester
      .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
      .game!;

  Placement foxIn(StoryScript script, int scene) =>
      script.scenes[scene].onStage.singleWhere((p) => p.role == fox);

  Future<void> pinch(
      WidgetTester tester, Offset center, double from, double to) async {
    final a = await tester.startGesture(center - Offset(from, 0), pointer: 7);
    final b = await tester.startGesture(center + Offset(from, 0), pointer: 8);
    await tester.pump();
    for (var i = 1; i <= 4; i++) {
      final d = from + (to - from) * i / 4;
      await a.moveTo(center - Offset(d, 0));
      await b.moveTo(center + Offset(d, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    testWidgets(
        'on a $label: the stage view drags and pinches a role, saves it, undo '
        'restores', (tester) async {
      await pump(tester, size);
      await tap(tester, 'editorScene-1');
      await tap(tester, 'editorShowStage');
      expect(key('editorStage'), findsOneWidget);
      expect(key('editorChooseRole'), findsOneWidget);
      final stage = tester.getRect(key('sceneStartView'));
      expect(stage.width / stage.height, closeTo(16 / 9, 0.01));
      // The stage is on screen whole; the tools scroll into view.
      final screen = Offset.zero & size;
      expect(screen.contains(stage.bottomRight - const Offset(1, 1)), isTrue);
      await tester.ensureVisible(key('editorSwapBackdrop'));
      await tester.pumpAndSettle();
      expect(
          screen.contains(tester.getCenter(key('editorSwapBackdrop'))), isTrue);

      await tester.dragFrom(tester.getCenter(key('sceneStartRole-fox')),
          Offset(-stage.width / 4, 0));
      await tester.pumpAndSettle();
      expect(key('editorSwapFigure'), findsOneWidget,
          reason: 'dragging chose the fox');
      await pinch(tester, tester.getCenter(key('sceneStartRole-fox')), 20, 40);
      await tap(tester, 'editorSave');

      final saved = foxIn(stored(), 1);
      expect(saved.at.x, closeTo(0.25, 0.003));
      expect(saved.at.y, 0.9);
      expect(saved.scale, closeTo(2, 0.05));
      expect(foxIn(stored(), 0).at.x, 0.5, reason: 'scene 1 is unchanged');
      expect(game(tester).figures[fox]!.sizeFactor, closeTo(saved.scale, 1e-6));

      // The "saved" note lies at the top edge for a moment; then the heading is free again.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, 'editorUndo');
      expect(game(tester).figures[fox]!.sizeFactor, 1);
      await tap(tester, 'editorUndo');
      expect(game(tester).figures[fox]!.position.x, closeTo(800, 1e-3));
      expect(actionEnabled(tester, 'editorUndo'), isFalse);
      await tap(tester, 'editorRedo');
      expect(game(tester).figures[fox]!.position.x, closeTo(400, 6));
    });
  }

  for (final (size, label) in [sizes[0], sizes[3]]) {
    testWidgets(
        'on a $label: swaps the figure for the story and for one scene, and '
        'the background', (tester) async {
      await fill(tester);
      final set = (await tester.runAsync(() => stageSets.save(StageSet(
            id: const StageSetId('garden'),
            title: 'Garden',
            screens: [StageScreen(base: const PaperScreenBase())],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ))))!;
      await pump(tester, size);
      await tap(tester, 'editorShowStage');
      await tap(tester, 'editorRole-fox');

      // The whole story: the wolf (second drawing) plays the fox.
      await tap(tester, 'editorSwapFigure');
      await tap(tester, 'editorSwapWhole');
      expect(key('editorFigureChooser'), findsOneWidget);
      final wolf = figures['Wolf']!, cub = figures['Cub']!;
      // The chooser's bar narrows the pictures to those with a fitting figure (plan
      // library-filter-sort).
      await searchFor(tester, 'wolf', settle: settle);
      expect(key('editorFigureDrawing-${wolf.drawing.value}'), findsOneWidget);
      expect(key('editorFigureDrawing-${cub.drawing.value}'), findsNothing);
      await searchFor(tester, 'giraffe', settle: settle);
      expect(key('nothingFound'), findsOneWidget);
      await tap(tester, 'nothingFoundClear');
      expect(key('editorFigureDrawing-${cub.drawing.value}'), findsOneWidget);
      await tap(tester, 'editorFigureDrawing-${wolf.drawing.value}');
      await tap(tester, 'chooserFigure-${wolf.id.value}');
      expect(key('editorFigureChooser'), findsNothing);
      FigureRef shown() => game(tester)
          .figures[fox]!
          .descendants()
          .whereType<PlaceholderSprite>()
          .single
          .figure;
      expect(shown(), FigureRef(wolf.id.value));

      // This scene only: the cub; then the story's figure again.
      await tap(tester, 'editorSwapFigure');
      await tap(tester, 'editorSwapScene');
      // It opens on the figure playing now: the wolf's drawing, the wolf marked.
      expect(key('chooserFigure-${wolf.id.value}'), findsOneWidget);
      await tap(tester, 'editorFigureDrawing-${cub.drawing.value}');
      await tap(tester, 'chooserFigure-${cub.id.value}');
      expect(shown(), FigureRef(cub.id.value));
      expect(key('editorSceneFigureBack'), findsOneWidget);

      // The background: the garden's scene.
      await tap(tester, 'editorSwapBackdrop');
      expect(key('screenChoicePaper'), findsOneWidget);
      // The chooser's bar searches the stage sets.
      final choice = 'screenChoice-garden-${set.screens.single.id.value}';
      await searchFor(tester, 'castle', settle: settle);
      expect(key(choice), findsNothing);
      expect(key('screenChoicePaper'), findsOneWidget,
          reason: 'the plain paper is no stage set: it stays');
      await searchFor(tester, 'gard', settle: settle);
      expect(key(choice), findsOneWidget);
      await tap(tester, 'screenChoice-garden-${set.screens.single.id.value}');
      // The stage shows paper until the screen is resolved (real I/O, no spinner): wait for it.
      await pumpUntilRealIo(
          tester, () => game(tester).views.single.backdrop is ImageBackdrop,
          what: 'the chosen screen resolved on stage');
      expect(game(tester).views.single.backdrop, isA<ImageBackdrop>(),
          reason: 'the screen as resolved');

      await tap(tester, 'editorSave');
      final script = stored();
      expect(script.cast.single.figure, FigureRef(wolf.id.value));
      expect(foxIn(script, 0).figure, FigureRef(cub.id.value));
      expect(foxIn(script, 1).figure, isNull);
      expect((script.scenes[0].backdrop as ScreenBackdrop).screen,
          ScreenRef('garden/${set.screens.single.id.value}'));

      await tap(tester, 'editorSceneFigureBack');
      expect(shown(), FigureRef(wolf.id.value));
      await tap(tester, 'editorSwapBackdrop');
      await tap(tester, 'screenChoicePaper');
      expect(game(tester).views.single.backdrop, isA<CanvasBackdrop>());
    });
  }

  for (final (size, label) in sizes) {
    testWidgets(
        'on a $label: a story from the family\'s own lines on a picture with '
        'a drawn moon shows its night (owner, 2026-12-31)', (tester) async {
      // The recorded answer, its first scene without a look: nobody set its time.
      final answer = answerOf('write_staged');
      ((answer['scenes']! as List).first as Map<String, Object?>)
          .remove('look');
      final request = meadowRequest(
          brief: meadowBrief(
              prompt: null, ownLines: const ['Hoppel sucht seinen Ball.']),
          lights: {
            screenRefOf(const StageSetId('set1'), const ScreenId('a')): [
              LightTags('moon'),
            ],
          });
      final (:script, mapped: _) = mapWrittenStory(readStory(answer), request);
      stories.storiesById[const StoryId('s1')] =
          editableStory().withContent(ScriptedStory(script));
      await pump(tester, size);
      await tap(tester, 'editorShowStage');
      expect(tester.widget<SceneStartView>(key('editorStage')).scene.look.time,
          LookIds.night);
      expect(game(tester).stageLook.night, isTrue);
    });
  }

  for (final (size, label) in sizes) {
    testWidgets(
        'on a $label: the stage view shows the scene with its look and the '
        'story\'s look and mood', (tester) async {
      final script = switch (editableStory().content) {
        ScriptedStory(:final script) => script,
      };
      final night = SceneLook(time: LookIds.night, weather: LookId('rainy'));
      const story = StoryLook(season: LookId('winter'));
      stories.storiesById[const StoryId('s1')] =
          editableStory().withContent(ScriptedStory(StoryScript(
        cast: script.cast,
        mood: StoryMood.spookyButKind,
        style: StoryStyle.crayon,
        look: story,
        scenes: [
          script.scenes[0],
          Scene(
            id: script.scenes[1].id,
            transition: script.scenes[1].transition,
            look: night,
            onStage: script.scenes[1].onStage,
            timeline: script.scenes[1].timeline,
          ),
        ],
      )));
      await pump(tester, size);
      await tap(tester, 'editorScene-1');
      await tap(tester, 'editorShowStage');
      final view = tester.widget<SceneStartView>(key('editorStage'));
      expect(view.scene.look, night);
      expect(view.scene.onStage, script.scenes[1].onStage);
      expect(view.look, story);
      expect(view.mood, StoryMood.spookyButKind);
      expect(view.style, StoryStyle.crayon);
      // The stage plays it (the bundled definitions).
      expect(game(tester).stageLook.night, isTrue);
    });
  }

  for (final (size, label) in sizes) {
    testWidgets(
        'on a $label: the stage view plays within the story\'s audience '
        '(review G1)', (tester) async {
      // A kids' story (the default): as written, as in the show (plan story-audiences).
      await pump(tester, size);
      await tap(tester, 'editorScene-1');
      await tap(tester, 'editorShowStage');
      expect(tester.widget<SceneStartView>(key('editorStage')).audience,
          StoryAudience.child);
      expect(game(tester).looks.limits, same(AudienceLimits.asWritten));

      // A story for the little ones: gentle.
      stories.storiesById[const StoryId('s1')] =
          editableStory().copyWith(audience: StoryAudience.little);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, size);
      await tap(tester, 'editorScene-1');
      await tap(tester, 'editorShowStage');
      expect(tester.widget<SceneStartView>(key('editorStage')).audience,
          StoryAudience.little);
      expect(game(tester).looks.limits, same(AudienceLimits.youngChildren));

      // A teen story: as written.
      stories.storiesById[const StoryId('s1')] =
          editableStory().copyWith(audience: StoryAudience.teen);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, size);
      await tap(tester, 'editorScene-1');
      await tap(tester, 'editorShowStage');
      expect(tester.widget<SceneStartView>(key('editorStage')).audience,
          StoryAudience.teen);
      expect(game(tester).looks.limits, same(AudienceLimits.asWritten));
    });
  }

  testWidgets('a role that enters later can only be swapped for the story',
      (tester) async {
    stories.storiesById[const StoryId('s1')] =
        editableStory().withContent(ScriptedStory(StoryScript(
            cast: [
          ...switch (editableStory().content) {
            ScriptedStory(:final script) => script.cast,
          },
          const CastMember(
              id: RoleId('owl'), name: 'Owl', figure: FigureRef('o')),
        ],
            scenes: switch (editableStory().content) {
              ScriptedStory(:final script) => script.scenes,
            })));
    await fill(tester);
    await pump(tester, const Size(820, 1180));
    await tap(tester, 'editorShowStage');
    await tap(tester, 'editorRole-owl');
    expect(key('editorRoleEntersLater'), findsOneWidget);
    expect(find.textContaining('Owl'), findsWidgets);
    await tap(tester, 'editorSwapFigure');
    // No question where: straight to the chooser.
    expect(key('editorSwapWhole'), findsNothing);
    expect(key('editorFigureChooser'), findsOneWidget);
    await tap(tester, 'editorFigureClose');
    expect(key('editorFigureChooser'), findsNothing);
  });

  testWidgets('the figure chooser says when there are no figures',
      (tester) async {
    await pump(tester, const Size(390, 844));
    await tap(tester, 'editorShowStage');
    await tap(tester, 'editorRole-fox');
    await tap(tester, 'editorSwapFigure');
    await tap(tester, 'editorSwapWhole');
    expect(key('editorNoFigures'), findsOneWidget);
    // Leaving the chooser changes nothing.
    await tap(tester, 'editorFigureClose');
    expect(actionEnabled(tester, 'editorUndo'), isFalse);
  });

  setUp(() {
    // The voices aren't used: the stage view never speaks.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'), (_) async => null);
  });
}
