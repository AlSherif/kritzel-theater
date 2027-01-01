// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show DescriptionSource, FigureDescription;
import 'package:kritzel_theater/features/drawings/rendering/domain/flat_images.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/rendering/presentation/rendering_providers.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show KritzelButton;
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
import '../../../support/real_io.dart';
import '../../../support/stage_sound.dart';
import '../../../support/look_app.dart';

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
  int calls = 0;

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    calls++;
    return drawingJpeg;
  }
}

class _FakeRenderer implements BackdropRenderer {
  int calls = 0;

  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) async {
    calls++;
    return _jpeg;
  }
}

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DriftDrawingLibrary library;
  late DriftStageSetLibrary stageSets;
  late _SameRemover remover;
  late _FakeRenderer renderer;
  late Drawing room;
  late Map<String, Figure> figures;

  setUp(() {
    root = Directory.systemTemp.createTempSync('try_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async => (width: 300, height: 200, thumbnail: _png),
    );
    stageSets = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/stories'));
    remover = _SameRemover();
    renderer = _FakeRenderer();
  });

  tearDown(() async {
    await stageSets.close();
    await library.close();
    root.deleteSync(recursive: true);
  });

  FigureDraft draft(DefaultRole role, String name) => FigureDraft(
        spritePng: _png,
        maskPng: _png,
        box: PixelBox(x: 10, y: 10, width: 40, height: 80),
        defaultRole: role,
        name: name,
      );

  Future<void> fill(WidgetTester tester) async {
    await tester.runAsync(() async {
      room = await library.addDrawing(_jpeg);
      final sheet = await library.addDrawing(_jpeg);
      figures = {
        for (final f in [
          ...await library.saveFigures(room.id, [
            draft(DefaultRole.actor, 'Mia'),
            draft(DefaultRole.movable, 'Ball'),
            draft(DefaultRole.fixed, 'Tree'),
          ]),
          ...await library.saveFigures(sheet.id, [
            draft(DefaultRole.actor, 'Fox'),
          ]),
        ])
          f.name!: f
      };
    });
  }

  /// Lets real I/O (database, files) finish while a spinner shows, then settles the UI.
  /// Loading the library takes many real-I/O rounds here.
  Future<void> settle(WidgetTester tester) =>
      settleRealIo(tester, quietRounds: 6);

  Future<void> pump(WidgetTester tester, Size size,
      {ShowChoice? choice}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        ...stageSoundOverrides(),
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        actorRemoverProvider.overrideWithValue(remover),
        backdropRendererProvider.overrideWithValue(renderer),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TryOnStageScreen(choice: choice),
      )),
    ));
    await settle(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  bool selected(WidgetTester tester, String key) => tester
      .widget<Semantics>(find
          .descendant(
              of: find.byKey(ValueKey(key)), matching: find.byType(Semantics))
          .first)
      .properties
      .selected!;

  for (final (size, label) in _sizes) {
    testWidgets(
        'nobody chosen on paper: "Play" is off and says why; unnamed figures '
        'are numbered; the heading says "Background" ($label, U15)',
        (tester) async {
      await tester.runAsync(() async {
        room = await library.addDrawing(_jpeg);
        figures = {
          for (final (i, f) in (await library.saveFigures(room.id, [
            draft(DefaultRole.actor, ''),
            draft(DefaultRole.actor, ''),
          ]))
              .indexed)
            'unnamed$i': f
        };
      });
      await pump(tester, size);
      expect(find.byKey(const ValueKey('hint-tryOnStage')), findsOneWidget);
      expect(find.text('Background'), findsOneWidget);
      expect(find.text('Backdrop'), findsNothing);
      KritzelButton play() =>
          tester.widget<KritzelButton>(find.byKey(const ValueKey('tryPlay')));
      expect(play().onPressed, isNull);
      expect(find.byKey(const ValueKey('tryPickSomeone')), findsOneWidget);
      expect(find.text('Figure 1'), findsOneWidget);
      expect(find.text('Figure 2'), findsOneWidget);
      await tapKey(tester, 'tryFigure-${figures['unnamed0']!.id.value}');
      expect(play().onPressed, isNotNull);
      expect(find.byKey(const ValueKey('tryPickSomeone')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in _sizes) {
    testWidgets(
        'paper, stage sets and whole drawings to play on; actors are offered '
        'first, any figure joins ($label)', (tester) async {
      await fill(tester);
      await pump(tester, size);
      expect(find.byKey(const ValueKey('tryBackdrop-paper')), findsOneWidget);
      // "Scene of the drawing" (the role-based original setup) is gone (plan default-roles).
      expect(find.byKey(ValueKey('tryBackdrop-setup-${room.id.value}')),
          findsNothing);
      await tapKey(tester, 'tryBackdrop-drawing-${room.id.value}');
      expect(remover.calls, 0, reason: 'no actor-free drawing is made');
      final mia = 'tryFigure-${figures['Mia']!.id.value}';
      final ball = 'tryFigure-${figures['Ball']!.id.value}';
      final fox = 'tryFigure-${figures['Fox']!.id.value}';
      final tree = 'tryFigure-${figures['Tree']!.id.value}';
      for (final key in [mia, ball, fox, tree]) {
        expect(selected(tester, key), isFalse, reason: key);
      }
      // Any figure can be cast (ADR-0011): default-role actors first, then the rest.
      final order = [mia, fox, ball, tree];
      final xs = [
        for (final key in order) tester.getTopLeft(find.byKey(ValueKey(key)))
      ];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i].dy > xs[i - 1].dy || xs[i].dx > xs[i - 1].dx, isTrue,
            reason: '${order[i]} comes after ${order[i - 1]}');
      }
      await tapKey(tester, ball);
      expect(selected(tester, ball), isTrue);
      expect(selected(tester, tree), isFalse);
      await tapKey(tester, fox);
      expect(selected(tester, fox), isTrue);
      await tapKey(tester, ball);
      expect(selected(tester, ball), isFalse);
      await tapKey(tester, tree);
      expect(selected(tester, tree), isTrue, reason: 'a background element');
      expect(tester.getSize(find.byKey(const ValueKey('tryPlay'))).height,
          greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });
  }

  PlacedFigure placed(String name, StageRole role, {bool? sounds}) =>
      PlacedFigure(
        figure: FigureRef(figures[name]!.id.value),
        x: 0.5,
        y: 0.8,
        role: role,
        makesSounds: sounds ?? role == StageRole.actor,
        name: name,
      );

  Future<StageSet> saveStageSet(WidgetTester tester, List<PlacedFigure> figures,
          {String id = 'set'}) async =>
      (await tester.runAsync(() => stageSets.save(StageSet(
            id: StageSetId(id),
            title: 'Garden',
            screens: [
              StageScreen(base: const PaperScreenBase(), figures: figures)
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ))))!;

  void mockTts(WidgetTester tester) {
    const tts = MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, null));
  }

  Future<StoryScript> playAndRead(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('tryPlay')));
    // Painting the flat image and opening the theater take real time; on a loaded CI runner
    // more than a fixed number of rounds (side PR #52's run 48859993042, issue #54).
    final clock = Stopwatch()..start();
    while (find.byType(TheaterScreen).evaluate().isEmpty &&
        clock.elapsed < const Duration(seconds: 20)) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(TheaterScreen), findsOneWidget,
        reason: 'the theater opens');
    return tester
        .widget<TheaterScreen>(find.byType(TheaterScreen))
        .script
        .script;
  }

  Future<void> closeTheater(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
  }

  testWidgets(
      'a stage set plays its flat image with its live figures in place; its '
      'figures are not offered again', (tester) async {
    mockTts(tester);
    await fill(tester);
    final set = await saveStageSet(tester, [
      placed('Tree', StageRole.fixed),
      placed('Mia', StageRole.actor),
      placed('Ball', StageRole.fixed, sounds: true),
    ]);
    await pump(tester, const Size(390, 844));
    Finder offered(String name) =>
        find.byKey(ValueKey('tryFigure-${figures[name]!.id.value}'));
    expect(offered('Mia'), findsOneWidget);
    await tapKey(tester, 'tryBackdrop-stageSet-${set.id.value}');
    expect(offered('Mia'), findsNothing);
    expect(offered('Tree'), findsNothing);
    expect(offered('Fox'), findsOneWidget);
    final mia = set.screens.single.figures[1];
    expect(selected(tester, 'tryStageFigure-${mia.id.value}'), isTrue);
    await tapKey(tester, 'tryFigure-${figures['Fox']!.id.value}');

    final script = await playAndRead(tester);
    expect(renderer.calls, 1, reason: 'the flat image is painted on first use');
    final backdrop = script.scenes.single.backdrop as ImageBackdrop;
    expect(backdrop.drawing.id, isNot(startsWith('preview-')));
    expect([for (final c in script.cast) c.name], ['Mia', 'Ball', 'Fox']);
    expect(script.scenes.single.onStage, hasLength(2));
    final ballRole = script.cast[1].id;
    final steps = [
      for (final step in script.scenes.single.timeline)
        if (step is TogetherStep) ...step.steps else step
    ];
    expect(
        steps.whereType<SayStep>().where((s) =>
            s.speaker is RoleSpeaker &&
            (s.speaker as RoleSpeaker).role == ballRole),
        hasLength(1));
    expect(steps.whereType<BounceStep>(), isEmpty);
    await closeTheater(tester);

    // Played again: the stored flat image is used.
    await tester.tap(find.byKey(const ValueKey('tryPlay')));
    await playAndRead(tester);
    expect(renderer.calls, 1);
    await closeTheater(tester);
  });

  for (final (size, label) in _sizes) {
    testWidgets(
        'a stage set with a drawn moon plays at night, one with a sun too by '
        'day ($label; owner, 2026-12-31)', (tester) async {
      mockTts(tester);
      await fill(tester);
      // Two sky bodies cut out of a drawing, with the scan's light words.
      await tester.runAsync(() async {
        final sky = await library.addDrawing(_jpeg);
        for (final f in await library.saveFigures(sky.id, [
          draft(DefaultRole.fixed, 'Moon'),
          draft(DefaultRole.fixed, 'Sun'),
        ])) {
          figures[f.name!] = f;
          await library.setFigureDescription(
              f.id,
              FigureDescription(
                  tags: TagSet({
                    TagCategory.lightsource: [f.name!.toLowerCase()],
                  }),
                  source: DescriptionSource.ai),
              byFamily: false);
        }
      });
      final moon = placed('Moon', StageRole.fixed);
      final mia = placed('Mia', StageRole.actor);
      final night = await saveStageSet(tester, [moon, mia], id: 'night');
      final both = await saveStageSet(
          tester, [moon, placed('Sun', StageRole.fixed), mia],
          id: 'both');
      await pump(tester, size);
      for (final (set, look) in [
        (night, SceneLook(time: LookIds.night)),
        (both, SceneLook.plain),
      ]) {
        await tapKey(tester, 'tryBackdrop-stageSet-${set.id.value}');
        final script = await playAndRead(tester);
        expect(script.scenes.single.look, look, reason: set.id.value);
        await closeTheater(tester);
      }
      // A sun that joins the night set keeps the day: at night it would be hidden.
      await tapKey(tester, 'tryBackdrop-stageSet-${night.id.value}');
      await tapKey(tester, 'tryFigure-${figures['Sun']!.id.value}');
      expect((await playAndRead(tester)).scenes.single.look, SceneLook.plain);
      await closeTheater(tester);
      // The whole drawing shows both; paper with only the moon picked is a night.
      await tapKey(
          tester, 'tryBackdrop-drawing-${figures['Moon']!.drawing.value}');
      await tapKey(tester, 'tryFigure-${figures['Mia']!.id.value}');
      expect((await playAndRead(tester)).scenes.single.look, SceneLook.plain);
      await closeTheater(tester);
      await tapKey(tester, 'tryBackdrop-paper');
      await tapKey(tester, 'tryFigure-${figures['Moon']!.id.value}');
      expect((await playAndRead(tester)).scenes.single.look,
          SceneLook(time: LookIds.night));
      await closeTheater(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('more than six live figures: the rest is painted still',
      (tester) async {
    mockTts(tester);
    await fill(tester);
    final set = await saveStageSet(tester, [
      placed('Mia', StageRole.actor),
      placed('Fox', StageRole.actor),
      placed('Ball', StageRole.movable),
      placed('Tree', StageRole.movable),
      placed('Mia', StageRole.movable),
      placed('Fox', StageRole.movable),
      placed('Ball', StageRole.actor),
    ]);
    await pump(tester, const Size(1366, 1024), choice: StageSetShow(set.id));
    final script = await playAndRead(tester);
    expect(script.cast, hasLength(6));
    final backdrop = script.scenes.single.backdrop as ImageBackdrop;
    expect(backdrop.drawing.id, startsWith('preview-'));
    expect(renderer.calls, 1);
    await closeTheater(tester);
  });

  testWidgets(
      'a wide stage set plays through; the extras enter on the first screen '
      'and go along; its badge shows the screens', (tester) async {
    mockTts(tester);
    await fill(tester);
    final set = (await tester.runAsync(() => stageSets.save(StageSet(
          id: const StageSetId('wide'),
          screens: [
            StageScreen(
                base: const PaperScreenBase(),
                figures: [placed('Mia', StageRole.actor)]),
            StageScreen(
                base: const PaperScreenBase(),
                figures: [placed('Mia', StageRole.actor)],
                way: ScreenWay(
                    toward: ScreenDirection.right,
                    loop: const [PaperScreenBase()],
                    loopScreens: 2)),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ))))!;
    await pump(tester, const Size(390, 844));
    expect(find.byKey(const ValueKey('stageSetScreenCount')), findsOneWidget);
    await tapKey(tester, 'tryBackdrop-stageSet-${set.id.value}');
    await tapKey(tester, 'tryFigure-${figures['Fox']!.id.value}');
    final script = await playAndRead(tester);
    expect(script.scenes, hasLength(2));
    expect([for (final c in script.cast) c.name], ['Mia', 'Fox']);
    final [mia, fox] = [for (final c in script.cast) c.id];
    expect(
        script.scenes.first.timeline
            .expand((s) => s is TogetherStep ? s.steps : [s])
            .whereType<EnterStep>()
            .map((s) => s.role),
        [fox]);
    expect({for (final p in script.scenes[1].onStage) p.role}, {mia, fox});
    expect(script.scenes[1].travel!.screens, 2);
    expect(renderer.calls, 2, reason: "both screens' flats; a paper tile none");
    await closeTheater(tester);
  });

  testWidgets('a background element cast in the show wiggles', (tester) async {
    const tts = MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, null));
    await fill(tester);
    await pump(tester, const Size(1366, 1024));
    final tree = figures['Tree']!;
    await tapKey(tester, 'tryFigure-${tree.id.value}');
    await tapKey(tester, 'tryFigure-${figures['Mia']!.id.value}');
    await tester.tap(find.byKey(const ValueKey('tryPlay')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final script =
        tester.widget<TheaterScreen>(find.byType(TheaterScreen)).script.script;
    final treeRole =
        script.cast.singleWhere((m) => m.figure == FigureRef(tree.id.value)).id;
    final miaRole = script.cast.singleWhere((m) => m.id != treeRole).id;
    final steps = [
      for (final step in script.scenes.single.timeline)
        if (step is TogetherStep) ...step.steps else step
    ];
    expect(steps.whereType<WiggleStep>().map((s) => s.role), [treeRole]);
    expect(
        steps
            .whereType<SayStep>()
            .map((s) => s.speaker)
            .whereType<RoleSpeaker>()
            .map((s) => s.role),
        [miaRole]);
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('play opens the theater with the chosen figures (German)',
      (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('de')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    const tts = MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, null));
    await fill(tester);
    await pump(tester, const Size(1366, 1024), choice: ImageShow(room.id));
    expect(saying('Auf der Bühne ausprobieren'), findsOneWidget);
    await tapKey(tester, 'tryFigure-${figures['Fox']!.id.value}');
    await tester.tap(find.byKey(const ValueKey('tryPlay')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(TheaterScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
    expect(find.byType(TheaterScreen), findsNothing);
    await tester.pump(const Duration(seconds: 11));
  });
}
