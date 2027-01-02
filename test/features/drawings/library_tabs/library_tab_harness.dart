// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart'
    show DrawingInspector;
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/rendering/domain/flat_images.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart'
    show reviewLongSide;
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_providers.dart';
import 'package:kritzel_theater/features/drawings/rendering/presentation/rendering_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/presentation/story_providers.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show NoResourceUsage, ResourceUsage;
import 'package:material_ui/material_ui.dart';

import '../../audio/recordings/recording_fakes.dart';

import '../../../support/look_app.dart';
import '../../../support/real_io.dart';
import '../../../support/stage_sound.dart';
import '../../../support/parent_gate.dart';

/// Shared setup of the library tab tests (`figures_tab_test.dart`, `images_tab_test.dart`,
/// `stage_sets_tab_test.dart`): in-memory drawing and stage set libraries with fake renderer and
/// remover, a pumped tab body inside a minimal Scaffold, and the waits and taps the tests use.

/// A 1×1 transparent PNG.
final libraryTestPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// A "JPEG" header (never decoded in these tests).
final libraryTestJpeg =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(16, 0)]);

/// A real 3 × 2 JPEG, decodable by the image widgets (for plates shown on a stage).
final libraryRealJpeg = base64Decode(
    '/9j/4AAQSkZJRgABAQAAkACQAAD/wAARCAACAAMDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEA'
    'AAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1Fh'
    'ByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW'
    'V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5'
    'usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEB'
    'AQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdh'
    'cRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RV'
    'VldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3'
    'uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9sAQwACAgICAgIDAgID'
    'BQMDAwUGBQUFBQYIBgYGBgYICggICAgICAoKCgoKCgoKDAwMDAwMDg4ODg4PDw8PDw8PDw8P'
    '/9sAQwECAgIEBAQHBAQHEAsJCxAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQ'
    'EBAQEBAQEBAQEBAQEBAQ/90ABAAB/9oADAMBAAIRAxEAPwD2myRJbSKSVQ7Eclhk8cdTVr7P'
    'B/zzX8hVfTv+PKL6f1q7XA9zdbH/2Q==');

/// Renders every flat image as the same small "JPEG".
class FakeRenderer implements BackdropRenderer {
  int calls = 0;

  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) async {
    calls++;
    return libraryTestJpeg;
  }
}

/// Paints nothing out (returns the drawing, or [painted] if set); remembers what it was asked
/// to remove, and how often.
class FakeRemover implements ActorRemover {
  List<ActorCutout> last = const [];
  Uint8List? painted;
  int calls = 0;

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    calls++;
    last = actors;
    return painted ?? drawingJpeg;
  }
}

/// Reads every mask as a full 4 × 8 rectangle (the tests' mask PNGs are 1 × 1 placeholders);
/// counts the reads. The other steps are not used by the library tabs.
class FakeCutter implements FigureCutter {
  int reads = 0;

  /// The mask of a mask file, by its bytes; null (or a null answer): a full 4 × 8 mask.
  Mask? Function(Uint8List png)? maskOf;

  @override
  Future<Mask> readMask(Uint8List png) async {
    reads++;
    if (maskOf?.call(png) case final mask?) return mask;
    return Mask(4, 8, Uint8List(32)..fillRange(0, 32, 255));
  }

  /// The working size of a picture opened in the review (a golden of the review sets it);
  /// null: the review isn't part of the test.
  ({int width, int height})? workSize;

  @override
  Future<ReviewImage> prepare(Uint8List drawing,
      {int maxLongSide = reviewLongSide}) async {
    final size = workSize;
    if (size == null) throw UnimplementedError('prepare');
    return ReviewImage(width: size.width, height: size.height, bytes: drawing);
  }

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async =>
      masks;

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      masks;

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async => masks;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Phone and tablet, portrait and landscape.
const librarySizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// One test's library and helpers; [install] registers its set-up and tear-down.
class LibraryTabHarness {
  LibraryTabHarness._();

  late Directory _root;
  late DriftDrawingLibrary library;
  late DriftStageSetLibrary stageSets;

  /// The stories, on [storiesDb] too.
  late DriftStoryLibrary stories;

  /// [stageSets]' database, for rows only another version writes.
  late StoriesDatabase storiesDb;
  late FakeRenderer renderer;
  late FakeRemover remover;
  late FakeCutter cutter;
  late Drawing room, sheet;
  late Map<String, Figure> figures;

  /// The Sounds tab's recordings (none unless a test seeds some).
  late FakeRecordingLibrary recordings;

  /// What reading a new picture gives (its size and small picture); null: 300 × 200 with a
  /// one-pixel small picture. A golden sets its own, with a picture that shows something.
  DrawingInspector? inspect;
  var _tick = 0;

