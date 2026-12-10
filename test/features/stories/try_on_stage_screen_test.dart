// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/domain/saved_backdrop.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/presentation/drawings_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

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
  late _SameRemover remover;
  late _FakeRenderer renderer;
  late Drawing room;
  late Map<String, Figure> figures;

  setUp(() {
    root = Directory.systemTemp.createTempSync('try_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async => (width: 300, height: 200, thumbnailPng: _png),
    );
    remover = _SameRemover();
    renderer = _FakeRenderer();
  });

  tearDown(() async {
    await library.close();
    root.deleteSync(recursive: true);
  });

  FigureDraft draft(SuggestedRole role, String name) => FigureDraft(
        spritePng: _png,
        maskPng: _png,
        box: PixelBox(x: 10, y: 10, width: 40, height: 80),
        role: role,
        name: name,
      );

  Future<void> fill(WidgetTester tester) async {
    await tester.runAsync(() async {
      room = await library.addDrawing(_jpeg);
      final sheet = await library.addDrawing(_jpeg);
      figures = {
        for (final f in [
          ...await library.saveFigures(room.id, [
            draft(SuggestedRole.actor, 'Mia'),
            draft(SuggestedRole.prop, 'Ball'),
            draft(SuggestedRole.scenery, 'Tree'),
          ]),
          ...await library.saveFigures(sheet.id, [
            draft(SuggestedRole.actor, 'Fox'),
          ]),
        ])
          f.name!: f
      };
    });
  }

  /// Lets real I/O (database, files) finish while a spinner shows, then settles the UI.
  /// Resolving an original setup takes about 55 real-I/O rounds here; a fixed budget of 60
  /// ran out on a busy CI runner (other test files segmenting photos in parallel), leaving the
  /// spinner animating for `pumpAndSettle`. So the wait is bounded by real time instead.
  Future<void> settle(WidgetTester tester) async {
    final waited = Stopwatch()..start();
    for (var i = 0; waited.elapsed < const Duration(seconds: 20); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
      if (i >= 5 && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, Size size,
      {StageBackdrop? backdrop}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        actorRemoverProvider.overrideWithValue(remover),
        backdropRendererProvider.overrideWithValue(renderer),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TryOnStageScreen(backdrop: backdrop),
      ),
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
        'an original setup preselects its figures; others join ($label)',
        (tester) async {
      await fill(tester);
      await pump(tester, size);
      expect(find.byKey(const ValueKey('tryBackdrop-paper')), findsOneWidget);
      await tapKey(tester, 'tryBackdrop-setup-${room.id.value}');
      expect(remover.calls, 1, reason: 'the actor-free drawing is made');
      final mia = 'tryFigure-${figures['Mia']!.id.value}';
      final ball = 'tryFigure-${figures['Ball']!.id.value}';
      final fox = 'tryFigure-${figures['Fox']!.id.value}';
      expect(selected(tester, mia), isTrue);
      expect(selected(tester, ball), isTrue);
      final tree = 'tryFigure-${figures['Tree']!.id.value}';
      expect(selected(tester, fox), isFalse);
      // Any figure can be cast (ADR-0011): in place first, then suggested actors, then the
      // rest.
      final order = [mia, ball, fox, tree];
      final xs = [
        for (final key in order) tester.getTopLeft(find.byKey(ValueKey(key)))
      ];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i].dy > xs[i - 1].dy || xs[i].dx > xs[i - 1].dx, isTrue,
            reason: '${order[i]} comes after ${order[i - 1]}');
      }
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

  testWidgets(
      'a saved backdrop plays its flat image; figures painted into it are '
      'not offered as cast again', (tester) async {
    await fill(tester);
    final paper = (await tester.runAsync(() => library.saveBackdrop(
        base: const PaperBase(SolidLayoutFill(0xFFFFFFFF)),
        items: [LayoutItem(figure: figures['Fox']!.id, x: 0.5, y: 0.8)])))!;
    // On the room: Mia and the ball painted out (default), the tree kept, Mia kept back in.
    final onRoom = (await tester.runAsync(() => library.saveBackdrop(
        base: DrawingBase(room.id, {figures['Mia']!.id: BaseFigureChoice.keep}),
        items: const [])))!;
    await pump(tester, const Size(390, 844));
    Finder offered(String name) =>
        find.byKey(ValueKey('tryFigure-${figures[name]!.id.value}'));
    expect(offered('Fox'), findsOneWidget);
    await tapKey(tester, 'tryBackdrop-saved-${paper.id.value}');
    expect(renderer.calls, 1,
        reason: 'the flat image is rendered on first use');
    expect(offered('Fox'), findsNothing);
    expect(offered('Tree'), findsOneWidget);

    await tapKey(tester, 'tryBackdrop-saved-${onRoom.id.value}');
    expect(renderer.calls, 2);
    expect(offered('Mia'), findsNothing);
    expect(offered('Tree'), findsNothing);
    expect(offered('Ball'), findsOneWidget);
    expect(offered('Fox'), findsOneWidget);
    await tapKey(tester, 'tryBackdrop-paper');
    expect(offered('Tree'), findsOneWidget);
    // Rendered once: a second pick uses the stored image.
    await tapKey(tester, 'tryBackdrop-saved-${paper.id.value}');
    expect(renderer.calls, 2);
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
    await pump(tester, const Size(1366, 1024),
        backdrop: DrawingStageBackdrop(room.id));
    expect(find.text('Auf der Bühne ausprobieren'), findsOneWidget);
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
