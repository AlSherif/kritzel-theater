// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/app/editor_wiring.dart';
import 'package:kritzel_theater/app/usage_wiring.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';

/// Speaks a line only when the test lets it ([release]): the show holds at its first line, with
/// the roles at their start.
class _HeldVoice implements VoiceSource {
  final spoken = <String>[];
  final _gate = Completer<void>();

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    spoken.add(line.text);
    await _gate.future;
  }

  @override
  Future<void> stop() async => release();
}

const _fox = RoleId('fox');

/// Manual adjustment in the story editor (plan manual-adjustment): a stored story opens in the
/// editor from the Stories tab; on the first scene's stage the fox is dragged to the left and
/// pinched bigger, then the wolf (a figure of another drawing) plays it in the whole story; the
/// story is saved and played from that scene: the fox starts where and as big as set, played by
/// the wolf (a wide sprite). Undo restores each change on the stage; leaving without saving
/// keeps what was saved. Screenshot `editor-stage`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits (bounded by real time) for database and file work to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(find.byType(CircularProgressIndicator, skipOffstage: false))
          ? 0
          : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  /// Waits (bounded by real time) until [done], pumping frames (the theater never settles).
  Future<void> waitUntil(WidgetTester tester, bool Function() done,
      {required String reason}) async {
    final clock = Stopwatch()..start();
    while (!done()) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 60)),
          reason: reason);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await waitUntil(tester, () => shows(find.byKey(ValueKey(key))),
        reason: key);
    // The library tabs stay alive offscreen: the first match is the one on screen.
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  TheaterGame gameIn(WidgetTester tester, Finder scope) => tester
      .widget<GameWidget<TheaterGame>>(find.descendant(
          of: scope, matching: find.byType(GameWidget<TheaterGame>)))
      .game!;

  testWidgets(
      'drag, pinch and swap a figure on the stage, save, play it from the '
      'scene; undo restores', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final root = await Directory.systemTemp.createTemp('manual_adjustment');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final db = StoriesDatabase(NativeDatabase.memory());
    final stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    final stories = DriftStoryLibrary(db, closeDatabase: false);
    addTearDown(stories.close);

    late Figure fox, wolf;
    await tester.runAsync(() async {
      final sheets = await separateSheets(width: 1000, height: 714);
      final square = await renderPng(paintFox, const ui.Size(200, 200));
      final wide = await renderPng(paintFox, const ui.Size(400, 200));
      final first = await library.addDrawing(sheets[0].jpeg);
      final second = await library.addDrawing(sheets[1].jpeg);
      [fox] = await library.saveFigures(first.id, [
        FigureDraft(
            spritePng: square,
            maskPng: square,
            box: PixelBox(x: 50, y: 100, width: 200, height: 200),
            defaultRole: DefaultRole.actor,
            name: 'Fox'),
      ]);
      [wolf] = await library.saveFigures(second.id, [
        FigureDraft(
            spritePng: wide,
            maskPng: wide,
            box: PixelBox(x: 50, y: 100, width: 400, height: 200),
            defaultRole: DefaultRole.actor,
            name: 'Wolf'),
      ]);
      await stories.save(Story(
        id: const StoryId('fox'),
        title: 'Fox story',
        language: 'en',
        createdAt: DateTime.utc(2026, 12, 20),
        updatedAt: DateTime.utc(2026, 12, 20),
        content: ScriptedStory(StoryScript(
          cast: [
            CastMember(id: _fox, name: 'Fox', figure: FigureRef(fox.id.value))
          ],
          scenes: [
            Scene(
              id: 'one',
              onStage: const [Placement(role: _fox, at: StagePoint(0.5, 0.9))],
              timeline: [
                SayStep(const RoleSpeaker(_fox),
                    'Hello, I am the fox and this is my meadow.'),
                SayStep(const Narrator(),
                    'The fox liked to sit in the sun all day long.'),
              ],
            ),
          ],
        )),
      ));
    });
    late StoryScript stored;
    Future<void> readStored() async {
      final story =
          (await tester.runAsync(() => stories.story(const StoryId('fox'))))!;
      stored = switch (story.content) {
        ScriptedStory(:final script) => script,
      };
    }

    final voice = _HeldVoice();
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        storyLibraryProvider.overrideWithValue(stories),
        ...usageOverrides(),
        ...storyStageOverrides(TheaterStoryStage(voice: voice)),
        ...editorOverrides(),
      ],
      child: const KritzelTheaterApp(),
    ));
    await tester.pumpAndSettle();
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stories');
    await tapKey(tester, 'editStory-fox');

    // The stage of scene 1: the fox in the middle, at its size.
    await tapKey(tester, 'editorShowStage');
    final editorStage = find.byKey(const ValueKey('editorStage'));
    await waitUntil(
        tester, () => shows(find.byKey(const ValueKey('sceneStartRole-fox'))),
        reason: 'the stage shows the fox');
    final stage = tester.getRect(find.byKey(const ValueKey('sceneStartView')));
    TheaterGame editor() => gameIn(tester, editorStage);
    expect(editor().figures[_fox]!.position.x, closeTo(800, 1));

    // Drag it a quarter of the stage to the left, pinch it bigger.
    await tester.dragFrom(
        tester.getCenter(find.byKey(const ValueKey('sceneStartRole-fox'))),
        Offset(-stage.width / 4, 0));
    await settle(tester);
    final center =
        tester.getCenter(find.byKey(const ValueKey('sceneStartRole-fox')));
    final a =
        await tester.startGesture(center - const Offset(30, 0), pointer: 21);
    final b =
        await tester.startGesture(center + const Offset(30, 0), pointer: 22);
    await tester.pump();
    for (var i = 1; i <= 6; i++) {
      await a.moveTo(center - Offset(30.0 + 5 * i, 0));
      await b.moveTo(center + Offset(30.0 + 5 * i, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await settle(tester);
    final size = editor().figures[_fox]!.sizeFactor;
    expect(size, closeTo(2, 0.1));
    final x = editor().figures[_fox]!.position.x;
    expect(x / 1600, closeTo(0.25, 0.01));

    // The wolf plays the fox in the whole story.
    await tapKey(tester, 'editorSwapFigure');
    await tapKey(tester, 'editorSwapWhole');
    await tapKey(tester, 'editorFigureDrawing-${wolf.drawing.value}');
    await tapKey(tester, 'chooserFigure-${wolf.id.value}');
    double aspect(TheaterGame game) {
      final art = game.figures[_fox]!.artSize;
      return art.x / art.y;
    }

    await waitUntil(tester, () => aspect(editor()) > 1.5,
        reason: 'the wolf (a wide sprite) shows');
    await binding.takeScreenshot('editor-stage');
    await tapKey(tester, 'editorSave');
    await readStored();
    final saved = stored.scenes.single.onStage.single;
    expect(saved.at.x, closeTo(x / 1600, 0.002));
    expect(saved.scale, closeTo(size, 0.01));
    expect(stored.cast.single.figure, FigureRef(wolf.id.value));

    // Play from the scene: the fox starts there, that big, as the wolf.
    await tester.tap(find.byKey(const ValueKey('editorPlayFromScene')));
    await waitUntil(tester, () => voice.spoken.isNotEmpty,
        reason: 'the show reaches the first line');
    final show = gameIn(tester, find.byType(TheaterScreen));
    expect(show.figures[_fox]!.position.x, closeTo(saved.at.x * 1600, 0.5));
    expect(show.figures[_fox]!.position.y, closeTo(saved.at.y * 900, 0.5));
    expect(show.figures[_fox]!.sizeFactor, closeTo(saved.scale, 1e-6));
    expect(aspect(show), closeTo(2, 0.05));
    voice.release();
    await waitUntil(tester, () => shows(find.byKey(const ValueKey('close'))),
        reason: 'close');
    await tester.tap(find.byKey(const ValueKey('close')));
    await settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);

    // Undo restores, step by step: the fox again, its size, its place.
    await tapKey(tester, 'editorUndo');
    await waitUntil(tester, () => aspect(editor()) < 1.5,
        reason: 'the fox again');
    await tapKey(tester, 'editorUndo');
    expect(editor().figures[_fox]!.sizeFactor, 1);
    await tapKey(tester, 'editorUndo');
    expect(editor().figures[_fox]!.position.x, closeTo(800, 1));
    // Leaving without saving keeps what was saved.
    await tester.pageBack();
    await settle(tester);
    await tapKey(tester, 'editorLeaveDiscard');
    await readStored();
    expect(stored.cast.single.figure, FigureRef(wolf.id.value));
    expect(stored.scenes.single.onStage.single.scale, closeTo(size, 0.01));
    expect(tester.takeException(), isNull);
  });
}