  static LibraryTabHarness install() {
    final harness = LibraryTabHarness._();
    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
    setUp(() {
      harness
        ..renderer = FakeRenderer()
        ..remover = FakeRemover()
        ..cutter = FakeCutter()
        ..recordings = FakeRecordingLibrary()
        ..inspect = null
        .._tick = 0
        .._root = Directory.systemTemp.createTempSync('library_tab_test');
      harness.library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => harness._root),
        inspect: (jpeg) async =>
            await harness.inspect?.call(jpeg) ??
            (width: 300, height: 200, thumbnail: libraryTestPng),
        // One minute apart: the newest drawing is listed first.
        clock: () =>
            DateTime.utc(2026, 12, 10).add(Duration(minutes: harness._tick++)),
      );
      harness.storiesDb = StoriesDatabase(NativeDatabase.memory());
      harness.stageSets = DriftStageSetLibrary(
        harness.storiesDb,
        () async => Directory('${harness._root.path}/stories'),
        clock: () =>
            DateTime.utc(2026, 12, 10).add(Duration(minutes: harness._tick++)),
      );
      harness.stories = DriftStoryLibrary(harness.storiesDb,
          closeDatabase: false,
          clock: () => DateTime.utc(2026, 12, 10)
              .add(Duration(minutes: harness._tick++)));
    });
    tearDown(() async {
      await harness.stories.close();
      await harness.stageSets.close();
      await harness.library.close();
      harness._root.deleteSync(recursive: true);
    });
    return harness;
  }

  FigureDraft draft(DefaultRole role, String name,
          {int height = 100, int x = 10}) =>
      FigureDraft(
        spritePng: libraryTestPng,
        maskPng: libraryTestPng,
        box: PixelBox(x: x, y: 10, width: 40, height: height),
        defaultRole: role,
        name: name,
      );

  /// Two drawings: the room (actor Mia, scenery Tree and House) and the sheet (scenery Sun,
  /// prop Ball).
  Future<void> fill(WidgetTester tester) async {
    await tester.runAsync(() async {
      room = await library.addDrawing(libraryTestJpeg);
      sheet = await library.addDrawing(libraryTestJpeg);
      final saved = [
        ...await library.saveFigures(room.id, [
          draft(DefaultRole.actor, 'Mia', height: 120),
          draft(DefaultRole.fixed, 'Tree', height: 180, x: 80),
          draft(DefaultRole.fixed, 'House', x: 160),
        ]),
        ...await library.saveFigures(sheet.id, [
          draft(DefaultRole.fixed, 'Sun', height: 60),
          draft(DefaultRole.movable, 'Ball', height: 30),
        ]),
      ];
      figures = {for (final f in saved) f.name!: f};
    });
  }

  /// Two drawings for the views: the room (actor Mia, scenery Tree) and the sheet (actor Fox,
  /// prop Ball).
  Future<void> fillForViews(WidgetTester tester) async {
    await tester.runAsync(() async {
      room = await library.addDrawing(libraryTestJpeg);
      sheet = await library.addDrawing(libraryTestJpeg);
      final saved = [
        ...await library.saveFigures(room.id, [
          draft(DefaultRole.actor, 'Mia'),
          draft(DefaultRole.fixed, 'Tree', x: 80),
        ]),
        ...await library.saveFigures(sheet.id, [
          draft(DefaultRole.actor, 'Fox'),
          draft(DefaultRole.movable, 'Ball', x: 80),
        ]),
      ];
      figures = {for (final f in saved) f.name!: f};
    });
  }

  /// The provider overrides of a pumped tab.
  List<Override> get overrides => [
        ...plainOverrides,
        // The find bar and the pick bar are the look's components.
        ...lookOverrides(),
      ];

  /// [overrides] without the look's: for an app that brings its own look (a golden).
  List<Override> get plainOverrides => [
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        storyLibraryProvider.overrideWithValue(stories),
        backdropRendererProvider.overrideWithValue(renderer),
        actorRemoverProvider.overrideWithValue(remover),
        figureCutterProvider.overrideWithValue(cutter),
        figureModelProvider.overrideWithValue(noFigureModel),
        // The Sounds tab: no recordings unless a test seeds some.
        ...recordingOverrides(recordings),
        // A story or a stage set played from a tab: the stage's sound as the app wires it.
        ...stageSoundOverrides(),
      ];

  /// Pumps [tab] (a tab body) inside a minimal Scaffold at [size]. The usage
  /// ports fail safe when unwired (review D6), so a tab gets "used nowhere"
  /// unless a test passes its own [figureUsage] or [stageSetUsage].
  Future<void> pump(WidgetTester tester, Size size, Widget tab,
      {String? locale,
      double textScale = 1,
      List<Override> extra = const [],
      List<NavigatorObserver> observers = const [],
      ResourceUsage figureUsage = const NoResourceUsage(),
      ResourceUsage stageSetUsage = const NoResourceUsage()}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...overrides,
        resourceUsageProvider.overrideWithValue(figureUsage),
        stageSetUsageProvider.overrideWithValue(stageSetUsage),
        ...extra,
      ],
      child: withLook(MaterialApp(
        locale: locale == null ? null : Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: observers,
        builder: textScale == 1
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!),
        home: Scaffold(body: SafeArea(child: tab)),
      )),
    ));
    await settle(tester);
  }

  /// Lets real I/O (database, files) finish, then settles the UI.
  ///
  /// Busy are the spinners and the painting (real I/O) of the stage set editor, and the plate
  /// preview and plate making of a stage set from an image. Ten quiet rounds, as loading a tab
  /// reads the stores without showing a spinner.
  Future<void> settle(WidgetTester tester) => settleRealIo(tester,
      busy: find.byWidgetPredicate(
          (w) =>
              isBusyMark(w) ||
              w.key == const ValueKey('stageSetSaving') ||
              w.key == const ValueKey('fromImagePainting') ||
              w.key == const ValueKey('fromImageMaking'),
          description: 'spinner or painting'),
      quietRounds: 10);

  /// Taps the widget keyed [key]. An action of a thing's page that sits under "more"
  /// (`ItemPage`) is reached through it.
  Future<void> tapKey(WidgetTester tester, String key) async {
    if (find.byKey(ValueKey(key)).evaluate().isEmpty) await openMore(tester);
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Opens the "more" menu of the page on top, if it has one and it is closed.
  Future<void> openMore(WidgetTester tester) async {
    final more = find.byKey(const ValueKey('itemPageMore'));
    if (more.evaluate().isEmpty) return;
    await tester.ensureVisible(more.last);
    await tester.pumpAndSettle();
    await tester.tap(more.last);
    await settle(tester);
  }

  /// Closes the "more" menu again (a tap beside it).
  Future<void> closeMore(WidgetTester tester) async {
    await tester.tapAt(const Offset(4, 4));
    await settle(tester);
  }

  /// Taps the editor's save and waits (real I/O: saving, rendering the flat image) until the
  /// editor has closed.
  Future<void> save(WidgetTester tester) async {
    final finder = find.byKey(const ValueKey('stageSetSave'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await pumpUntilRealIo(tester, () => finder.evaluate().isEmpty,
        what: 'the stage set editor to close after saving');
    await settle(tester);
  }

  /// Answers the open parent gate's question: right, or with [right] false a wrong answer (the
  /// gate stays).
  Future<void> answerGate(WidgetTester tester, {bool right = true}) async {
    final answer = parentGateOf(tester).question.answer;
    await answerParentGate(tester, right ? answer : answer + 1);
    await settle(tester);
  }

  /// Waits until [figure], deleted from the Figures tab, is gone from the tab. A delete first
  /// marks its picture for repainting in a file written to the disk, then deletes the row and
  /// the files (real I/O), and nothing on screen says it is under way: on a busy machine
  /// [settle]'s quiet rounds end before the row is gone.
  Future<void> figureDeleted(
          WidgetTester tester, Figure figure) =>
      pumpUntilRealIo(
          tester,
          () => find
              .byKey(ValueKey('figure-${figure.id.value}'))
              .evaluate()
              .isEmpty,
          what: 'the deleted figure "${figure.name}" to go from the tab');

  /// Closes what is on top: a thing's page (the figure's page was a sheet until plan
  /// item-pages-and-links) or an open bottom sheet (on a low screen it covers the barrier).
  Future<void> closeSheet(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester);
  }

  Finder scrollableOf(String tab) => find
      .descendant(
          of: find.byKey(ValueKey(tab)), matching: find.byType(Scrollable))
      .first;

  /// Scrolls [tab] until [itemKey] shows inside [section]'s grid; fails if it never does.
  Future<void> expectIn(
      WidgetTester tester, String tab, String section, String itemKey) async {
    final finder = find.descendant(
        of: find.byKey(ValueKey('$section-items')),
        matching: find.byKey(ValueKey(itemKey)));
    await tester.scrollUntilVisible(finder, 150,
        scrollable: scrollableOf(tab), maxScrolls: 100);
    expect(finder, findsOneWidget, reason: '$itemKey in $section');
  }

  Future<void> scrollToTop(WidgetTester tester, String tab) async {
    final position = tester.state<ScrollableState>(scrollableOf(tab)).position;
    position.jumpTo(0);
    await tester.pumpAndSettle();
  }
}
